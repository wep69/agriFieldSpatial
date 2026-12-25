#' Fit design-aware non-spatial baseline models
#'
#' These functions establish the design-based reference model that must precede
#' residual spatial diagnosis. They do not insert spatial correlation, splines,
#' variograms, or kriging terms.
#'
#' @param formula Fixed-effects model formula.
#' @param data Canonical `afs_data`.
#' @param design Optional or required `AfsDesign`, depending on the function.
#' @param error Optional classical error-stratum expression for `afs_fit_classical()`.
#' @param contrasts Optional contrasts passed to base R.
#' @param na.action Missing-data action, default `na.exclude`.
#' @param random Random-effects formula or grouping-column name.
#' @param engine Mixed-model engine: `"auto"`, `"lme4"`, `"nlme"`, or `"sommer"`.
#' @param REML Logical; use restricted maximum likelihood where supported.
#' @param control Backend control list.
#' @param genotype Genotype role in the canonical baseline.
#' @param ... Additional backend arguments.
#' @return An S3 `afs_model` preserving the fitted backend object, canonical data,
#'   design, plot IDs, model formula, residual adapter metadata, and routing log.
#' @examples
#' maize <- read.csv(system.file("extdata", "afs_maize_rcbd.csv", package="agriFieldSpatial"))
#' x <- afs_data(maize, "yield", "plot_id", row="row", col="col", block="block", treatment="nitrogen")
#' d <- afs_design(x, "rcbd", block="block", treatment="nitrogen", fixed="treatment")
#' m0 <- afs_fit_classical(yield ~ block + factor(nitrogen), x, d)
#' m0
#' \dontrun{afs_fit_mixed(yield ~ factor(nitrogen), ~ 1 | block, x, d, engine="lme4")}
#' afs_fit_baseline(x, d)
#' @name afs_baseline_models
NULL

#' @rdname afs_baseline_models
#' @export
afs_fit_classical <- function(formula, data, design = NULL,
                              error = NULL, contrasts = NULL,
                              na.action = stats::na.exclude, ...) {
  data <- afs_get_data(data)
  afs_assert_design_matches(data, design)
  formula <- afs_as_formula(formula)
  vars <- all.vars(formula)
  bad <- setdiff(vars, names(data))
  if (length(bad)) afs_abort("AFS_E_COLUMN", paste0("Formula variable(s) not found: ", paste(bad, collapse = ", "), "."))

  if (!is.null(design)) {
    block <- afs_prop(design, "block")
    typ <- afs_prop(design, "type")
    if (!is.null(block) && typ %in% c("rcbd", "augmented", "row_column") && !block %in% vars && is.null(error)) {
      afs_warn("AFS_W_DESIGN_BASELINE_INCOMPLETE", paste0("Declared block `", block, "` is absent from the classical baseline formula."))
    }
  }

  dat <- as.data.frame(data)
  if (is.null(error)) {
    fit <- tryCatch(stats::lm(formula, data = dat, contrasts = contrasts, na.action = na.action, ...), error = function(e) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Base-R classical baseline failed: ", conditionMessage(e)))
    })
  } else {
    er <- if (inherits(error, "formula")) paste(deparse(error[[2L]]), collapse = "") else as.character(error)[1L]
    if (!nzchar(er)) afs_abort("AFS_E_ARGUMENT", "`error` must define a valid classical error stratum.")
    ff <- stats::as.formula(paste0(paste(deparse(formula), collapse = ""), " + Error(", er, ")"), env = environment(formula))
    fit <- tryCatch(stats::aov(ff, data = dat, contrasts = contrasts, na.action = na.action, ...), error = function(e) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Base-R stratified ANOVA failed: ", conditionMessage(e)))
    })
  }

  if (inherits(fit, "lm")) {
    mm <- stats::model.matrix(fit)
    rk <- fit$rank %||% qr(mm)$rank
    if (rk < ncol(mm)) {
      afs_warn("AFS_W_RANK_DEFICIENT", "The classical baseline design matrix is rank deficient; aliased coefficients must not be interpreted as estimable effects.")
    }
  }

  routing <- data.frame(
    decision_id = "baseline-engine", question = "Which non-spatial baseline engine was used?",
    candidate_set = "stats::lm/stats::aov", excluded_candidates = NA_character_, exclusion_reason = NA_character_,
    criterion = "explicit classical design-aware baseline", criterion_value = if (is.null(error)) "lm" else "aov+Error",
    practical_tolerance = NA_character_, selected_or_equivalent_set = "classical", user_override = TRUE,
    backend = "stats", backend_version = as.character(getRversion()), warnings = NA_character_,
    timestamp = as.character(Sys.time()), stringsAsFactors = FALSE
  )
  afs_model_bundle(fit, data, design, formula, engine = "classical", role = "baseline", routing_log = routing)
}


# Wrap every random term in parentheses: `y ~ g + 1 | block` would otherwise be
# parsed by lme4 as a random slope `(g + 1 | block)`, a different model.
afs_lme4_random_text <- function(random) {
  txt <- paste(deparse(random[[2L]]), collapse = "")
  if (grepl("^\\(.*\\)(\\s*\\+\\s*\\(.*\\))*$", txt)) return(txt)
  parts <- trimws(strsplit(txt, "+", fixed = TRUE)[[1L]])
  paste(vapply(parts, function(z) if (startsWith(z, "(")) z else paste0("(", z, ")"), character(1)), collapse = " + ")
}

# sommer uses vsr() grouping, not lme4 bar syntax.
afs_sommer_random_formula <- function(random) {
  txt <- paste(deparse(random[[2L]]), collapse = "")
  parts <- trimws(strsplit(txt, "+", fixed = TRUE)[[1L]])
  groups <- character()
  for (z in parts) {
    z <- gsub("^\\(|\\)$", "", trimws(z))
    m <- regmatches(z, regexec("^1\\s*\\|\\s*(.+)$", z))[[1L]]
    if (length(m) != 2L) afs_abort("AFS_E_BACKEND_CAPABILITY", "The sommer baseline adapter is validated for random-intercept grouping terms only (`~ 1 | group`).")
    groups <- c(groups, trimws(m[[2L]]))
  }
  stats::as.formula(paste0("~ ", paste(paste0("vsr(", groups, ")"), collapse = " + ")))
}

#' @rdname afs_baseline_models
#' @export
afs_fit_mixed <- function(formula, random = NULL, data, design = NULL,
                          engine = c("auto", "lme4", "nlme", "sommer"),
                          REML = TRUE, control = list(), ...) {
  engine_user <- !missing(engine)
  data <- afs_get_data(data)
  afs_assert_design_matches(data, design)
  afs_assert_flag(REML, "REML")
  if (!is.list(control)) afs_abort("AFS_E_ARGUMENT", "`control` must be a list.")
  formula <- afs_as_formula(formula)
  if (is.null(random) && !is.null(design)) {
    cols <- intersect(unique(afs_prop(design, "fixed_random_policy")$random_columns %||% character()), names(data))
    if (length(cols) > 1L) random <- stats::as.formula(paste0("~ ", paste(paste0("(1 | ", cols, ")"), collapse = " + ")))
  }
  random <- afs_random_formula(random, data, design)
  if (is.null(random)) afs_abort("AFS_E_DESIGN_UNDEFINED", "A mixed baseline requires an explicit or design-derived random-effect specification.")
  vars <- unique(c(all.vars(formula), all.vars(random)))
  bad <- setdiff(vars, names(data))
  if (length(bad)) afs_abort("AFS_E_COLUMN", paste0("Model variable(s) not found: ", paste(bad, collapse = ", "), "."))

  engine <- afs_match(engine, c("auto", "lme4", "nlme", "sommer"), "engine")
  available <- c(
    lme4 = requireNamespace("lme4", quietly = TRUE),
    nlme = requireNamespace("nlme", quietly = TRUE),
    sommer = requireNamespace("sommer", quietly = TRUE)
  )
  if (engine == "auto") {
    hit <- names(available)[available]
    if (!length(hit)) afs_abort("AFS_E_BACKEND_MISSING", "No validated mixed-model baseline backend is installed. Install `lme4`, `nlme`, or `sommer`, or use `afs_fit_classical()` when scientifically appropriate.")
    engine <- hit[[1L]]
  } else if (!available[[engine]]) {
    afs_abort("AFS_E_BACKEND_MISSING", paste0("The explicitly selected mixed-model backend `", engine, "` is not installed."))
  }

  dat <- as.data.frame(data)
  fit <- tryCatch({
    if (engine == "lme4") {
      fixed_txt <- paste(deparse(formula), collapse = "")
      random_txt <- afs_lme4_random_text(random)
      ff <- stats::as.formula(paste0(fixed_txt, " + ", random_txt), env = environment(formula))
      ctrl <- if (length(control)) do.call(lme4::lmerControl, control) else lme4::lmerControl()
      lme4::lmer(ff, data = dat, REML = REML, control = ctrl, ...)
    } else if (engine == "nlme") {
      ctrl <- if (length(control)) do.call(nlme::lmeControl, control) else nlme::lmeControl()
      nlme::lme(fixed = formula, random = random, data = dat, method = if (REML) "REML" else "ML", na.action = stats::na.exclude, control = ctrl, ...)
    } else {
      args <- c(list(fixed = formula, random = afs_sommer_random_formula(random), data = dat, verbose = FALSE), control, list(...))
      do.call(sommer::mmer, args)
    }
  }, error = function(e) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Mixed baseline failed in `", engine, "`: ", conditionMessage(e)))
  })

  if (engine == "lme4" && isTRUE(tryCatch(lme4::isSingular(fit, tol = 1e-5), error = function(e) FALSE))) {
    afs_warn("AFS_W_BOUNDARY_ESTIMATE", "The lme4 baseline is singular or has a variance component on/near the boundary.")
  }
  if (engine == "nlme") {
    vc <- tryCatch(as.numeric(nlme::VarCorr(fit)[, "Variance"]), error = function(e) numeric())
    if (length(vc) && any(is.finite(vc) & vc < .Machine$double.eps^0.5)) {
      afs_warn("AFS_W_BOUNDARY_ESTIMATE", "The nlme baseline contains a variance component on/near the boundary.")
    }
  }

  routing <- data.frame(
    decision_id = "baseline-engine", question = "Which mixed-model baseline engine was used?",
    candidate_set = paste(names(available), collapse = ","), excluded_candidates = paste(names(available)[!available], collapse = ","),
    exclusion_reason = if (any(!available)) "backend not installed" else NA_character_, criterion = "validated lightest compatible route or explicit engine",
    criterion_value = engine, practical_tolerance = NA_character_, selected_or_equivalent_set = engine,
    user_override = engine_user, backend = engine,
    backend_version = as.character(utils::packageVersion(engine)), warnings = NA_character_,
    timestamp = as.character(Sys.time()), stringsAsFactors = FALSE
  )
  afs_model_bundle(fit, data, design, formula, engine = engine, role = "baseline", random = random, REML = REML, routing_log = routing)
}

#' @rdname afs_baseline_models
#' @export
afs_fit_baseline <- function(data, design, formula = NULL, genotype = c("auto", "fixed", "random"),
                             engine = "auto", REML = TRUE, ...) {
  data <- afs_get_data(data)
  afs_assert_design_matches(data, design)
  genotype <- afs_match(genotype, c("auto", "fixed", "random"), "genotype")
  roles <- afs_prop(design, "roles")
  policy <- afs_prop(design, "fixed_random_policy")
  response <- roles$response %||% attr(data, "afs_response", exact = TRUE)
  target <- roles$genotype %||% roles$treatment
  if (is.null(target)) afs_abort("AFS_E_DESIGN_UNDEFINED", "The design has no declared treatment/genotype target for a baseline model.")

  if (genotype == "auto") {
    if (!is.null(roles$genotype) && roles$genotype %in% (policy$random_columns %||% character())) genotype_role <- "random"
    else genotype_role <- "fixed"
  } else genotype_role <- genotype

  explicit_engine <- !identical(engine, "auto")
  engine_choice <- if (identical(engine, "auto")) {
    if (genotype_role == "random" || length(policy$random_columns %||% character())) "mixed" else "classical"
  } else if (engine %in% c("lme4", "nlme", "sommer")) "mixed" else if (engine %in% c("classical", "stats")) "classical" else {
    afs_abort("AFS_E_ARGUMENT", "`engine` must be `auto`, `classical`, `stats`, `lme4`, `nlme`, or `sommer`.")
  }

  block <- roles$block
  check <- roles$check
  if (is.null(formula)) {
    # The automatic baseline treats declared experimental factors categorically.
    # Quantitative trend interpretation belongs to an explicit user formula; this
    # saturated baseline avoids leaving nonlinear treatment-level means in the
    # residuals that will be screened for spatial structure.
    fterm <- function(z) if (is.null(z)) NULL else paste0("factor(`", z, "`)")
    fixed_terms <- character()
    if (genotype_role == "fixed") fixed_terms <- c(fixed_terms, fterm(target))
    if (!is.null(check) && !identical(check, target)) fixed_terms <- c(fixed_terms, fterm(check))
    if (engine_choice == "classical" && !is.null(block)) fixed_terms <- c(fterm(block), fixed_terms)
    if (!length(fixed_terms)) fixed_terms <- "1"
    formula <- stats::as.formula(paste0("`", response, "` ~ ", paste(unique(fixed_terms), collapse = " + ")))
  } else formula <- afs_as_formula(formula)

  if (engine_choice == "classical") {
    out <- afs_fit_classical(formula, data, design = design, ...)
  } else {
    random_cols <- unique(policy$random_columns %||% character())
    # A block declared fixed stays fixed; it is not silently promoted to a
    # random term. Only an explicitly requested mixed engine with no other
    # grouping term may use an undeclared-policy block as the grouping factor.
    if (explicit_engine && !length(random_cols) && genotype_role != "random" &&
        !is.null(block) && !block %in% (policy$fixed_columns %||% character())) random_cols <- block
    if (genotype_role == "random" && !target %in% random_cols) random_cols <- c(random_cols, target)
    random_cols <- intersect(random_cols, names(data))
    if (!length(random_cols)) {
      if (explicit_engine) afs_abort("AFS_E_DESIGN_UNDEFINED", "The requested mixed baseline has no defensible random grouping term under the declared design.")
      out <- afs_fit_classical(formula, data, design = design, ...)
      out$routing_log$criterion_value <- "classical fallback: no random grouping term declared"
    } else {
      random <- stats::as.formula(paste0("~ 1 | ", random_cols[[1L]]))
      if (length(random_cols) > 1L && (identical(engine, "auto") || identical(engine, "lme4"))) {
        random_txt <- paste(paste0("(1 | ", random_cols, ")"), collapse = " + ")
        if (requireNamespace("lme4", quietly = TRUE)) {
          out <- afs_fit_mixed(formula, random = stats::as.formula(paste0("~ ", random_txt)), data = data, design = design, engine = "lme4", REML = REML, ...)
        } else {
          afs_warn("AFS_W_BACKEND_FALLBACK", "Multiple random grouping terms were declared but lme4 is unavailable; the first defensible grouping term is used by the fallback mixed backend.")
          out <- afs_fit_mixed(formula, random = random, data = data, design = design, engine = engine, REML = REML, ...)
        }
      } else {
        if (length(random_cols) > 1L && engine %in% c("nlme")) {
          afs_abort("AFS_E_BACKEND_CAPABILITY", "Multiple random grouping terms require the lme4 route in this release; the nlme baseline adapter would silently drop grouping terms.")
        }
        if (length(random_cols) > 1L && identical(engine, "sommer")) {
          random <- stats::as.formula(paste0("~ ", paste(paste0("(1 | ", random_cols, ")"), collapse = " + ")))
        }
        out <- afs_fit_mixed(formula, random = random, data = data, design = design, engine = engine, REML = REML, ...)
      }
    }
  }
  out$role <- "baseline"
  out$genotype_role <- genotype_role
  out$automatic_formula <- is.null(match.call()$formula)
  out
}
