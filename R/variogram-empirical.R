#' Empirical variography for agricultural field trials
#'
#' Computes an empirical semivariogram from an explicitly declared raw target or,
#' preferably, from residuals of a design-aware baseline. Lag definitions, pair
#' counts, coordinate semantics, estimator choice, and routing decisions are
#' retained so later model fitting is auditable.
#'
#' @param x An `afs_data` or `afs_model` object.
#' @param variable Optional numeric variable for explicitly exploratory raw-data variography.
#' @param model Optional `afs_model`; when supplied, conditional baseline residuals are used.
#' @param coordinates `auto`, `xy`, or `rowcol`.
#' @param estimator Matheron, Cressie-Hawkins, modulus-on-semivariance-scale, or backend default.
#' @param cutoff Maximum pair distance retained.
#' @param width Lag-bin width.
#' @param n_lags Number of lag bins when `width` is not supplied.
#' @param cloud Return the pairwise cloud instead of binned semivariances.
#' @param directional Compute common directional variograms.
#' @param alpha Axial azimuths in degrees, interpreted modulo 180.
#' @param tol.hor Horizontal angular tolerance in degrees.
#' @param backend `auto`, `native`, `gstat`, `geoR`, or `scikit-gstat`.
#' @param ... Reserved for backend-specific extensions.
#' @return An S3 `afs_variogram` object.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' des <- afs_design(d, "rcbd", block = "block", genotype = "genotype", fixed = "genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d, des)
#' v <- afs_variogram(m, n_lags = 8)
#' v
#' afs_variogram(d, variable = "yield", estimator = "cressie", n_lags = 8)
#' afs_variogram_directional(m, alpha = c(0, 90), tol.hor = 30)
#' @export
afs_variogram <- function(x, variable = NULL, model = NULL,
                          coordinates = c("auto", "xy", "rowcol"),
                          estimator = c("matheron", "cressie", "modulus", "backend"),
                          cutoff = NULL, width = NULL, n_lags = NULL, cloud = FALSE,
                          directional = FALSE, alpha = c(0, 45, 90, 135), tol.hor = 22.5,
                          backend = c("auto", "gstat", "geoR", "scikit-gstat", "native"), ...) {
  coordinates <- afs_match(coordinates, c("auto", "xy", "rowcol"), "coordinates")
  estimator <- afs_match(estimator, c("matheron", "cressie", "modulus", "backend"), "estimator")
  backend <- afs_match(backend, c("auto", "gstat", "geoR", "scikit-gstat", "native"), "backend")
  afs_assert_flag(cloud, "cloud")
  afs_assert_flag(directional, "directional")
  if (!is.numeric(alpha) || !length(alpha) || any(!is.finite(alpha))) afs_abort("AFS_E_ARGUMENT", "`alpha` must contain finite azimuths.")
  if (!is.numeric(tol.hor) || length(tol.hor) != 1L || !is.finite(tol.hor) || tol.hor <= 0 || tol.hor > 90) afs_abort("AFS_E_ARGUMENT", "`tol.hor` must be in (0, 90].")

  target <- afs_vgm_coordinate_target(x, variable = variable, model = model, coordinates = coordinates, require_adjusted = FALSE)
  pairs <- afs_vgm_pair_table(target)
  lag <- afs_vgm_auto_lags(pairs, cutoff = cutoff, width = width, n_lags = n_lags)
  pairs <- pairs[pairs$distance <= lag$cutoff & pairs$distance > 0, , drop = FALSE]
  if (nrow(pairs) < 6L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "Too few valid spatial pairs remain under the requested cutoff.")

  # The package-native empirical engine is the reference route in 0.3.0.
  # Optional backends are retained for cross-checking and later prediction layers.
  routed <- backend
  if (backend == "auto") routed <- "native"
  if (backend == "scikit-gstat") {
    if (!requireNamespace("reticulate", quietly = TRUE) || !reticulate::py_module_available("skgstat")) {
      afs_abort("AFS_E_BACKEND_MISSING", "Python backend `scikit-gstat` is not available through `reticulate`.")
    }
    afs_warn("AFS_W_BACKEND_FALLBACK", "The 0.3.0 empirical API uses the native reference estimator; `scikit-gstat` is available only for developer-side cross-checks in this release.")
    routed <- "native"
  }
  if (backend == "gstat" && !requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  if (backend == "geoR" && !requireNamespace("geoR", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `geoR` is not installed.")
  if (backend %in% c("gstat", "geoR")) {
    afs_warn("AFS_W_BACKEND_FALLBACK", paste0("The empirical object is computed by the package-native 0.3.0 reference engine; `", backend, "` remains recorded as the requested cross-check backend."))
    routed <- "native"
  }
  if (estimator == "backend") estimator <- "matheron"

  if (cloud) {
    emp <- tibble::as_tibble(pairs)
    typ <- "cloud"
  } else if (directional) {
    alpha <- sort(unique(alpha %% 180))
    tabs <- lapply(alpha, function(a) afs_vgm_bin_pairs(pairs, lag, estimator, alpha = a, tol.hor = tol.hor))
    emp <- if (length(tabs) && any(vapply(tabs, nrow, integer(1)) > 0L)) tibble::as_tibble(do.call(rbind, tabs[vapply(tabs, nrow, integer(1)) > 0L])) else tibble::tibble()
    typ <- "directional"
  } else {
    emp <- afs_vgm_bin_pairs(pairs, lag, estimator)
    typ <- "omnidirectional"
  }
  if (!nrow(emp)) afs_abort("AFS_E_VARIOGRAM_PAIRS", "No informative lag bins could be constructed from the requested pair geometry.")
  if (!cloud && !directional && !is.null(lag$requested_n_lags) &&
      length(unique(emp$lag)) < lag$requested_n_lags) {
    afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0(
      "Requested n_lags = ", lag$requested_n_lags, " but only ",
      length(unique(emp$lag)), " lag bin(s) contain pairs at width ",
      signif(lag$width, 4), " up to cutoff ", signif(lag$cutoff, 4),
      " (empty bins are omitted, not merged). Increase `cutoff` or reduce `n_lags` for fuller bins."))
  }
  if (!cloud && sum(emp$np >= 5L, na.rm = TRUE) < 2L) {
    afs_warn("AFS_W_VARIOGRAM_UNSTABLE", "Fewer than two lag bins contain at least five pairs; theoretical model fitting may be weakly identified.")
  }

  routing <- tibble::tibble(
    step = "empirical_variogram",
    requested_backend = backend,
    selected_backend = routed,
    estimator = estimator,
    coordinate_system = target$coordinate_system,
    raw_response = !target$adjusted,
    note = if (target$adjusted) "design-aware baseline residual target" else "explicit exploratory raw-data target"
  )
  out <- structure(
    list(
      empirical = emp,
      pairs = pairs,
      type = typ,
      target = target$target,
      adjusted = target$adjusted,
      values = target$values,
      coords = target$coords,
      plot_id = target$plot_id,
      source_data = target$data,
      source_model = target$model,
      coordinate_system = target$coordinate_system,
      coordinate_units = target$coordinate_units,
      estimator = estimator,
      cutoff = lag$cutoff,
      width = lag$width,
      n_lags = lag$n_lags,
      alpha = if (directional) sort(unique(alpha %% 180)) else NULL,
      tol_hor = if (directional) tol.hor else NULL,
      backend = routed,
      requested_backend = backend,
      sampled = FALSE,
      formal_fit_allowed = TRUE,
      routing_log = routing,
      backend_diagnostics = list(),
      object_hash = afs_hash(list(empirical = emp, target = target$target, coordinates = target$coordinate_system, estimator = estimator))
    ),
    class = "afs_variogram"
  )
  if (!target$adjusted) {
    afs_warn("AFS_W_RAW_SPATIAL_TARGET", "This variogram uses an explicitly declared raw response. For model-selection decisions, prefer residuals from a design-aware baseline so treatment or block structure is not mistaken for spatial dependence.")
  }
  out
}

#' Directional empirical variograms
#'
#' @param x An `afs_data` or `afs_model`.
#' @param variable Optional raw numeric variable.
#' @param model Optional design-aware baseline model.
#' @param alpha Axial azimuths in degrees.
#' @param tol.hor Angular tolerance.
#' @param bandwidth Optional perpendicular bandwidth in coordinate units.
#' @param cutoff,width Lag geometry.
#' @param coordinates Coordinate system.
#' @param backend Requested backend/cross-check route.
#' @param ... Reserved.
#' @return An S3 directional `afs_variogram`.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' afs_variogram_directional(m, alpha = c(0, 90), tol.hor = 30)
#' afs_variogram_directional(d, variable = "yield", alpha = c(0,45,90,135))
#' \dontrun{afs_anisotropy(afs_variogram_directional(m))}
#' @export
afs_variogram_directional <- function(x, variable = NULL, model = NULL,
                                      alpha = c(0, 45, 90, 135), tol.hor = 22.5,
                                      bandwidth = NULL, cutoff = NULL, width = NULL,
                                      coordinates = "auto", backend = "auto", ...) {
  if (!is.numeric(alpha) || !length(alpha) || any(!is.finite(alpha))) afs_abort("AFS_E_ARGUMENT", "`alpha` must contain finite azimuths.")
  if (!is.numeric(tol.hor) || length(tol.hor) != 1L || !is.finite(tol.hor) || tol.hor <= 0 || tol.hor > 90) afs_abort("AFS_E_ARGUMENT", "`tol.hor` must be in (0, 90].")
  if (!is.null(bandwidth) && (!is.numeric(bandwidth) || length(bandwidth) != 1L || !is.finite(bandwidth) || bandwidth <= 0)) afs_abort("AFS_E_ARGUMENT", "`bandwidth` must be NULL or a positive finite scalar.")
  target <- afs_vgm_coordinate_target(x, variable = variable, model = model, coordinates = coordinates, require_adjusted = FALSE)
  pairs <- afs_vgm_pair_table(target)
  lag <- afs_vgm_auto_lags(pairs, cutoff = cutoff, width = width, n_lags = NULL)
  pairs <- pairs[pairs$distance <= lag$cutoff & pairs$distance > 0, , drop = FALSE]
  alpha <- sort(unique(alpha %% 180))
  tabs <- lapply(alpha, function(a) afs_vgm_bin_pairs(pairs, lag, "matheron", alpha = a, tol.hor = tol.hor, bandwidth = bandwidth))
  support <- vapply(tabs, function(z) sum(z$np, na.rm = TRUE), numeric(1))
  unavailable <- alpha[support < 6]
  if (length(unavailable)) {
    afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0("Directional pair support is low for azimuth(s): ", paste(unavailable, collapse = ", "), ". These directions are retained with their observed support rather than pooled."))
  }
  keep <- vapply(tabs, nrow, integer(1)) > 0L
  if (!any(keep)) afs_abort("AFS_E_VARIOGRAM_PAIRS", "Directional pair support is insufficient under the requested angles/tolerance.")
  emp <- tibble::as_tibble(do.call(rbind, tabs[keep]))
  requested <- afs_match(backend, c("auto", "native", "gstat", "geoR"), "backend")
  if (requested == "gstat" && !requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  if (requested == "geoR" && !requireNamespace("geoR", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `geoR` is not installed.")
  out <- structure(
    list(
      empirical = emp, pairs = pairs, type = "directional", target = target$target,
      adjusted = target$adjusted, values = target$values, coords = target$coords,
      plot_id = target$plot_id, source_data = target$data, source_model = target$model,
      coordinate_system = target$coordinate_system, coordinate_units = target$coordinate_units,
      estimator = "matheron", cutoff = lag$cutoff, width = lag$width,
      n_lags = lag$n_lags, alpha = alpha, tol_hor = tol.hor, bandwidth = bandwidth,
      backend = "native", requested_backend = requested, sampled = FALSE,
      formal_fit_allowed = TRUE,
      direction_support = tibble::tibble(direction = alpha, pairs = support, available = support >= 6),
      routing_log = tibble::tibble(step = "directional_variogram", requested_backend = requested, selected_backend = "native", note = "common native pair allocation preserves unavailable directions"),
      backend_diagnostics = list(),
      object_hash = afs_hash(list(empirical = emp, alpha = alpha, tol = tol.hor, bandwidth = bandwidth))
    ), class = "afs_variogram"
  )
  if (!target$adjusted) afs_warn("AFS_W_RAW_SPATIAL_TARGET", "Directional variography is using a raw response; interpret anisotropy descriptively unless the design has already been accounted for.")
  out
}

#' Variogram cloud with plot-pair identities
#'
#' @param x An `afs_data` or `afs_model`.
#' @param variable Optional raw numeric variable.
#' @param model Optional baseline model.
#' @param cutoff Optional maximum pair distance.
#' @param max_pairs Maximum number of pairs retained for visualization.
#' @param sample_pairs Whether to deterministically subsample when `max_pairs` is exceeded.
#' @param seed Optional seed used only for pair visualization sampling.
#' @param backend Requested backend label.
#' @param ... Reserved.
#' @return An `afs_variogram` cloud. A sampled cloud is marked as unsuitable for formal fitting.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' afs_variogram_cloud(m, cutoff = 6)
#' afs_variogram_cloud(d, variable = "yield", max_pairs = 100, sample_pairs = TRUE, seed = 17)
#' v <- afs_variogram(m); head(v$pairs)
#' @export
afs_variogram_cloud <- function(x, variable = NULL, model = NULL, cutoff = NULL,
                                max_pairs = Inf, sample_pairs = FALSE, seed = NULL,
                                backend = "gstat", ...) {
  afs_assert_flag(sample_pairs, "sample_pairs")
  if (!is.numeric(max_pairs) || length(max_pairs) != 1L || is.na(max_pairs) || max_pairs <= 0) afs_abort("AFS_E_ARGUMENT", "`max_pairs` must be a positive number or `Inf`.")
  target <- afs_vgm_coordinate_target(x, variable = variable, model = model, coordinates = "auto", require_adjusted = FALSE)
  pairs <- afs_vgm_pair_table(target)
  if (!is.null(cutoff)) {
    if (!is.numeric(cutoff) || length(cutoff) != 1L || !is.finite(cutoff) || cutoff <= 0) afs_abort("AFS_E_ARGUMENT", "`cutoff` must be NULL or a positive finite scalar.")
    pairs <- pairs[pairs$distance <= cutoff, , drop = FALSE]
  }
  if (nrow(pairs) < 3L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "Too few spatial pairs remain for a variogram cloud.")
  sampled <- FALSE
  if (is.finite(max_pairs) && nrow(pairs) > max_pairs) {
    if (!sample_pairs) afs_abort("AFS_E_ARGUMENT", "The cloud exceeds `max_pairs`; set `sample_pairs = TRUE` to create a visualization-only deterministic subsample.")
    idx <- afs_with_seed(seed, sample.int(nrow(pairs), size = as.integer(max_pairs), replace = FALSE))
    pairs <- pairs[sort(idx), , drop = FALSE]
    sampled <- TRUE
  }
  requested <- afs_match(backend, c("gstat", "native", "auto"), "backend")
  if (requested == "gstat" && !requireNamespace("gstat", quietly = TRUE)) requested <- "native"
  out <- structure(
    list(
      empirical = tibble::as_tibble(pairs), pairs = pairs, type = "cloud",
      target = target$target, adjusted = target$adjusted, values = target$values,
      coords = target$coords, plot_id = target$plot_id, source_data = target$data,
      source_model = target$model, coordinate_system = target$coordinate_system,
      coordinate_units = target$coordinate_units, estimator = "pairwise",
      cutoff = cutoff, width = NULL, n_lags = NULL, backend = "native",
      requested_backend = backend, sampled = sampled,
      formal_fit_allowed = !sampled,
      seed = if (is.null(seed)) NULL else as.integer(seed),
      routing_log = tibble::tibble(step = "variogram_cloud", requested_backend = backend, selected_backend = "native", sampled = sampled, note = if (sampled) "visualization only; sampled clouds cannot be used for formal fitting" else "complete pair cloud"),
      backend_diagnostics = list(),
      object_hash = afs_hash(list(pairs = pairs, target = target$target, sampled = sampled, seed = seed))
    ), class = "afs_variogram"
  )
  if (sampled) afs_warn("AFS_W_VARIOGRAM_UNSTABLE", "The returned variogram cloud is a visualization-only pair subsample and is marked `formal_fit_allowed = FALSE`.")
  out
}
