# Internal resampling/refit utilities -----------------------------------------

afs_recanonicalize_response <- function(data, response_values = NULL, rows = NULL,
                                         metadata_note = NULL) {
  dat <- afs_get_data(data)
  if (is.null(rows)) rows <- seq_len(nrow(dat))
  if (!is.numeric(rows) || !length(rows) || anyNA(rows) || any(rows < 1L) || any(rows > nrow(dat))) {
    afs_abort("AFS_E_ARGUMENT", "`rows` must identify one or more valid rows of canonical data.")
  }
  roles <- attr(dat, "afs_roles", exact = TRUE)
  dd <- as.data.frame(dat[rows, , drop = FALSE])
  if (!is.null(response_values)) {
    if (!is.numeric(response_values) || length(response_values) != nrow(dd) || any(!is.finite(response_values))) {
      afs_abort("AFS_E_ARGUMENT", "Bootstrap response values must be finite numeric values aligned with the resampled data.")
    }
    dd[[roles$response]] <- as.numeric(response_values)
  }
  md <- attr(dat, "afs_metadata", exact = TRUE) %||% list()
  if (!is.null(metadata_note)) md$bootstrap_note <- metadata_note
  out <- afs_data(
    dd, response = roles$response, plot_id = roles$plot_id,
    row = roles$row, col = roles$col, x = roles$x, y = roles$y,
    block = roles$block, replicate = roles$replicate, treatment = roles$treatment,
    genotype = roles$genotype, check = roles$check, subplot = roles$subplot,
    units = attr(dat, "afs_units", exact = TRUE), metadata = md, strict = TRUE
  )
  pol <- attr(dat, "afs_fixed_random_policy", exact = TRUE)
  if (!is.null(pol)) attr(out, "afs_fixed_random_policy") <- pol
  out
}

afs_rebuild_design <- function(data, design) {
  if (is.null(design)) return(NULL)
  if (!afs_is_s7(design, AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED", "A preserved `AfsDesign` is required for design-aware refitting.")
  roles <- afs_prop(design, "roles")
  pol <- afs_prop(design, "fixed_random_policy") %||% list()
  afs_design(
    data, type = afs_prop(design, "type"),
    experimental_unit = roles$experimental_unit %||% attr(data, "afs_plot_id", exact = TRUE),
    block = roles$block, replicate = roles$replicate,
    treatment = roles$treatment, genotype = roles$genotype, check = roles$check,
    fixed = pol$fixed_columns %||% pol$fixed,
    random = pol$random_columns %||% pol$random,
    strata = afs_prop(design, "randomization")$strata,
    metadata = list(parent_design_hash = afs_hash(afs_prop(design, "metadata"))), strict = TRUE
  )
}

afs_model_observed <- function(model) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "A fitted `afs_model` is required.")
  as.numeric(model$data[[model$response]])
}

afs_model_fitted_aligned <- function(model) {
  y <- afs_model_observed(model)
  r <- afs_model_residuals(model, "conditional")
  f <- y - r
  if (any(!is.finite(f[model$analysis_rows]))) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "Fitted values cannot be aligned with the preserved plot IDs for resampling.")
  }
  f
}

afs_model_fixed_coef <- function(model) {
  if (!afs_is_model(model)) return(numeric())
  out <- tryCatch({
    if (model$engine == "classical") stats::coef(model$fit)
    else if (model$engine == "lme4") lme4::fixef(model$fit)
    else if (model$engine == "nlme") nlme::fixed.effects(model$fit)
    else if (model$engine == "glmmTMB") glmmTMB::fixef(model$fit)$cond
    else if (model$engine %in% c("native_geostat", "native_ar1xar1", "sommer_profile")) model$fit$coefficients
    else if (model$engine == "georob") model$fit$coefficients
    else numeric()
  }, error = function(e) numeric())
  out <- as.numeric(out); names(out) <- names(tryCatch({
    if (model$engine == "classical") stats::coef(model$fit)
    else if (model$engine == "lme4") lme4::fixef(model$fit)
    else if (model$engine == "nlme") nlme::fixed.effects(model$fit)
    else if (model$engine == "glmmTMB") glmmTMB::fixef(model$fit)$cond
    else if (model$engine %in% c("native_geostat", "native_ar1xar1", "sommer_profile")) model$fit$coefficients
    else if (model$engine == "georob") model$fit$coefficients
    else numeric()
  }, error = function(e) numeric()))
  out
}

afs_model_fit_scalar <- function(model) {
  aic <- tryCatch(stats::AIC(model$fit), error = function(e) model$aic %||% NA_real_)
  if (!is.finite(aic)) aic <- tryCatch(as.numeric(model$fit$aic), error = function(e) NA_real_)
  rv <- tryCatch(stats::var(afs_model_residuals(model, "conditional"), na.rm = TRUE), error = function(e) NA_real_)
  c(aic = as.numeric(aic)[1L], residual_variance = rv)
}

afs_model_rank_vector <- function(model, term = "genotype") {
  g <- tryCatch({
    role <- afs_genetic_term_role(model, term)
    if (identical(role, "random")) afs_blup(model, term, interval = FALSE, reliability = FALSE)
    else afs_blue(model, term, vcov = FALSE, interval = FALSE)
  }, error = function(e) NULL)
  if (is.null(g) || is.null(g$estimates) || !all(c("level", "estimate") %in% names(g$estimates))) return(NULL)
  v <- as.numeric(g$estimates$estimate); names(v) <- as.character(g$estimates$level); v
}

afs_refit_model_template <- function(model, data) {
  if (!afs_is_model(model)) afs_abort("AFS_E_BACKEND_CAPABILITY", "Refitting requires an `afs_model` template.")
  dat <- afs_get_data(data)
  des <- afs_rebuild_design(dat, model$design)
  if (model$engine == "classical") {
    if (!inherits(model$fit, "lm")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Exact bootstrap refitting of stratified `aov` objects is not validated in 0.7.0.")
    return(afs_fit_classical(model$formula, dat, des))
  }
  if (model$engine %in% c("lme4", "nlme", "sommer")) {
    return(afs_fit_mixed(model$formula, random = model$random, data = dat, design = des,
                         engine = model$engine, REML = isTRUE(model$REML)))
  }
  if (model$engine %in% c("native_geostat", "geoR", "georob")) {
    eng <- switch(model$engine, native_geostat = "native", geoR = "geoR", georob = "georob")
    return(afs_fit_geostat(model$formula, dat, des,
                           covariance = model$covariance_family %||% model$backend_diagnostics$covariance %||% "exponential",
                           nugget = isTRUE((model$spatial_parameters$nugget %||% 0) > 0),
                           anisotropy = model$anisotropy %||% NULL,
                           method = if (isTRUE(model$REML)) "reml" else "ml", engine = eng))
  }
  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
    sp <- afs_ar1xar1(rho_row = model$rho_row %||% model$fit$rho_row,
                      rho_col = model$rho_col %||% model$fit$rho_col,
                      estimate = "both", nugget = isTRUE((model$fit$nugget %||% 0) > 0),
                      backend = "native_profile")
    return(afs_fit_ar1xar1(model$formula, dat, des, spec = sp, engine = "native_profile",
                           method = if (isTRUE(model$REML)) "reml" else "reml"))
  }
  if (model$engine == "SpATS") {
    bd <- model$backend_diagnostics %||% list()
    roles <- attr(dat, "afs_roles", exact = TRUE)
    return(afs_fit_spats(model$response, model$genotype, dat, des,
                         genotype_as = model$genotype_as %||% "fixed",
                         row = roles$row, col = roles$col,
                         spatial = toupper(sub("^spats_", "", model$spatial_structure %||% "spats_sap")),
                         nseg = bd$nseg %||% NULL, degree = bd$degree %||% 3,
                         nest.div = bd$nest.div %||% 2))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Bootstrap refitting is not validated for backend `", model$engine, "` in 0.7.0."))
}

afs_chol_sim <- function(mu, V) {
  if (!is.matrix(V) || nrow(V) != length(mu) || ncol(V) != length(mu)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained covariance matrix is not aligned to the model response.")
  }
  R <- tryCatch(chol(V + diag(1e-10, nrow(V))), error = function(e) NULL)
  if (is.null(R)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained covariance matrix is not positive definite enough for parametric simulation.")
  as.numeric(mu + t(R) %*% stats::rnorm(length(mu)))
}

afs_group_labels <- function(model, group, kind = "cluster") {
  dat <- model$data
  if (is.null(group)) {
    if (kind == "cluster" && !is.null(model$design)) group <- afs_prop(model$design, "block")
    if (kind == "block") {
      roles <- attr(dat, "afs_roles", exact = TRUE)
      if (!is.null(roles$row) && !is.null(roles$col)) {
        nr <- length(unique(dat[[roles$row]])); nc <- length(unique(dat[[roles$col]]))
        br <- max(1L, floor(sqrt(nr))); bc <- max(1L, floor(sqrt(nc)))
        rr <- rank(dat[[roles$row]], ties.method = "dense")
        cc <- rank(dat[[roles$col]], ties.method = "dense")
        return(paste((rr - 1L) %/% br, (cc - 1L) %/% bc, sep = ":"))
      }
    }
  }
  if (is.character(group) && length(group) == 1L && group %in% names(dat)) return(as.character(dat[[group]]))
  if (length(group) == nrow(dat)) return(as.character(group))
  afs_abort("AFS_E_REPLICATION", paste0("A valid ", kind, " definition aligned to all plots is required for this resampling method."))
}

afs_cluster_residual_resample <- function(model, labels) {
  r <- afs_model_residuals(model, "conditional")
  f <- afs_model_fitted_aligned(model)
  if (anyNA(labels) || length(labels) != length(r)) afs_abort("AFS_E_REPLICATION", "Resampling labels must be complete and aligned to all plots.")
  spl <- split(seq_along(labels), labels)
  sizes <- vapply(spl, length, integer(1))
  out <- rep(NA_real_, length(r))
  for (nm in names(spl)) {
    target <- spl[[nm]]; donors <- names(spl)[sizes == length(target)]
    if (!length(donors)) afs_abort("AFS_E_REPLICATION", "No donor cluster with matching size is available for residual-pattern resampling.")
    donor <- spl[[sample(donors, 1L)]]
    out[target] <- r[donor]
  }
  if (any(!is.finite(out))) afs_abort("AFS_E_REPLICATION", "Cluster residual resampling produced non-finite values.")
  f + out
}

afs_toroidal_residual_shift <- function(model) {
  dat <- model$data; roles <- attr(dat, "afs_roles", exact = TRUE)
  if (is.null(roles$row) || is.null(roles$col)) afs_abort("AFS_E_REPLICATION", "Toroidal spatial-block resampling requires complete row/column geometry.")
  rr <- sort(unique(dat[[roles$row]])); cc <- sort(unique(dat[[roles$col]]))
  if (length(rr) * length(cc) != nrow(dat)) afs_abort("AFS_E_REPLICATION", "Automatic toroidal spatial-block resampling requires a complete rectangular field grid.")
  key <- paste(dat[[roles$row]], dat[[roles$col]], sep = "::")
  grid <- expand.grid(.r = rr, .c = cc); idx <- match(paste(grid$.r, grid$.c, sep = "::"), key)
  if (anyNA(idx)) afs_abort("AFS_E_REPLICATION", "Automatic toroidal spatial-block resampling requires a complete rectangular field grid.")
  res <- afs_model_residuals(model, "conditional")[idx]
  M <- matrix(res, nrow = length(rr), ncol = length(cc), byrow = FALSE)
  sr <- sample.int(length(rr), 1L) - 1L; sc <- sample.int(length(cc), 1L) - 1L
  M2 <- M[c(((seq_along(rr) - 1L + sr) %% length(rr)) + 1L),
          c(((seq_along(cc) - 1L + sc) %% length(cc)) + 1L), drop = FALSE]
  shifted <- rep(NA_real_, nrow(dat)); shifted[idx] <- as.numeric(M2)
  afs_model_fitted_aligned(model) + shifted
}

afs_simulate_model_response <- function(model, method, block = NULL, cluster = NULL) {
  method <- afs_match(method, c("parametric", "conditional_spatial", "spatial_block", "design_cluster"), "method")
  y <- afs_model_observed(model); rows <- model$analysis_rows
  out <- y
  if (method == "parametric") {
    if (model$engine == "classical") {
      ss <- tryCatch(stats::sigma(model$fit), error = function(e) NA_real_)
      if (!is.finite(ss) || ss <= 0) afs_abort("AFS_E_BACKEND_CAPABILITY", "Classical parametric bootstrap requires a positive residual standard deviation.")
      out[rows] <- afs_model_fitted_aligned(model)[rows] + stats::rnorm(length(rows), 0, ss)
    } else if (model$engine == "lme4") {
      sm <- tryCatch(stats::simulate(model$fit, nsim = 1L, re.form = NULL)[[1L]], error = function(e) NULL)
      if (is.null(sm) || length(sm) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The lme4 backend could not generate an aligned parametric bootstrap response.")
      out[rows] <- as.numeric(sm)
    } else if (model$engine == "nlme") {
      sm <- tryCatch(stats::simulate(model$fit, nsim = 1L), error = function(e) NULL)
      if (is.null(sm)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme backend could not generate a validated parametric bootstrap response.")
      vals <- if (is.data.frame(sm)) as.numeric(sm[[ncol(sm)]]) else as.numeric(sm)
      if (length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme simulated response could not be aligned to preserved plot IDs.")
      out[rows] <- vals
    } else if (model$engine == "native_geostat") {
      mu <- afs_model_fitted_aligned(model)[rows]
      out[rows] <- afs_chol_sim(mu, model$fit$covariance_matrix)
    } else if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
      mu <- afs_model_fitted_aligned(model)[rows]
      out[rows] <- afs_chol_sim(mu, model$fit$covariance)
    } else if (model$engine == "SpATS") {
      sm <- tryCatch(stats::simulate(model$fit, nsim = 1L), error = function(e) NULL)
      vals <- suppressWarnings(as.numeric(sm))
      if (is.null(sm) || length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed SpATS backend does not expose a validated simulation route for this fit; use spatial-block bootstrap or developer-side precomputation.")
      out[rows] <- vals
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Parametric simulation is not validated for backend `", model$engine, "` in 0.7.0."))
    }
  } else if (method == "conditional_spatial") {
    if (model$engine == "native_geostat") {
      out[rows] <- afs_chol_sim(afs_model_fitted_aligned(model)[rows], model$fit$covariance_matrix)
    } else if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
      out[rows] <- afs_chol_sim(afs_model_fitted_aligned(model)[rows], model$fit$covariance)
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "`conditional_spatial` currently requires a fitted native geostatistical or AR1xAR1 covariance model.")
    }
  } else if (method == "spatial_block") {
    labels <- if (is.null(block)) NULL else afs_group_labels(model, block, "block")
    out <- if (is.null(labels)) afs_toroidal_residual_shift(model) else afs_cluster_residual_resample(model, labels)
  } else {
    labels <- afs_group_labels(model, cluster, "cluster")
    out <- afs_cluster_residual_resample(model, labels)
  }
  if (any(!is.finite(out[rows]))) afs_abort("AFS_E_REPLICATION", "The generated bootstrap response contains non-finite values in analysis rows.")
  out
}

afs_seed_stream <- function(B, seed = NULL) {
  if (!is.numeric(B) || length(B) != 1L || is.na(B) || B < 1L || B != as.integer(B)) afs_abort("AFS_E_ARGUMENT", "`B` must be a positive integer.")
  afs_with_seed(seed, sample.int(.Machine$integer.max, as.integer(B), replace = FALSE))
}
