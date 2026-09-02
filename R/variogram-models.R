#' Generate admissible variogram model candidates
#'
#' Candidate generation is target-aware. Models that are useful only as intrinsic
#' semivariograms are not silently offered for covariance-based kriging or
#' simulation. Expert families remain excluded from automatic candidate sets.
#'
#' @param x Optional `afs_variogram` used to inherit estimator and lag metadata.
#' @param target `fit`, `kriging`, or `simulation`.
#' @param families `recommended`, `all`, or an explicit character vector.
#' @param nested Whether nested structures may be proposed by downstream code.
#' @param backend `auto`, `native`, `gstat`, or `geoR`.
#' @param tier_max Maximum validation tier included.
#' @param include_expert Include Tier 3 families.
#' @return A list of S7 `AfsVariogramSpec` objects with a registry table in the `registry` attribute.
#' @examples
#' afs_variogram_candidates(target = "fit")
#' afs_variogram_candidates(target = "kriging", families = c("exponential", "spherical", "power"))
#' afs_variogram_candidates(target = "fit", families = "all", tier_max = 2)
#' @export
afs_variogram_candidates <- function(x = NULL, target = c("fit", "kriging", "simulation"),
                                     families = "recommended", nested = FALSE,
                                     backend = "auto", tier_max = 2, include_expert = FALSE) {
  target <- afs_match(target, c("fit", "kriging", "simulation"), "target")
  afs_assert_flag(nested, "nested")
  afs_assert_flag(include_expert, "include_expert")
  if (!is.numeric(tier_max) || length(tier_max) != 1L || !is.finite(tier_max) || tier_max < 1 || tier_max > 3) afs_abort("AFS_E_ARGUMENT", "`tier_max` must be 1, 2, or 3.")
  backend <- afs_match(backend, c("auto", "native", "gstat", "geoR"), "backend")
  if (!is.null(x) && !inherits(x, "afs_variogram")) afs_abort("AFS_E_ARGUMENT", "`x` must be NULL or an `afs_variogram` object.")
  reg <- .afs_vgm_family_registry()
  if (!include_expert) tier_max <- min(as.integer(tier_max), 2L)
  reg <- reg[reg$tier <= tier_max, , drop = FALSE]
  if (is.character(families) && length(families) == 1L && families == "recommended") {
    reg <- reg[reg$recommended, , drop = FALSE]
  } else if (!(is.character(families) && length(families) == 1L && families == "all")) {
    if (!is.character(families) || !length(families)) afs_abort("AFS_E_ARGUMENT", "`families` must be `recommended`, `all`, or a character vector of family names.")
    canonical <- unique(vapply(families, function(z) afs_vgm_family_row(z)$family[[1L]], character(1)))
    reg <- reg[reg$family %in% canonical, , drop = FALSE]
  }
  if (target == "kriging") reg <- reg[reg$kriging_admissible, , drop = FALSE]
  if (target == "simulation") reg <- reg[reg$simulation_admissible, , drop = FALSE]
  if (backend == "native") reg <- reg[reg$native_fit, , drop = FALSE]
  if (backend == "gstat") reg <- reg[reg$gstat_fit, , drop = FALSE]
  if (backend == "geoR") reg <- reg[reg$geoR_fit, , drop = FALSE]
  if (!nrow(reg)) afs_abort("AFS_E_VARIOGRAM_INVALID", "No variogram families remain after target, tier, and backend admissibility filtering.")

  estimator <- if (inherits(x, "afs_variogram")) x$estimator else NULL
  cutoff <- if (inherits(x, "afs_variogram")) x$cutoff else NULL
  width <- if (inherits(x, "afs_variogram")) x$width else NULL
  specs <- lapply(seq_len(nrow(reg)), function(i) {
    r <- reg[i, , drop = FALSE]
    chosen_backend <- backend
    if (backend == "auto") {
      chosen_backend <- if (isTRUE(r$native_fit)) "native" else if (isTRUE(r$gstat_fit)) "gstat" else "geoR"
    }
    afs_vgm_spec(
      r$family[[1L]], estimator = estimator, cutoff = cutoff, width = width,
      nugget_policy = "estimate", backend = chosen_backend,
      metadata = list(
        target = target, validation_tier = paste0("tier", r$tier[[1L]]),
        nested_allowed = nested, auto_recommended = isTRUE(r$recommended[[1L]]),
        generated_by = "afs_variogram_candidates", generated_version = afs_pkg_version()
      )
    )
  })
  names(specs) <- reg$family
  attr(specs, "registry") <- tibble::as_tibble(reg)
  attr(specs, "target") <- target
  attr(specs, "backend") <- backend
  class(specs) <- c("afs_variogram_candidates", "list")
  specs
}

#' Construct a nested variogram specification
#'
#' @param ... Optional component specifications supplied directly.
#' @param components A list of `AfsVariogramSpec` objects or family labels.
#' @param nugget Include an estimated nugget component.
#' @param constraints Optional named component constraints retained for fitting.
#' @param backend Backend expected to fit the nested structure.
#' @return An S7 `AfsVariogramSpec` representing a named nested model.
#' @examples
#' c1 <- afs_variogram_candidates(families = c("exponential", "spherical"))
#' afs_variogram_nested(components = c1, nugget = TRUE)
#' afs_variogram_nested(components = c("exponential", "matern"), backend = "gstat")
#' \dontrun{data(afs_wheat_grid); d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col"); afs_variogram_fit(afs_variogram(d, variable="yield"), candidates = list(afs_variogram_nested(components=c("exponential","spherical"))))}
#' @export
afs_variogram_nested <- function(..., components, nugget = TRUE,
                                  constraints = NULL, backend = "gstat") {
  afs_assert_flag(nugget, "nugget")
  backend <- afs_match(backend, c("gstat", "native"), "backend")
  dots <- list(...)
  if (length(dots)) {
    if (missing(components)) components <- dots else components <- c(dots, components)
  }
  if (missing(components) || is.null(components) || !length(components)) afs_abort("AFS_E_VARIOGRAM_INVALID", "A nested variogram requires at least one structured component.")
  if (!is.list(components)) components <- as.list(components)
  specs <- lapply(components, function(z) {
    if (afs_is_s7(z, AfsVariogramSpec)) return(z)
    if (is.character(z) && length(z) == 1L) return(afs_vgm_spec(z, backend = backend))
    afs_abort("AFS_E_VARIOGRAM_INVALID", "Each nested component must be an `AfsVariogramSpec` or one family label.")
  })
  fam <- vapply(specs, function(z) as.character(afs_prop(z, "family")), character(1))
  if (any(fam == "nugget")) afs_abort("AFS_E_VARIOGRAM_INVALID", "Do not place an explicit nugget in `components`; use the `nugget` argument.")
  if (is.null(names(specs)) || any(!nzchar(names(specs)))) names(specs) <- paste0(fam, "_", seq_along(specs))
  if (anyDuplicated(names(specs))) afs_abort("AFS_E_VARIOGRAM_INVALID", "Nested components must have unique names.")
  if (!is.null(constraints) && !is.list(constraints)) afs_abort("AFS_E_VARIOGRAM_INVALID", "`constraints` must be NULL or a named list.")
  if (backend == "native" && length(specs) > 1L) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The 0.3.0 native fitter estimates one structured component at a time. Multi-component nested fitting requires the optional `gstat` backend.")
  }
  krige_ok <- all(vapply(specs, function(z) isTRUE(afs_prop(z, "kriging_admissibility")$kriging), logical(1)))
  AfsVariogramSpec(
    family = "nested", estimator = NULL, cutoff = NULL, width = NULL,
    lag_definition = NULL, direction = NULL, tolerance = NULL,
    nugget_policy = if (nugget) "estimate" else "none",
    anisotropy = NULL, nested_components = specs,
    fit_method = NULL, selection_metrics = NULL,
    kriging_admissibility = list(covariance_valid = krige_ok, kriging = krige_ok, simulation = krige_ok),
    backend = backend,
    parameterization = list(constraints = constraints, component_names = names(specs)),
    metadata = list(validation_tier = "tier2", generated_by = "afs_variogram_nested", generated_version = afs_pkg_version())
  )
}
