# Internal theoretical variogram fitting --------------------------------------

afs_vgm_fit_empirical_view <- function(vgm, anisotropy = NULL) {
  if (is.null(anisotropy)) return(vgm)
  xy <- afs_vgm_transform_coords(vgm$coords, anisotropy)
  target <- list(coords = data.frame(.afs_x = xy[,1], .afs_y = xy[,2]), values = vgm$values, plot_id = vgm$plot_id)
  pairs <- afs_vgm_pair_table(target)
  lag <- list(cutoff = vgm$cutoff, width = vgm$width, n_lags = vgm$n_lags)
  emp <- afs_vgm_bin_pairs(pairs, lag, vgm$estimator %||% "matheron")
  z <- vgm
  z$empirical <- emp
  z$pairs <- pairs
  z$coords <- target$coords
  z
}

afs_vgm_merge_start <- function(default, start) {
  if (is.null(start)) return(default)
  if (!is.list(start) || is.null(names(start))) afs_abort("AFS_E_VARIOGRAM_INVALID", "`start` must be NULL or a named list.")
  for (nm in intersect(names(start), names(default))) {
    val <- start[[nm]]
    if (!is.numeric(val) || length(val) != 1L || !is.finite(val)) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Starting value `", nm, "` must be one finite number."))
    default[[nm]] <- val
  }
  default
}

afs_vgm_native_fit <- function(vgm, family, method, start = NULL, bounds = NULL, anisotropy = NULL, control = list()) {
  if (vgm$type == "cloud" && !isTRUE(vgm$formal_fit_allowed)) afs_abort("AFS_E_VARIOGRAM_INVALID", "A sampled visualization-only variogram cloud cannot be used for formal model fitting.")
  if (vgm$type == "cloud") afs_abort("AFS_E_VARIOGRAM_INVALID", "Bin the empirical variogram before theoretical fitting; `afs_variogram_cloud()` is diagnostic.")
  if (vgm$type == "directional") afs_abort("AFS_E_VARIOGRAM_INVALID", "Fit an omnidirectional variogram or supply anisotropy through an omnidirectional object; directional variograms are screening objects.")
  view <- afs_vgm_fit_empirical_view(vgm, anisotropy)
  emp <- view$empirical
  emp <- emp[is.finite(emp$gamma) & is.finite(emp$distance) & emp$np > 0, , drop = FALSE]
  if (nrow(emp) < 3L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "At least three informative lag bins are required for fitting.")
  family <- afs_vgm_family_row(family)$family[[1L]]
  init <- afs_vgm_merge_start(afs_vgm_initial(view, family), start)
  theta0 <- afs_vgm_pack_start(init, family)
  bnd <- afs_vgm_theta_bounds(bounds, family)
  # Keep starts inside any explicit finite box without changing the natural-scale contract.
  theta0 <- pmax(theta0, bnd$lower)
  theta0 <- pmin(theta0, bnd$upper)

  if (method %in% c("wls", "ols")) {
    obj <- function(theta) {
      p <- afs_vgm_unpack_theta(theta, family)
      pred <- afs_vgm_gamma(emp$distance, family, p$nugget, p$psill, p$range, p$shape)
      e <- emp$gamma - pred
      w <- if (method == "ols") rep(1, nrow(emp)) else emp$np / pmax(emp$gamma^2, sqrt(.Machine$double.eps))
      if (any(!is.finite(pred)) || any(!is.finite(w))) return(1e100)
      sum(w * e^2)
    }
  } else {
    obj <- function(theta) afs_vgm_gaussian_nll(theta, vgm, family, method = method, anisotropy = anisotropy)
  }
  fit <- tryCatch(
    if (isTRUE(bnd$supplied)) {
      stats::optim(theta0, obj, method = "L-BFGS-B", lower = bnd$lower, upper = bnd$upper, control = control)
    } else {
      stats::optim(theta0, obj, method = "BFGS", control = control)
    },
    error = function(e) e
  )
  if (inherits(fit, "error")) stop(fit)
  p <- afs_vgm_unpack_theta(fit$par, family)
  finite_lower <- is.finite(bnd$lower)
  finite_upper <- is.finite(bnd$upper)
  boundary <- any(finite_lower & abs(fit$par - bnd$lower) <= 1e-6 * (1 + abs(bnd$lower))) ||
    any(finite_upper & abs(fit$par - bnd$upper) <= 1e-6 * (1 + abs(bnd$upper)))
  pred <- afs_vgm_gamma(emp$distance, family, p$nugget, p$psill, p$range, p$shape)
  resid <- emp$gamma - pred
  w <- emp$np / pmax(emp$gamma^2, sqrt(.Machine$double.eps))
  sse <- sum(resid^2)
  wsse <- sum(w * resid^2)
  k <- length(fit$par)
  n <- length(vgm$values)
  ll <- if (method %in% c("ml", "reml")) -as.numeric(fit$value) else NA_real_
  aic <- if (is.finite(ll)) -2 * ll + 2 * k else NA_real_
  aicc <- if (is.finite(aic) && n > k + 1) aic + (2 * k * (k + 1)) / (n - k - 1) else NA_real_
  bic <- if (is.finite(ll)) -2 * ll + log(n) * k else NA_real_
  list(
    convergence = fit$convergence,
    parameters = list(nugget = p$nugget, psill = p$psill, range = p$range, shape = p$shape),
    objective = fit$value, sse = sse, weighted_sse = wsse,
    logLik = ll, aic = aic, aicc = aicc, bic = bic, complexity = k,
    fitted_empirical = tibble::tibble(distance = emp$distance, observed = emp$gamma, fitted = pred, residual = resid, np = emp$np),
    backend_object = fit,
    backend_diagnostics = list(message = fit$message, counts = fit$counts, transformed_bounds = bnd$supplied,
                               boundary = boundary, transformed_lower = bnd$lower, transformed_upper = bnd$upper)
  )
}

afs_vgm_gstat_model <- function(spec, init) {
  if (!requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  fam <- afs_prop(spec, "family")
  if (fam == "nested") {
    comps <- afs_prop(spec, "nested_components")
    ncomp <- length(comps)
    if (!ncomp) afs_abort("AFS_E_VARIOGRAM_INVALID", "Nested specification contains no structured component.")
    each_psill <- init$psill / ncomp
    mod <- gstat::vgm(psill = init$nugget, model = "Nug", range = 0)
    for (cp in comps) {
      row <- afs_vgm_family_row(afs_prop(cp, "family"))
      if (is.na(row$short[[1L]]) || !nzchar(row$short[[1L]])) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`gstat` cannot fit nested component `", row$family[[1L]], "`."))
      mod <- gstat::vgm(psill = each_psill, model = row$short[[1L]], range = init$range, add.to = mod)
    }
    return(mod)
  }
  row <- afs_vgm_family_row(fam)
  if (is.na(row$short[[1L]]) || !nzchar(row$short[[1L]])) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`gstat` does not provide family `", fam, "`."))
  kappa <- if (fam == "matern") init$shape %||% 0.5 else if (fam == "stable") init$shape %||% 1 else 0.5
  gstat::vgm(psill = init$psill, model = row$short[[1L]], range = init$range, nugget = init$nugget, kappa = kappa)
}

afs_vgm_gstat_fit <- function(vgm, spec, method, start = NULL, anisotropy = NULL, control = list()) {
  if (!method %in% c("wls", "ols")) afs_abort("AFS_E_BACKEND_CAPABILITY", "The `gstat` 0.3.0 adapter is used for WLS/OLS; use the native or `geoR` route for ML/REML.")
  if (!is.null(anisotropy)) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", "The 0.3.0 `gstat` fit adapter records anisotropy but uses the transformed native empirical view; compare with `afs_anisotropy()` before inference.")
  view <- afs_vgm_fit_empirical_view(vgm, anisotropy)
  fam <- afs_prop(spec, "family")
  init_family <- if (fam == "nested") afs_prop(afs_prop(spec, "nested_components")[[1L]], "family") else fam
  init <- afs_vgm_merge_start(afs_vgm_initial(view, init_family), start)
  mod <- afs_vgm_gstat_model(spec, init)
  df <- data.frame(z = view$values, x = view$coords$.afs_x, y = view$coords$.afs_y)
  gv <- gstat::variogram(z ~ 1, locations = ~ x + y, data = df, cutoff = view$cutoff, width = view$width, cressie = identical(view$estimator, "cressie"))
  fm <- tryCatch(gstat::fit.variogram(gv, model = mod, fit.method = if (method == "ols") 6 else 7, fit.kappa = fam %in% c("matern", "stable")), error = function(e) e)
  if (inherits(fm, "error")) stop(fm)
  tab <- as.data.frame(fm)
  nug <- sum(tab$psill[tab$model == "Nug"], na.rm = TRUE)
  structured <- tab[tab$model != "Nug", , drop = FALSE]
  psill <- sum(structured$psill, na.rm = TRUE)
  range <- if (nrow(structured)) max(structured$range, na.rm = TRUE) else NA_real_
  shape <- if (nrow(structured) && "kappa" %in% names(structured)) structured$kappa[[1L]] else NA_real_
  pred <- tryCatch(gstat::variogramLine(fm, dist_vector = view$empirical$distance)$gamma, error = function(e) rep(NA_real_, nrow(view$empirical)))
  e <- view$empirical$gamma - pred
  sse <- sum(e^2, na.rm = TRUE)
  w <- view$empirical$np / pmax(view$empirical$gamma^2, sqrt(.Machine$double.eps))
  wsse <- sum(w * e^2, na.rm = TRUE)
  list(
    convergence = if (isTRUE(attr(fm, "singular"))) 1L else 0L,
    parameters = list(nugget = nug, psill = psill, range = range, shape = shape),
    objective = if (method == "ols") sse else wsse, sse = sse, weighted_sse = wsse,
    logLik = NA_real_, aic = NA_real_, aicc = NA_real_, bic = NA_real_, complexity = nrow(tab) * 2L,
    fitted_empirical = tibble::tibble(distance = view$empirical$distance, observed = view$empirical$gamma, fitted = pred, residual = e, np = view$empirical$np),
    backend_object = fm,
    backend_diagnostics = list(singular = isTRUE(attr(fm, "singular")), sserr = attr(fm, "SSErr"))
  )
}

afs_vgm_geoR_fit <- function(vgm, family, method, start = NULL, anisotropy = NULL, control = list()) {
  if (!requireNamespace("geoR", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `geoR` is not installed.")
  if (!method %in% c("ml", "reml")) afs_abort("AFS_E_BACKEND_CAPABILITY", "The `geoR` 0.3.0 adapter is reserved for ML/REML likelihood fits.")
  if (!is.null(anisotropy)) afs_abort("AFS_E_BACKEND_CAPABILITY", "Use the native likelihood grid in `afs_anisotropy()` for anisotropy in 0.3.0; the `geoR` adapter does not silently convert anisotropy parameterizations.")
  row <- afs_vgm_family_row(family)
  cov_model <- row$geoR[[1L]]
  if (is.na(cov_model) || !nzchar(cov_model)) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`geoR` is not registered for family `", family, "`."))
  init <- afs_vgm_merge_start(afs_vgm_initial(vgm, family), start)
  geod <- geoR::as.geodata(data.frame(x = vgm$coords$.afs_x, y = vgm$coords$.afs_y, z = vgm$values), coords.col = 1:2, data.col = 3)
  args <- list(
    geodata = geod, trend = "cte", ini.cov.pars = c(init$psill, init$range),
    cov.model = cov_model, nugget = init$nugget, fix.nugget = FALSE,
    lik.method = if (method == "ml") "ML" else "REML", messages = FALSE
  )
  if (family %in% c("matern", "stable", "cauchy", "generalized_cauchy")) {
    args$kappa <- init$shape %||% 0.5
    args$fix.kappa <- FALSE
  }
  fm <- tryCatch(do.call(geoR::likfit, c(args, control)), error = function(e) e)
  if (inherits(fm, "error")) stop(fm)
  cp <- as.numeric(fm$cov.pars)
  nug <- as.numeric(fm$nugget)
  shape <- if (!is.null(fm$kappa)) as.numeric(fm$kappa) else NA_real_
  ll <- as.numeric(fm$loglik)
  k <- 3L + as.integer(is.finite(shape))
  n <- length(vgm$values)
  aic <- -2 * ll + 2 * k
  aicc <- if (n > k + 1) aic + (2 * k * (k + 1)) / (n - k - 1) else NA_real_
  bic <- -2 * ll + log(n) * k
  pred <- afs_vgm_gamma(vgm$empirical$distance, family, nug, cp[[1L]], cp[[2L]], shape)
  e <- vgm$empirical$gamma - pred
  w <- vgm$empirical$np / pmax(vgm$empirical$gamma^2, sqrt(.Machine$double.eps))
  list(
    convergence = 0L,
    parameters = list(nugget = nug, psill = cp[[1L]], range = cp[[2L]], shape = shape),
    objective = -ll, sse = sum(e^2), weighted_sse = sum(w * e^2),
    logLik = ll, aic = aic, aicc = aicc, bic = bic, complexity = k,
    fitted_empirical = tibble::tibble(distance = vgm$empirical$distance, observed = vgm$empirical$gamma, fitted = pred, residual = e, np = vgm$empirical$np),
    backend_object = fm,
    backend_diagnostics = list(geoR_cov_model = cov_model, lik_method = args$lik.method)
  )
}

afs_vgm_failed_fit <- function(vgm, spec, method, backend, error, anisotropy = NULL) {
  fam <- tryCatch(as.character(afs_prop(spec, "family")), error = function(e) NA_character_)
  structure(
    list(
      family = fam, spec = spec, method = method, backend = backend,
      status = "failed", convergence = FALSE, parameters = list(), metrics = list(),
      fitted_empirical = tibble::tibble(), variogram = vgm, anisotropy = anisotropy,
      cv = NULL, routing_log = tibble::tibble(step = "variogram_fit", family = fam, method = method, requested_backend = backend, selected_backend = NA_character_, status = "failed"),
      backend_diagnostics = list(error = conditionMessage(error), error_class = class(error)),
      warnings = conditionMessage(error), object_hash = afs_hash(list(family = fam, method = method, error = conditionMessage(error)))
    ), class = "afs_vgm_fit"
  )
}

afs_vgm_fit_one <- function(vgm, spec, method, start, bounds, anisotropy, backend, control) {
  family <- as.character(afs_prop(spec, "family"))
  selected <- if (family == "nested") {
    if (backend == "auto") "gstat" else backend
  } else {
    afs_vgm_choose_backend(family, method, backend)
  }
  if (family == "nested" && selected != "gstat") afs_abort("AFS_E_BACKEND_CAPABILITY", "Multi-component nested variogram fitting requires `gstat` in version 0.3.0.")
  if (selected == "gstat") result <- afs_vgm_gstat_fit(vgm, spec, method, start, anisotropy, control)
  else if (selected == "geoR") result <- afs_vgm_geoR_fit(vgm, family, method, start, anisotropy, control)
  else result <- afs_vgm_native_fit(vgm, family, method, start, bounds, anisotropy, control)
  ok <- identical(result$convergence, 0L) || identical(result$convergence, 0)
  out <- structure(
    list(
      family = family, spec = spec, method = method, backend = selected,
      status = if (ok) "ok" else "unstable", convergence = ok,
      parameters = result$parameters,
      metrics = list(
        sse = result$sse, weighted_sse = result$weighted_sse,
        logLik = result$logLik, aic = result$aic, aicc = result$aicc,
        bic = result$bic, complexity = result$complexity, objective = result$objective
      ),
      fitted_empirical = result$fitted_empirical, variogram = vgm,
      anisotropy = anisotropy, cv = NULL,
      routing_log = tibble::tibble(step = "variogram_fit", family = family, method = method, requested_backend = backend, selected_backend = selected, status = if (ok) "ok" else "unstable"),
      backend_diagnostics = result$backend_diagnostics,
      backend_object = result$backend_object,
      warnings = c(if (!ok) "optimizer/backend reported non-zero convergence or a singular fit", if (isTRUE(result$backend_diagnostics$boundary)) "one or more parameters reached an explicit fitting bound"),
      object_hash = afs_hash(list(family = family, method = method, backend = selected, parameters = result$parameters, variogram = vgm$object_hash))
    ), class = "afs_vgm_fit"
  )
  out$cv <- afs_vgm_loocv(out)
  if (!ok) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0("Variogram family `", family, "` returned a non-zero/singular convergence status."))
  if (isTRUE(result$backend_diagnostics$boundary)) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0("Variogram family `", family, "` reached one or more explicit parameter bounds; inspect identifiability and sensitivity."))
  out
}

#' Fit theoretical variogram or covariance models
#'
#' Failed candidate fits are retained as explicit `afs_vgm_fit` objects rather
#' than silently dropped. WLS/OLS and likelihood criteria are stored separately
#' because they are not interchangeable selection scales.
#'
#' @param vgm An omnidirectional `afs_variogram`.
#' @param candidates Optional candidate specs from `afs_variogram_candidates()`.
#' @param family Optional one-family shortcut.
#' @param method `wls`, `ols`, `ml`, or `reml`.
#' @param start Optional named starting-value list.
#' @param bounds Optional named bounds retained by the native fit diagnostics.
#' @param anisotropy Optional list with `angle` and `ratio`.
#' @param backend `auto`, `native`, `gstat`, `geoR`, or `georob`.
#' @param control Optimizer/backend control list.
#' @param ... Reserved.
#' @return One `afs_vgm_fit` or an `afs_vgm_fit_list`.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' v <- afs_variogram(m, n_lags = 8)
#' afs_variogram_fit(v, family = "exponential", method = "wls")
#' afs_variogram_fit(v, candidates = afs_variogram_candidates(v, families = c("spherical", "gaussian")))
#' \dontrun{afs_variogram_fit(v, family = "matern", method = "reml", backend = "geoR")}
#' @export
afs_variogram_fit <- function(vgm, candidates = NULL, family = NULL,
                              method = c("wls", "ols", "ml", "reml"), start = NULL,
                              bounds = NULL, anisotropy = NULL, backend = "auto",
                              control = list(), ...) {
  if (!inherits(vgm, "afs_variogram")) afs_abort("AFS_E_ARGUMENT", "`vgm` must be an `afs_variogram` object.")
  if (identical(vgm$type, "cloud")) afs_abort("AFS_E_VARIOGRAM_INVALID", "A variogram cloud is diagnostic; use `afs_variogram()` to create binned semivariances before fitting.")
  if (identical(vgm$type, "directional")) afs_abort("AFS_E_VARIOGRAM_INVALID", "Directional variograms are used for anisotropy screening. Fit an omnidirectional variogram and pass an anisotropy specification if needed.")
  method <- afs_match(method, c("wls", "ols", "ml", "reml"), "method")
  if (!is.list(control)) afs_abort("AFS_E_ARGUMENT", "`control` must be a list.")
  if (!is.null(anisotropy)) {
    if (!is.list(anisotropy) || is.null(anisotropy$angle) || is.null(anisotropy$ratio) || !is.numeric(anisotropy$ratio) || anisotropy$ratio < 1) afs_abort("AFS_E_VARIOGRAM_INVALID", "`anisotropy` must be NULL or a list with finite `angle` and `ratio >= 1`.")
  }
  if (!is.null(family) && !is.null(candidates)) afs_abort("AFS_E_ARGUMENT", "Supply `family` or `candidates`, not both.")
  if (is.null(candidates)) {
    if (is.null(family)) candidates <- afs_variogram_candidates(vgm, target = "fit")
    else candidates <- list(afs_vgm_spec(family, estimator = vgm$estimator, cutoff = vgm$cutoff, width = vgm$width, fit_method = method, backend = backend))
  }
  if (afs_is_s7(candidates, AfsVariogramSpec)) candidates <- list(candidates)
  if (!is.list(candidates) || !length(candidates)) afs_abort("AFS_E_VARIOGRAM_INVALID", "`candidates` must contain one or more `AfsVariogramSpec` objects.")
  bad <- !vapply(candidates, function(z) afs_is_s7(z, AfsVariogramSpec), logical(1))
  if (any(bad)) afs_abort("AFS_E_VARIOGRAM_INVALID", "Every candidate must be an `AfsVariogramSpec`.")
  fits <- lapply(candidates, function(spec) {
    tryCatch(
      afs_vgm_fit_one(vgm, spec, method, start, bounds, anisotropy, backend, control),
      error = function(e) afs_vgm_failed_fit(vgm, spec, method, backend, e, anisotropy)
    )
  })
  fams <- vapply(fits, function(z) z$family, character(1))
  if (is.null(names(fits)) || any(!nzchar(names(fits)))) names(fits) <- make.unique(fams)
  if (length(fits) == 1L) return(fits[[1L]])
  class(fits) <- c("afs_vgm_fit_list", "list")
  attr(fits, "method") <- method
  attr(fits, "variogram_hash") <- vgm$object_hash
  fits
}
