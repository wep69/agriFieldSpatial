# Internal anisotropy helpers -------------------------------------------------

afs_directional_range_summary <- function(vgm) {
  if (!inherits(vgm, "afs_variogram") || !identical(vgm$type, "directional")) afs_abort("AFS_E_ARGUMENT", "Directional anisotropy screening requires an `afs_variogram` produced by `afs_variogram_directional()`.")
  dirs <- sort(unique(vgm$empirical$direction[is.finite(vgm$empirical$direction)]))
  tabs <- lapply(dirs, function(a) {
    z <- vgm$empirical[vgm$empirical$direction == a & is.finite(vgm$empirical$gamma), , drop = FALSE]
    z <- z[order(z$distance), , drop = FALSE]
    np <- sum(z$np, na.rm = TRUE)
    if (nrow(z) < 2L || np < 6L) return(data.frame(direction = a, pairs = np, sill_proxy = NA_real_, practical_range = NA_real_, available = FALSE))
    top <- tail(z$gamma, min(3L, nrow(z)))
    sill <- stats::median(top, na.rm = TRUE)
    hit <- which(z$gamma >= 0.90 * sill)
    rng <- if (length(hit)) z$distance[hit[[1L]]] else max(z$distance, na.rm = TRUE)
    data.frame(direction = a, pairs = np, sill_proxy = sill, practical_range = rng, available = is.finite(rng) && rng > 0)
  })
  tibble::as_tibble(do.call(rbind, tabs))
}

afs_anisotropy_input_vgm <- function(x, angles) {
  if (inherits(x, "afs_variogram")) return(x)
  if (afs_is_model(x)) return(afs_variogram(x, n_lags = 8))
  if (inherits(x, "afs_data")) return(afs_variogram(x, variable = attr(x, "afs_response", exact = TRUE), n_lags = 8))
  afs_abort("AFS_E_ARGUMENT", "`x` must be an `afs_variogram`, `afs_model`, or `afs_data` object.")
}

afs_anisotropy_directional_vgm <- function(vgm, angles) {
  if (identical(vgm$type, "directional")) return(vgm)
  if (!is.null(vgm$source_model)) {
    return(afs_variogram_directional(vgm$source_model, alpha = angles, tol.hor = 22.5, cutoff = vgm$cutoff, width = vgm$width))
  }
  afs_variogram_directional(vgm$source_data, variable = vgm$target, alpha = angles, tol.hor = 22.5, cutoff = vgm$cutoff, width = vgm$width)
}

afs_anisotropy_grid <- function(vgm, family, angles, ratios, method) {
  grid <- expand.grid(angle = sort(unique(angles %% 180)), ratio = sort(unique(ratios)), KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  # Isotropy has no identifiable orientation; keep one ratio=1 candidate.
  if (any(grid$ratio == 1)) grid <- grid[grid$ratio != 1 | grid$angle == min(grid$angle), , drop = FALSE]
  rows <- lapply(seq_len(nrow(grid)), function(i) {
    an <- list(angle = grid$angle[[i]], ratio = grid$ratio[[i]])
    spec <- afs_vgm_spec(family, anisotropy = an, backend = "native")
    fit <- tryCatch(afs_vgm_fit_one(vgm, spec, "ml", NULL, NULL, an, "native", list(maxit = 300)), error = function(e) NULL)
    if (is.null(fit) || !identical(fit$status, "ok")) {
      return(data.frame(angle = an$angle, ratio = an$ratio, nll = NA_real_, aicc = NA_real_, cv_rmse = NA_real_, status = "failed"))
    }
    cv <- fit$cv
    data.frame(
      angle = an$angle, ratio = an$ratio,
      nll = fit$metrics$objective, aicc = fit$metrics$aicc,
      cv_rmse = if (is.null(cv)) NA_real_ else cv$cv_rmse,
      status = "ok", stringsAsFactors = FALSE
    )
  })
  tab <- tibble::as_tibble(do.call(rbind, rows))
  ok <- tab$status == "ok" & if (method == "likelihood") is.finite(tab$aicc) else is.finite(tab$cv_rmse)
  if (!any(ok)) afs_abort("AFS_E_VARIOGRAM_PAIRS", "No anisotropy candidate produced a stable likelihood/CV score.")
  tab
}

#' Screen or estimate geometric anisotropy
#'
#' Isotropy is always retained as a candidate. Directional screening reports
#' range contrasts descriptively; likelihood and CV modes compare explicit
#' rotated/scaled covariance candidates using the native Gaussian residual field
#' engine. The CV mode is an internal residual-GP cross-check, not the public
#' kriging workflow introduced in 0.4.0.
#'
#' @param x An `afs_variogram`, `afs_model`, or `afs_data` object.
#' @param method `directional`, `likelihood`, or `cv`.
#' @param angles Candidate axial azimuths in degrees.
#' @param ratios Candidate major/minor correlation-range ratios; values must be >= 1.
#' @param model Optional covariance family or `AfsVariogramSpec`.
#' @param backend `auto` or `native` in the validated 0.3.0 route.
#' @param seed Optional seed retained for future stochastic extensions.
#' @param ... Reserved.
#' @return An S3 `afs_anisotropy` object and an updated `AfsVariogramSpec`.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' dv <- afs_variogram_directional(m, alpha = c(0,45,90,135))
#' afs_anisotropy(dv, method = "directional")
#' \dontrun{afs_anisotropy(afs_variogram(m), method = "likelihood", angles = seq(0,150,30), ratios = c(1,1.5,2), model = "exponential")}
#' \dontrun{afs_anisotropy(afs_variogram(m), method = "cv", angles = c(0,45,90,135), ratios = c(1,2), model = "matern")}
#' @export
afs_anisotropy <- function(x, method = c("directional", "likelihood", "cv"),
                           angles = seq(0, 165, 15), ratios = c(1, 1.5, 2, 3, 4),
                           model = NULL, backend = "auto", seed = NULL, ...) {
  method <- afs_match(method, c("directional", "likelihood", "cv"), "method")
  backend <- afs_match(backend, c("auto", "native"), "backend")
  if (!is.numeric(angles) || !length(angles) || any(!is.finite(angles))) afs_abort("AFS_E_ARGUMENT", "`angles` must contain finite azimuths.")
  if (!is.numeric(ratios) || !length(ratios) || any(!is.finite(ratios)) || any(ratios < 1)) afs_abort("AFS_E_ARGUMENT", "`ratios` must contain finite values >= 1.")
  if (!is.null(seed) && (!is.numeric(seed) || length(seed) != 1L || !is.finite(seed) || seed < 0 || seed != as.integer(seed))) afs_abort("AFS_E_ARGUMENT", "`seed` must be NULL or a non-negative integer.")
  vgm <- afs_anisotropy_input_vgm(x, angles)
  family <- if (is.null(model)) "exponential" else if (afs_is_s7(model, AfsVariogramSpec)) afs_prop(model, "family") else afs_vgm_family_row(model)$family[[1L]]
  if (identical(family, "nested")) afs_abort("AFS_E_VARIOGRAM_INVALID", "Automatic anisotropy screening in 0.3.0 uses one structured covariance family at a time.")

  if (method == "directional") {
    dv <- afs_anisotropy_directional_vgm(vgm, angles)
    tab <- afs_directional_range_summary(dv)
    good <- tab$available & is.finite(tab$practical_range)
    if (sum(good) < 2L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "Directional pair support is insufficient to estimate a range ratio.")
    mx <- max(tab$practical_range[good]); mn <- min(tab$practical_range[good])
    est_ratio <- mx / mn
    est_angle <- tab$direction[which.max(ifelse(good, tab$practical_range, -Inf))]
    isotropic <- !is.finite(est_ratio) || est_ratio < 1.15
    selected <- list(angle = if (isotropic) 0 else est_angle, ratio = if (isotropic) 1 else est_ratio)
    rule <- "directional range-ratio screen; isotropy retained when estimated ratio < 1.15"
    candidates <- tab
  } else {
    if (identical(vgm$type, "directional")) {
      if (!is.null(vgm$source_model)) vgm <- afs_variogram(vgm$source_model, cutoff = vgm$cutoff, width = vgm$width)
      else vgm <- afs_variogram(vgm$source_data, variable = vgm$target, cutoff = vgm$cutoff, width = vgm$width)
    }
    row <- afs_vgm_family_row(family)
    if (!isTRUE(row$native_fit[[1L]]) || !isTRUE(row$covariance_valid[[1L]])) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Native anisotropy likelihood/CV screening is not available for family `", family, "`."))
    candidates <- afs_anisotropy_grid(vgm, family, angles, ratios, method)
    metric <- if (method == "likelihood") candidates$aicc else candidates$cv_rmse
    best_i <- which.min(ifelse(is.finite(metric), metric, Inf))
    best <- candidates[best_i, , drop = FALSE]
    iso <- candidates[candidates$ratio == 1 & candidates$status == "ok", , drop = FALSE]
    choose_iso <- FALSE
    if (nrow(iso)) {
      iso_metric <- if (method == "likelihood") iso$aicc[[1L]] else iso$cv_rmse[[1L]]
      if (method == "likelihood") choose_iso <- is.finite(iso_metric) && iso_metric <= metric[[best_i]] + 2
      if (method == "cv") choose_iso <- is.finite(iso_metric) && iso_metric <= metric[[best_i]] * 1.02
    }
    if (choose_iso) {
      selected <- list(angle = 0, ratio = 1)
      isotropic <- TRUE
    } else {
      selected <- list(angle = best$angle[[1L]], ratio = best$ratio[[1L]])
      isotropic <- selected$ratio == 1
    }
    rule <- if (method == "likelihood") "minimum AICc; isotropy retained when within 2 AICc units" else "minimum residual-GP LOOCV RMSE; isotropy retained when within 2% of best RMSE"
  }
  spec <- afs_vgm_spec(
    family, estimator = vgm$estimator, cutoff = vgm$cutoff, width = vgm$width,
    anisotropy = selected, backend = "native",
    metadata = list(method = method, selection_rule = rule, isotropic = isotropic, seed = seed, generated_version = afs_pkg_version())
  )
  structure(
    list(
      method = method, family = family, selected = selected, isotropic = isotropic,
      candidates = candidates, variogram = vgm, spec = spec, rule = rule,
      backend = "native", seed = seed,
      routing_log = tibble::tibble(step = "anisotropy", method = method, family = family, selected_angle = selected$angle, selected_ratio = selected$ratio, isotropic = isotropic, rule = rule),
      object_hash = afs_hash(list(method = method, family = family, selected = selected, vgm = vgm$object_hash))
    ), class = "afs_anisotropy"
  )
}
