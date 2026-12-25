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
  bnd <- afs_vgm_theta_bounds(bounds, family)
  # Default finite box even without user bounds: an unbounded log-parameter
  # BFGS can explode to psill/range orders of magnitude beyond the field.
  # Bounds are generous but tied to the observed scale/extent, and hitting
  # them is flagged as a boundary/identifiability diagnostic.
  sill_scale <- max(emp$gamma, stats::var(view$values, na.rm=TRUE), na.rm=TRUE)
  if (!is.finite(sill_scale) || sill_scale <= 0) sill_scale <- 1
  dmat <- as.matrix(stats::dist(view$coords))
  extent <- max(dmat[is.finite(dmat)], na.rm=TRUE)
  pos_d <- dmat[upper.tri(dmat) & dmat > 0]
  min_d <- if (length(pos_d)) min(pos_d) else extent / 100
  default_lower <- c(nugget=log(1e-10 * sill_scale), psill=log(1e-10 * sill_scale), range=log(min_d / 20))
  default_upper <- c(nugget=log(20 * sill_scale), psill=log(20 * sill_scale), range=log(3 * extent))
  for (nm in names(default_lower)) {
    if (!is.finite(bnd$lower[[nm]])) bnd$lower[[nm]] <- default_lower[[nm]]
    if (!is.finite(bnd$upper[[nm]])) bnd$upper[[nm]] <- default_upper[[nm]]
  }
  if (length(bnd$lower) > 3L && !is.finite(bnd$upper[[4L]])) bnd$upper[[4L]] <- log(10)
  if (length(bnd$lower) > 3L && !is.finite(bnd$lower[[4L]])) bnd$lower[[4L]] <- log(1e-4)

  if (method %in% c("wls", "ols")) {
    obj <- function(theta) {
      pp <- afs_vgm_unpack_theta(theta, family)
      pred <- afs_vgm_gamma(emp$distance, family, pp$nugget, pp$psill, pp$range, pp$shape)
      e <- emp$gamma - pred
      if (any(!is.finite(pred))) return(1e100)
      if (method == "ols") return(sum(e^2))
      # Cressie WLS weights use the MODEL semivariance, iterated with theta:
      # sum np * (gamma_emp - gamma_model)^2 / gamma_model^2.
      floor_g <- 0.01 * sill_scale
      sum(emp$np * e^2 / pmax(pred, floor_g)^2)
    }
  } else {
    obj <- function(theta) afs_vgm_gaussian_nll(theta, vgm, family, method = method, anisotropy = anisotropy)
  }
  # Multi-start over range/nugget scales; keep the best converged objective.
  starts <- list(init)
  for (rmult in c(0.25, 4)) {
    alt <- init; alt$range <- init$range * rmult; starts[[length(starts)+1L]] <- alt
  }
  alt <- init; alt$nugget <- max(init$nugget * 0.1, 1e-8); alt$psill <- init$psill + init$nugget * 0.9
  starts[[length(starts)+1L]] <- alt
  fits <- lapply(starts, function(st) {
    theta0 <- afs_vgm_pack_start(st, family)
    theta0 <- pmin(pmax(theta0, bnd$lower + 1e-8), bnd$upper - 1e-8)
    tryCatch(stats::optim(theta0, obj, method = "L-BFGS-B", lower = bnd$lower, upper = bnd$upper, control = control),
             error = function(e) e)
  })
  fits <- Filter(function(z) !inherits(z, "error") && is.finite(z$value), fits)
  if (!length(fits)) afs_abort("AFS_E_VARIOGRAM_INVALID", "All variogram optimizer starts failed.")
  fit <- fits[[which.min(vapply(fits, function(z) z$value, numeric(1)))]]
  p <- afs_vgm_unpack_theta(fit$par, family)
  at_bound <- function(par, lim) is.finite(lim) & abs(par - lim) <= 1e-5 * (1 + abs(lim))
  boundary_names <- names(bnd$lower)[at_bound(fit$par, bnd$lower) | at_bound(fit$par, bnd$upper)]
  boundary <- length(boundary_names) > 0L
  # Weak identification: negligible structured fraction or range beyond extent.
  structured_fraction <- p$psill / max(p$nugget + p$psill, .Machine$double.eps)
  weak <- structured_fraction < 0.01 || p$range > extent
  boundary_reasons <- c(
    if (boundary) paste0("parameter(s) at fitting bound: ", paste(boundary_names, collapse=", ")),
    if (structured_fraction < 0.01) "structured fraction psill/(nugget+psill) < 0.01: range/shape weakly identified",
    if (p$range > extent) "fitted range exceeds the observed field extent: sill/range weakly identified"
  )
  pred <- afs_vgm_gamma(emp$distance, family, p$nugget, p$psill, p$range, p$shape)
  resid <- emp$gamma - pred
  w <- emp$np / pmax(pred, 0.01 * sill_scale)^2
  sse <- sum(resid^2)
  wsse <- sum(w * resid^2)
  k <- length(fit$par) + as.integer(method == "ml")  # + profiled mean (ML only; REML likelihood already integrates it out)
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
                               boundary = boundary || weak, boundary_reasons = boundary_reasons,
                               n_starts = length(fits),
                               transformed_lower = bnd$lower, transformed_upper = bnd$upper)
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
  w <- view$empirical$np / pmax(pred, 0.01 * max(view$empirical$gamma, na.rm=TRUE), na.rm=TRUE)^2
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
  k <- 3L + as.integer(family %in% c("matern", "stable", "cauchy", "generalized_cauchy")) + as.integer(method == "ml")  # + profiled mean (ML only)
  n <- length(vgm$values)
  aic <- -2 * ll + 2 * k
  aicc <- if (n > k + 1) aic + (2 * k * (k + 1)) / (n - k - 1) else NA_real_
  bic <- -2 * ll + log(n) * k
  pred <- afs_vgm_gamma(vgm$empirical$distance, family, nug, cp[[1L]], cp[[2L]], shape)
  e <- vgm$empirical$gamma - pred
  w <- vgm$empirical$np / pmax(pred, 0.01 * max(vgm$empirical$gamma, na.rm=TRUE))^2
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
      warnings = c(if (!ok) "optimizer/backend reported non-zero convergence or a singular fit", if (isTRUE(result$backend_diagnostics$boundary)) paste0("boundary/weak identification: ", paste(result$backend_diagnostics$boundary_reasons %||% "parameter at bound", collapse="; "))),
      object_hash = afs_hash(list(family = family, method = method, backend = selected, parameters = result$parameters, variogram = vgm$object_hash))
    ), class = "afs_vgm_fit"
  )
  out$cv <- afs_vgm_loocv(out)
  if (!ok) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0("Variogram family `", family, "` returned a non-zero/singular convergence status."))
  if (isTRUE(result$backend_diagnostics$boundary)) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0("Variogram family `", family, "` boundary/weak identification: ", paste(result$backend_diagnostics$boundary_reasons %||% "parameter at bound", collapse="; "), ". Inspect identifiability and sensitivity."))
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
