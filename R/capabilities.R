.afs_cap_cache <- new.env(parent = emptyenv())

afs_capability_registry <- function() {
  mk <- function(feature, scientific_family, backend, package, minimum_version_policy,
                 feature_implemented, regular, irregular, fixed_genotype, random_genotype,
                 anisotropy, kriging, bootstrap, bayesian, non_gaussian, prediction,
                 heritability, automatic_selection_allowed, validation_tier, notes) {
    data.frame(
      feature = feature, scientific_family = scientific_family, backend = backend,
      R_or_Python_package = package, minimum_version_policy = minimum_version_policy,
      feature_implemented = feature_implemented,
      supports_regular_grid = regular, supports_irregular_coordinates = irregular,
      supports_fixed_genotype = fixed_genotype, supports_random_genotype = random_genotype,
      supports_anisotropy = anisotropy, supports_kriging = kriging,
      supports_bootstrap = bootstrap, supports_bayesian = bayesian,
      supports_non_gaussian = non_gaussian, supports_prediction = prediction,
      supports_heritability = heritability,
      automatic_selection_allowed = automatic_selection_allowed,
      validation_tier = validation_tier, notes = notes, stringsAsFactors = FALSE
    )
  }
  rows <- list(
    mk("data_contract","foundations","core","agriFieldSpatial","0.1.0",TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.1.0"),
    mk("layout_semantics","foundations","core","agriFieldSpatial","0.1.0",TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.1.0"),
    mk("design_semantics","foundations","core","agriFieldSpatial","0.1.0",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.1.0"),
    mk("field_map","foundations","ggplot2","ggplot2","current import",TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.1.0"),
    mk("baseline_classical","classical","core","agriFieldSpatial","0.2.0",TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.2.0"),
    mk("mixed_baseline","mixed","baseline-router","lme4/nlme/sommer","0.2.0",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.2.0"),
    mk("empirical_variography","geostatistics","core","agriFieldSpatial","0.3.0",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"core","implemented 0.3.0; native empirical/directional/cloud engine"),
    mk("variogram_modeling","geostatistics","core","agriFieldSpatial","0.3.0",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,"core","implemented 0.3.0; conservative native WLS/OLS/ML/REML and ranking"),
    mk("variogram_gstat","geostatistics","gstat","gstat","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.3.0 WLS/OLS and nested fitting; public gstat kriging implemented 0.4.0"),
    mk("variogram_geoR","geostatistics","geoR","geoR","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.3.0 ML/REML fitting; geoR prediction adapter implemented 0.4.0"),
    mk("kriging_native","geostatistics","core","agriFieldSpatial","0.4.0",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,"core","implemented 0.4.0: point/surface/block/regression kriging and CV for validated native covariance families"),
    mk("variography_kriging","geostatistics","gstat","gstat","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,"tier1-optional","implemented 0.4.0: point/block/universal kriging and cross-validation adapter"),
    mk("geostat_likelihood","geostatistics","core","agriFieldSpatial","0.4.0",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,"core","implemented 0.4.0 native ML/REML fixed-mean correlated-residual model"),
    mk("geostat_likelihood_geoR","geostatistics","geoR","geoR","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier2-optional","implemented 0.4.0 likelihood adapter"),
    mk("geostat_likelihood_nlme","geostatistics","nlme","nlme","recommended package",TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.4.0 exponential/Gaussian/spherical GLS adapter"),
    mk("geostat_likelihood_georob","geostatistics","georob","georob","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier2-optional","implemented 0.4.0 Gaussian (RE)ML exponential/Gaussian/spherical adapter; robust sensitivity remains 0.7.0"),
    mk("cokriging_gstat","geostatistics","gstat","gstat","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier2-optional","implemented 0.4.0 LMC/cokriging adapter"),
    mk("spats_pspline","smoothing","SpATS","SpATS","adapter validation required",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,FALSE,"tier1-optional","implemented 0.5.0 SAP/PSANOVA adapter"),
    mk("row_column_model","mixed","rowcol-router","lme4/sommer","adapter validation required",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.5.0 explicit row/column effects via lme4 or sommer"),
    mk("ar1_1d","mixed","nlme","nlme","recommended package",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.5.0 one-dimensional AR1"),
    mk("ar1xar1_profile","mixed","core","agriFieldSpatial","0.5.0",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"core","implemented 0.5.0 native separable AR1xAR1 reference/profile solver"),
    mk("spde_matern","bayesian","INLA","INLA","adapter validation required",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,TRUE,TRUE,FALSE,"tier2-optional","implemented 0.5.0 SPDE/PC-prior adapter; broader Bayesian workflows 0.8.0"),
    mk("spatial_glmm","glmm","glmmTMB","glmmTMB","adapter validation required",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,"tier2-optional","implemented 0.5.0; advanced/experimental covariance route excluded from auto-selection"),
    mk("model_comparison","orchestration","core","agriFieldSpatial","0.6.0",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE,"core","implemented 0.6.0; Pareto/equivalence-aware scorecards with complete-case criterion selection"),
    mk("precision_gain","inference","core","agriFieldSpatial","0.6.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.6.0; metric-specific direction-aware gain"),
    mk("genetic_estimands","inference","core","agriFieldSpatial","0.6.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.6.0; BLUE/BLUP routing with capability-gated PEV/SED/heritability"),
    mk("blue_emmeans","inference","emmeans","emmeans","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.6.0 adjusted fixed-estimand adapter"),
    mk("robust_geostatistics","robust","georob","georob","adapter validation required",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier2-optional","implemented 0.7.0 as sensitivity analysis; never automatic replacement"),
    mk("influence_diagnostics","diagnostics","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,"core","implemented 0.7.0; diagnostic only and preserves raw observations"),
    mk("local_anomalies","diagnostics","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,"core","implemented 0.7.0 with native neighborhood statistics; spdep remains optional cross-check"),
    mk("spatial_residual_bundle","diagnostics","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,"core","implemented 0.7.0 residual-map/Moran/variogram/row-column bundle"),
    mk("bootstrap_core","uncertainty","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.7.0; dependence-aware resampling, failures retained"),
    mk("bootstrap_parallel","uncertainty","future.apply","future.apply","adapter validation required",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,"tier1-optional","implemented 0.7.0 optional parallel execution with reproducible seed streams"),
    mk("bootstrap_variogram","uncertainty","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,"core","implemented 0.7.0 parameter/family-selection stability with attempted/successful denominators"),
    mk("bootstrap_model_selection","uncertainty","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,TRUE,"core","implemented 0.7.0 with frozen candidate set and same response per replicate"),
    mk("bootstrap_precision_rank","uncertainty","core","agriFieldSpatial","0.7.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.7.0 paired precision and rank uncertainty"),
    mk("future_design","design","core","agriFieldSpatial","0.9.0",TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"core","implemented 0.9.0: native RCBD/simple row-column generation, paired evaluation, and auditable recommendation"),
    mk("future_design_fieldhub","design","FielDHub","FielDHub","adapter validation required",TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.9.0 optional specialized design-generation adapter"),
    mk("field_simulation","simulation","core","agriFieldSpatial","0.9.0",TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,"core","implemented 0.9.0 native Gaussian spatial/field and response simulation with truth retention"),
    mk("field_simulation_fieldsimr","simulation","FieldSimR","FieldSimR","adapter validation required",TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"tier1-optional","implemented 0.9.0 explicit FieldSimR adapter; backend-native arguments required"),
    mk("operating_characteristics","simulation","core","agriFieldSpatial","0.9.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.9.0: power/type-I error, prediction/selection metrics, MCSE, failure accounting"),
    mk("design_evaluation","design","core","agriFieldSpatial","0.9.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,"core","implemented 0.9.0 with paired truth IDs across candidates and Pareto-ready metrics"),
    mk("integrated_workflow","orchestration","core","agriFieldSpatial","0.9.0",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,"core","implemented 0.9.0; wrapper exposes all routing and can retain non-spatial baseline"),
    mk("scientific_report","communication","core","agriFieldSpatial","0.9.0",TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,"core","implemented 0.9.0 native Markdown; rich rendering optional and no analytical recomputation"),
    mk("field_visualization","visualization","desplot","desplot","adapter validation required",FALSE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,"planned-tier1","optional adapter"),
    mk("sta_interop","interoperability","statgenSTA","statgenSTA","adapter validation required",FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,FALSE,"planned-tier2","optional adapter"),
    mk("python_gstools","python","GSTools","gstools","adapter validation required",FALSE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"planned-tier3","optional Python cross-check"),
    mk("python_scikit_gstat","python","scikit-gstat","skgstat","adapter validation required",FALSE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,FALSE,FALSE,"planned-tier3","optional Python cross-check"),
    mk("python_pykrige","python","PyKrige","pykrige","adapter validation required",FALSE,TRUE,TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,"planned-tier3","optional Python cross-check"),
    mk("python_pymc","python","PyMC","pymc","adapter validation required",FALSE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,"planned-tier3","optional Python cross-check"),
    mk("bayes_spde","bayesian_spatial","INLA","INLA","official stable repository",TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE,FALSE,"tier2","implemented 0.8.0; explicit PC priors and mesh metadata required"),
    mk("bayes_ar1xar1","bayesian_lattice","INLA","INLA","official stable repository",TRUE,TRUE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,"tier2","implemented 0.8.0 as finite rho-grid integration with separable generic0 precision"),
    mk("bayes_mcmc","bayesian_spatial","spBayes/spNNGP/PyMC","spBayes/spNNGP/reticulate","current optional backends",TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,FALSE,"tier2_3","implemented 0.8.0; explicit backend-native priors; PyMC requires validated user bridge")
  )
  do.call(rbind, rows)
}

#' Inspect scientific/backend capabilities
#'
#' Distinguishes backend availability from feature implementation. An installed
#' backend does not imply that its `agriFieldSpatial` adapter is implemented in
#' the current release.
#'
#' @param refresh Recompute installed-version status.
#' @param python Inspect optional Python modules through `reticulate`.
#' @param details Return the full registry rather than a compact view.
#' @return An S3 `afs_capabilities` data frame. `backend_available` reports local
#'   software availability, `feature_implemented` reports the package release
#'   boundary, and `ready` is `TRUE` only when both are satisfied.
#' @examples
#' afs_capabilities(details=FALSE)
#' afs_capabilities()[afs_capabilities()$backend == "SpATS", ]
#' \dontrun{afs_capabilities(python=TRUE)}
#' @export

afs_capabilities <- function(refresh = FALSE, python = FALSE, details = TRUE) {
  afs_assert_flag(refresh, "refresh")
  afs_assert_flag(python, "python")
  afs_assert_flag(details, "details")
  key <- paste0("python=", python)

  if (!refresh && exists(key, envir = .afs_cap_cache, inherits = FALSE)) {
    full <- get(key, envir = .afs_cap_cache, inherits = FALSE)
  } else {
    reg <- afs_capability_registry()
    reg$backend_available <- FALSE
    reg$installed <- FALSE
    reg$installed_version <- NA_character_

    for (i in seq_len(nrow(reg))) {
      b <- reg$backend[i]
      pkg <- reg$R_or_Python_package[i]
      available <- FALSE
      version <- NA_character_

      if (b == "core") {
        available <- TRUE
        version <- afs_pkg_version()
      } else if (b == "ggplot2") {
        available <- requireNamespace("ggplot2", quietly = TRUE)
        if (available) version <- as.character(utils::packageVersion("ggplot2"))
      } else if (b == "baseline-router") {
        pkgs <- c("lme4", "nlme", "sommer")
        hit <- pkgs[vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
        available <- length(hit) > 0L
        if (available) version <- paste(vapply(hit, function(z) paste0(z, " ", utils::packageVersion(z)), character(1)), collapse = "; ")
      } else if (b == "rowcol-router") {
        pkgs <- c("lme4", "sommer")
        hit <- pkgs[vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
        available <- length(hit) > 0L
        if (available) version <- paste(vapply(hit, function(z) paste0(z, " ", utils::packageVersion(z)), character(1)), collapse = "; ")
      } else if (b == "spBayes/spNNGP/PyMC") {
        pkgs <- c("spBayes", "spNNGP", "reticulate")
        hit <- pkgs[vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
        available <- length(hit) > 0L
        if (available) version <- paste(vapply(hit, function(z) paste0(z, " ", utils::packageVersion(z)), character(1)), collapse = "; ")
      } else if (reg$scientific_family[i] != "python") {
        available <- requireNamespace(pkg, quietly = TRUE)
        if (available) version <- as.character(utils::packageVersion(pkg))
      } else if (python && requireNamespace("reticulate", quietly = TRUE)) {
        available <- isTRUE(tryCatch(reticulate::py_module_available(pkg), error = function(e) FALSE))
        if (available) version <- "available via reticulate"
      }

      reg$backend_available[i] <- available
      reg$installed[i] <- available
      reg$installed_version[i] <- version
    }

    reg$ready <- reg$feature_implemented & reg$backend_available
    class(reg) <- c("afs_capabilities", "data.frame")
    assign(key, reg, envir = .afs_cap_cache)
    full <- reg
  }

  if (!details) {
    out <- full[, c(
      "feature", "backend", "feature_implemented", "backend_available",
      "installed_version", "ready", "validation_tier", "notes"
    ), drop = FALSE]
    class(out) <- c("afs_capabilities", "data.frame")
    return(out)
  }
  full
}

#' Diagnose whether the local installation can execute a frozen plan
#'
#' @param plan Optional `AfsSpatialPlan`.
#' @param include_python Include optional Python inspection.
#' @param verbose Print a concise readiness summary.
#' @return An S3 `afs_doctor` object. This function never installs software and
#'   never treats an installed future backend as an implemented package feature.
#' @examples
#' afs_doctor(verbose=FALSE)
#' caps <- afs_capabilities(details=FALSE); head(caps)
#' \dontrun{afs_doctor(include_python=TRUE)}
#' @export

afs_doctor <- function(plan = NULL, include_python = FALSE, verbose = TRUE) {
  afs_assert_flag(include_python, "include_python")
  afs_assert_flag(verbose, "verbose")
  if (!is.null(plan) && !afs_is_s7(plan, AfsSpatialPlan)) {
    afs_abort("AFS_E_ARGUMENT", "`plan` must be NULL or an `AfsSpatialPlan`.")
  }

  caps <- afs_capabilities(refresh = TRUE, python = include_python, details = TRUE)
  if (is.null(plan)) {
    req <- caps[caps$validation_tier == "core", , drop = FALSE]
    title <- "Core 1.0.0 installation"
  } else {
    specs <- afs_prop(plan, "model_specs")
    key <- paste(specs$feature, specs$backend, sep = "::")
    ck <- paste(caps$feature, caps$backend, sep = "::")
    idx <- match(key, ck)
    if (anyNA(idx)) {
      afs_abort(
        "AFS_E_BACKEND_CAPABILITY",
        "The frozen plan contains a capability that is absent from the current registry. Rebuild the plan with this package release."
      )
    }
    req <- caps[idx, , drop = FALSE]
    title <- paste0("Plan readiness under 1.0.0: ", substr(afs_prop(plan, "metadata")$plan_hash, 1, 12))
  }

  state <- ifelse(
    req$ready,
    "READY",
    ifelse(
      !req$feature_implemented & req$backend_available,
      "PLANNED_BACKEND_AVAILABLE",
      ifelse(!req$feature_implemented, "PLANNED_BACKEND_MISSING", "BACKEND_MISSING")
    )
  )

  guidance <- vapply(seq_len(nrow(req)), function(i) {
    if (req$ready[i]) return("No installation action required.")
    if (!req$feature_implemented[i]) {
      if (req$backend_available[i]) {
        return("Backend detected, but this feature is scheduled for a later agriFieldSpatial release; it is not executable through 1.0.0.")
      }
      if (req$backend[i] == "INLA") {
        return("Feature is scheduled for a later release. Install INLA from the official R-INLA repository only when that module is implemented and required.")
      }
      return(paste0(
        "Feature is scheduled for a later release; backend `", req$R_or_Python_package[i],
        "` is also not available locally. No installation is required for the 1.0.0 core."
      ))
    }
    paste0("Install optional backend `", req$R_or_Python_package[i], "` to use this implemented capability.")
  }, character(1))

  status <- data.frame(
    feature = req$feature,
    backend = req$backend,
    feature_implemented = req$feature_implemented,
    backend_available = req$backend_available,
    version = req$installed_version,
    ready = req$ready,
    validation_tier = req$validation_tier,
    status = state,
    guidance = guidance,
    stringsAsFactors = FALSE
  )

  out <- structure(
    list(title = title, results = tibble::as_tibble(status), include_python = include_python),
    class = "afs_doctor"
  )
  if (verbose) {
    if (all(status$status == "READY")) {
      cli::cli_alert_success(paste0(title, ": requested capabilities are ready."))
    } else {
      cli::cli_alert_warning(paste0(
        title, ": ", sum(status$status != "READY"),
        " requested capability/capabilities are not executable through this release."
      ))
    }
  }
  out
}
