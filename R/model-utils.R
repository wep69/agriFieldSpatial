# Internal model utilities ----------------------------------------------------

afs_is_model <- function(x) inherits(x, "afs_model")

afs_assert_design_matches <- function(data, design) {
  if (is.null(design)) return(invisible(TRUE))
  if (!afs_is_s7(design, AfsDesign)) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", "`design` must be an `AfsDesign` object.")
  }
  dh <- afs_prop(design, "metadata")$data_hash
  if (!identical(dh, attr(data, "afs_hash", exact = TRUE))) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "The design was not created from this canonical data state.")
  }
  invisible(TRUE)
}

afs_as_formula <- function(x, arg = "formula") {
  if (inherits(x, "formula")) return(x)
  if (is.character(x) && length(x) == 1L && nzchar(x)) {
    return(stats::as.formula(x, env = parent.frame()))
  }
  afs_abort("AFS_E_ARGUMENT", paste0("`", arg, "` must be a formula or one formula string."))
}

afs_random_formula <- function(random, data, design = NULL) {
  if (is.null(random)) {
    if (!is.null(design)) {
      pol <- afs_prop(design, "fixed_random_policy")
      cols <- unique(pol$random_columns %||% character())
      cols <- intersect(cols, names(data))
      if (length(cols)) {
        return(stats::as.formula(paste0("~ 1 | ", cols[[1L]])))
      }
    }
    return(NULL)
  }
  if (inherits(random, "formula")) return(random)
  if (is.character(random) && length(random) == 1L && nzchar(random)) {
    txt <- trimws(random)
    if (grepl("~", txt, fixed = TRUE)) return(stats::as.formula(txt, env = parent.frame()))
    if (grepl("|", txt, fixed = TRUE)) return(stats::as.formula(paste0("~ ", txt), env = parent.frame()))
    if (txt %in% names(data)) return(stats::as.formula(paste0("~ 1 | ", txt), env = parent.frame()))
  }
  afs_abort("AFS_E_ARGUMENT", "`random` must be NULL, a random-effects formula, or a grouping-column name.")
}

afs_model_frame_data <- function(data, fit) {
  n <- nrow(data)
  keep <- rep(TRUE, n)
  na_act <- tryCatch(stats::na.action(fit), error = function(e) NULL)
  if (!is.null(na_act)) {
    omit <- as.integer(na_act)
    omit <- omit[is.finite(omit) & omit >= 1L & omit <= n]
    keep[omit] <- FALSE
  }
  keep
}

afs_model_residuals <- function(model, type = c("conditional", "marginal", "pearson", "standardized", "dharma")) {
  type <- afs_match(type, c("conditional", "marginal", "pearson", "standardized", "dharma"), "type")
  if (!afs_is_model(model)) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", "Residual extraction for mapping requires an `afs_model` fitted through `agriFieldSpatial` so stable plot IDs are preserved.")
  }
  fit <- model$fit
  engine <- model$engine
  n <- nrow(model$data)
  out <- rep(NA_real_, n)

  if (type == "dharma") {
    if (!requireNamespace("DHARMa", quietly = TRUE)) {
      afs_abort("AFS_E_BACKEND_MISSING", "`type = 'dharma'` requires the optional package `DHARMa`.")
    }
    sim <- tryCatch(DHARMa::simulateResiduals(fittedModel = fit, plot = FALSE), error = function(e) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("DHARMa could not simulate residuals for backend `", engine, "`: ", conditionMessage(e)))
    })
    vals <- as.numeric(sim$scaledResiduals)
    if (length(vals) == n) return(vals)
    idx <- model$analysis_rows
    out[idx] <- vals
    return(out)
  }

  vals <- tryCatch({
    if (engine == "classical") {
      if (type == "standardized") stats::rstandard(fit)
      else if (type == "pearson") stats::residuals(fit, type = "pearson")
      else stats::residuals(fit)
    } else if (engine == "lme4") {
      if (type == "marginal") {
        yy <- stats::model.response(stats::model.frame(fit))
        yy - as.numeric(stats::predict(fit, re.form = NA))
      } else if (type == "pearson") {
        stats::residuals(fit, type = "pearson")
      } else if (type == "standardized") {
        stats::residuals(fit) / stats::sigma(fit)
      } else stats::residuals(fit)
    } else if (engine == "nlme") {
      if (type == "marginal") stats::residuals(fit, level = 0)
      else if (type == "pearson") stats::residuals(fit, type = "pearson")
      else if (type == "standardized") stats::residuals(fit, type = "normalized")
      else stats::residuals(fit, type = "response")
    } else if (engine == "glmmTMB") {
      r <- tryCatch(stats::residuals(fit, type = if (type == "pearson") "pearson" else "response"), error = function(e) NULL)
      if (is.null(r)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed `glmmTMB` object does not expose residuals through the validated adapter.")
      if (type == "standardized") {
        ss <- tryCatch(stats::sigma(fit), error = function(e) NA_real_)
        if (is.finite(ss) && ss > 0) r <- r / ss
      }
      as.numeric(r)
    } else if (engine == "SpATS") {
      r <- tryCatch(as.numeric(fit$residuals), error = function(e) NULL)
      if (is.null(r)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The fitted SpATS object does not expose residuals through the validated adapter.")
      if (type == "standardized") {
        ss <- tryCatch(sqrt(as.numeric(fit$psi[1])), error = function(e) NA_real_)
        if (is.finite(ss) && ss > 0) r <- r / ss
      }
      r
    } else if (engine %in% c("native_ar1xar1", "sommer_profile")) {
      r <- as.numeric(fit$residuals)
      if (type == "standardized") {
        ss <- stats::sd(r, na.rm = TRUE)
        if (is.finite(ss) && ss > 0) r <- r / ss
      }
      r
    } else if (engine == "INLA_spde") {
      fv <- tryCatch(as.numeric(model$fitted_summary$mean), error = function(e) NULL)
      rows <- model$analysis_rows
      yy <- tryCatch(as.numeric(stats::model.response(stats::model.frame(model$formula, data = model$data, na.action = stats::na.omit))), error = function(e) NULL)
      if (is.null(fv) || is.null(yy) || length(fv) != length(yy)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained INLA-SPDE summaries cannot be aligned to residuals.")
      r <- yy - fv
      if (type == "standardized") {
        ss <- stats::sd(r, na.rm = TRUE); if (is.finite(ss) && ss > 0) r <- r / ss
      }
      r
    } else if (engine == "sommer") {
      r <- tryCatch(stats::residuals(fit), error = function(e) NULL)
      if (is.null(r) && !is.null(fit$residuals)) r <- fit$residuals
      if (is.null(r)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed `sommer` version does not expose residuals through the validated adapter.")
      as.numeric(r)
    } else if (engine == "native_geostat") {
      r <- as.numeric(fit$residuals)
      if (type == "standardized") r <- r / stats::sd(r, na.rm = TRUE)
      r
    } else if (engine == "geoR") {
      r <- tryCatch(as.numeric(stats::residuals(fit, spatial = FALSE)), error = function(e) NULL)
      if (is.null(r)) r <- tryCatch(as.numeric(fit$data - fit$fitted.values), error = function(e) NULL)
      if (is.null(r)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed `geoR` object does not expose residuals through the validated adapter.")
      if (type == "standardized") r <- r / stats::sd(r, na.rm = TRUE)
      r
    } else if (engine == "georob") {
      r <- tryCatch(as.numeric(stats::residuals(fit, type = if (type == "standardized") "pearson" else "response")), error = function(e) NULL)
      if (is.null(r)) r <- tryCatch(as.numeric(fit$residuals), error = function(e) NULL)
      if (is.null(r)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed `georob` object does not expose residuals through the validated adapter.")
      if (type == "standardized") r <- r / stats::sd(r, na.rm = TRUE)
      r
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Residual adapter not available for engine `", engine, "`."))
    }
  }, error = function(e) {
    if (inherits(e, "afs_error")) stop(e)
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Residual extraction failed for backend `", engine, "`: ", conditionMessage(e)))
  })

  vals <- as.numeric(vals)
  if (length(vals) == n) return(vals)
  idx <- model$analysis_rows
  if (length(vals) != length(idx)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The backend residual vector cannot be aligned to the preserved plot IDs.")
  }
  out[idx] <- vals
  out
}

afs_model_target <- function(x, model = NULL, variable = NULL, require_adjusted = FALSE) {
  if (afs_is_model(x) && is.null(model)) model <- x
  if (!is.null(model)) {
    if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "`model` must be an `afs_model` fitted through `agriFieldSpatial`.")
    return(list(
      data = model$data,
      values = afs_model_residuals(model, "conditional"),
      label = "baseline residual",
      model = model,
      adjusted = TRUE
    ))
  }
  dat <- afs_get_data(x)
  if (is.null(variable)) {
    if (require_adjusted) {
      afs_abort("AFS_E_DESIGN_UNDEFINED", "Residual spatial diagnosis requires a valid design-aware baseline or an explicitly declared exploratory raw-data target.")
    }
    variable <- attr(dat, "afs_response", exact = TRUE)
  }
  variable <- afs_col(dat, variable, "variable", TRUE)
  if (!is.numeric(dat[[variable]])) afs_abort("AFS_E_ARGUMENT", "The spatial diagnostic target must be numeric.")
  list(data = dat, values = as.numeric(dat[[variable]]), label = variable, model = NULL, adjusted = FALSE)
}

afs_model_bundle <- function(fit, data, design, formula, engine, role = "baseline", random = NULL,
                             REML = NULL, routing_log = NULL, backend_diagnostics = list()) {
  pid_col <- attr(data, "afs_plot_id", exact = TRUE)
  keep <- tryCatch(afs_model_frame_data(data, fit), error = function(e) rep(TRUE, nrow(data)))
  structure(
    list(
      fit = fit,
      data = data,
      design = design,
      formula = formula,
      random = random,
      engine = engine,
      role = role,
      REML = REML,
      plot_id = as.character(data[[pid_col]]),
      analysis_rows = which(keep),
      response = attr(data, "afs_response", exact = TRUE),
      routing_log = routing_log,
      backend_diagnostics = backend_diagnostics,
      data_hash = attr(data, "afs_hash", exact = TRUE),
      model_hash = afs_hash(list(formula = deparse(formula), random = if (is.null(random)) NULL else deparse(random), engine = engine, data_hash = attr(data, "afs_hash", exact = TRUE)))
    ),
    class = c("afs_model", paste0("afs_model_", engine))
  )
}

afs_coord_data <- function(data, coordinates = c("rowcol", "xy")) {
  coordinates <- afs_match(coordinates, c("rowcol", "xy"), "coordinates")
  roles <- attr(data, "afs_roles", exact = TRUE)
  if (coordinates == "rowcol") {
    if (is.null(roles$row) || is.null(roles$col)) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column coordinates are required for this diagnostic.")
    out <- data.frame(.afs_x = as.numeric(data[[roles$col]]), .afs_y = as.numeric(data[[roles$row]]))
  } else {
    if (is.null(roles$x) || is.null(roles$y)) afs_abort("AFS_E_COORDINATE_INVALID", "Metric x/y coordinates are required for this diagnostic.")
    out <- data.frame(.afs_x = as.numeric(data[[roles$x]]), .afs_y = as.numeric(data[[roles$y]]))
  }
  if (sum(stats::complete.cases(out)) < 3L) afs_abort("AFS_E_COORDINATE_INVALID", "At least three complete coordinate pairs are required.")
  out
}

afs_with_seed <- function(seed, code) {
  if (is.null(seed)) return(force(code))
  if (!is.numeric(seed) || length(seed) != 1L || is.na(seed) || seed < 0 || seed != as.integer(seed)) {
    afs_abort("AFS_E_ARGUMENT", "`seed` must be NULL or a non-negative integer.")
  }
  had <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had) old <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  on.exit({
    if (had) assign(".Random.seed", old, envir = .GlobalEnv)
    else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) rm(".Random.seed", envir = .GlobalEnv)
  }, add = TRUE)
  set.seed(as.integer(seed))
  force(code)
}
