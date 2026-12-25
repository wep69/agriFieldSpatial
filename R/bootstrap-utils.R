# Internal resampling/refit utilities -----------------------------------------
#
# Fase 1 (bootstrap) semantics, declared here because every bootstrap entry
# point shares them:
# * The parametric data-generating process (DGP) is the plug-in fitted model:
#   fixed effects and covariance/variance parameters are treated as known
#   truth and latent effects (random effects / spatial field) are drawn NEW
#   (unconditional), unless a caller explicitly requests conditioning on the
#   estimated latent effects (`latent = "conditional"`, used only by the rank
#   bootstrap, whose estimand is declared there).
# * `conditional_spatial` draws the latent spatial/random field from its
#   plug-in Gaussian conditional distribution given the observed response and
#   adds fresh nugget noise. It is NOT the unconditional parametric draw.
# * Refits preserve the template model: engine, role, formula/random terms,
#   correlation structure, fixed vs estimated rho, nugget inclusion and
#   ML vs REML. A route that cannot preserve the template aborts with a
#   declared capability error instead of silently fitting another model.
# * Failed replicates stay in the attempted denominator everywhere; summaries
#   report both attempted and successful/compared denominators plus Monte
#   Carlo standard errors (MCSE).

# Minimum replicates recommended before percentile intervals / frequencies are
# read as inference rather than as a smoke test. B = 199 gives an expected
# ~5 replicates beyond each 2.5% tail and a worst-case frequency MCSE of
# sqrt(0.25/199) ~ 3.5 percentage points.
.afs_boot_min_recommended <- 199L

afs_boot_warn_small_B <- function(B, context = "bootstrap", per_dgp = FALSE) {
  B <- suppressWarnings(as.integer(B))
  if (length(B) == 1L && is.finite(B) && B < .afs_boot_min_recommended) {
    afs_warn("AFS_W_BOOTSTRAP_SMALL_B", paste0(
      "`", context, "` was run with B = ", B, if (per_dgp) " replicates per DGP" else " replicates",
      ", below the recommended minimum of ", .afs_boot_min_recommended,
      " for percentile intervals and selection/top-k frequencies. ",
      "Worst-case Monte Carlo SE of a frequency at this B is about ",
      sprintf("%.1f", 100 * sqrt(0.25 / max(B, 1L))),
      " percentage points; treat the output as a smoke test, not inference, ",
      "and increase B (999 or more for 95% percentile intervals)."))
  }
  invisible(B)
}

# Plug-in MCSE of a proportion, same convention as afs_power().
afs_boot_mcse_prop <- function(p, n) {
  if (!length(p) || !length(n) || is.na(p) || is.na(n) || n <= 0) return(NA_real_)
  sqrt(max(p, 0) * max(1 - p, 0) / n)
}

# Approximate MCSE of a sample quantile via a spacing estimate of the density
# at the quantile: se(q_p) ~ sqrt(p(1-p)/n) / f(q_p). Declared approximate;
# returns NA when the spacing is degenerate (ties / too few draws).
afs_boot_quantile_mcse <- function(x, p) {
  x <- sort(as.numeric(x[is.finite(x)]))
  n <- length(x)
  if (n < 10L || !is.finite(p) || p <= 0 || p >= 1) return(NA_real_)
  # A point mass at the quantile (e.g. many refits on a parameter boundary
  # giving the identical gain) makes the spacing density estimate collapse
  # to a spuriously tiny MCSE.  Declare it unavailable instead.
  q <- unname(stats::quantile(x, p, names = FALSE))
  tol <- 1e-10 * max(1, abs(q))
  if (mean(abs(x - q) <= tol) > 0.05) return(NA_real_)
  m <- max(2L, as.integer(floor(sqrt(n))))
  k <- as.integer(round(p * (n - 1))) + 1L
  lo <- max(1L, k - m); hi <- min(n, k + m)
  spacing <- x[hi] - x[lo]
  if (!is.finite(spacing) || spacing <= 0 || hi <= lo) return(NA_real_)
  dens <- ((hi - lo) / n) / spacing
  if (!is.finite(dens) || dens <= 0) return(NA_real_)
  sqrt(p * (1 - p) / n) / dens
}

afs_boot_mean_mcse <- function(x) {
  x <- as.numeric(x[is.finite(x)])
  if (length(x) < 2L) return(NA_real_)
  stats::sd(x) / sqrt(length(x))
}

# Run one replicate capturing warnings (boundary/singular/equivalence notices
# would otherwise flood once per replicate) and errors, so callers can retain
# them in the replicate record and summarise once.
afs_boot_try <- function(expr) {
  warns <- character()
  value <- tryCatch(
    withCallingHandlers(expr, warning = function(w) {
      warns <<- c(warns, conditionMessage(w))
      invokeRestart("muffleWarning")
    }),
    error = function(e) e
  )
  ok <- !inherits(value, "error")
  list(ok = ok,
       value = if (ok) value else NULL,
       error = if (ok) NA_character_ else conditionMessage(value),
       warnings = unique(warns))
}

afs_boot_validate_weights <- function(weights, labels, arg = "dgp_weights") {
  labels <- as.character(labels)
  if (is.null(weights)) {
    w <- rep(1 / length(labels), length(labels)); names(w) <- labels; return(w)
  }
  if (!is.numeric(weights) || !length(weights) || any(!is.finite(weights)) || any(weights < 0)) {
    afs_abort("AFS_E_ARGUMENT", paste0("`", arg, "` must be finite, non-negative numeric weights."))
  }
  if (!is.null(names(weights)) && any(nzchar(names(weights)))) {
    if (!setequal(names(weights), labels) || anyDuplicated(names(weights))) {
      afs_abort("AFS_E_ARGUMENT", paste0("Named `", arg, "` must name exactly: ", paste(labels, collapse = ", "), "."))
    }
    weights <- weights[labels]
  } else if (length(weights) != length(labels)) {
    afs_abort("AFS_E_ARGUMENT", paste0("`", arg, "` must have one weight per DGP candidate (", length(labels), ")."))
  }
  if (sum(weights) <= 0) afs_abort("AFS_E_ARGUMENT", paste0("`", arg, "` must have a positive sum."))
  w <- as.numeric(weights) / sum(weights); names(w) <- labels; w
}

# Seed stream attached to a DGP identity (not to its position in a list), so
# permuting the candidate list with the same seed reproduces the same
# per-DGP replicates exactly: list order can never act as a silent DGP.
afs_boot_stream_seeds <- function(B, seed, key) {
  if (is.null(seed)) return(afs_seed_stream(B, NULL))
  h <- digest::digest(list(seed = seed, key = key), algo = "sha256", serialize = TRUE)
  offset <- strtoi(substr(h, 1L, 7L), base = 16L)
  afs_seed_stream(B, offset)
}

afs_boot_model_key <- function(model) {
  paste(model$model_hash %||% "", model$engine %||% "", model$role %||% "",
        paste(deparse(model$formula), collapse = ""),
        if (is.null(model$random)) "" else paste(deparse(model$random), collapse = ""),
        sep = "|")
}

# Mixture DGP assignment: labels are sorted before applying the cumulative
# weights, so the realised DGP sequence depends on the declared weights and
# seed only, never on the order candidates were listed in.
afs_boot_mixture_tasks <- function(B, seed, labels, weights) {
  seeds <- afs_seed_stream(B, seed)
  ord <- order(labels)
  lab_sorted <- labels[ord]
  cumw <- cumsum(weights[lab_sorted])
  u <- afs_with_seed(
    if (is.null(seed)) NULL else strtoi(substr(digest::digest(list(seed = seed, key = "mixture-dgp"), algo = "sha256"), 1L, 7L), base = 16L),
    stats::runif(B)
  )
  idx <- findInterval(u, cumw[-length(cumw)]) + 1L
  list(dgp = lab_sorted[idx], seeds = seeds)
}

afs_boot_likelihood_label <- function(model) {
  if (isTRUE(model$REML)) "REML"
  else if (identical(model$REML, FALSE)) "ML"
  else if (identical(model$engine, "classical")) "ML"
  else "unknown"
}

afs_boot_dgp_declaration <- function(models, labels, weights = NULL) {
  tibble::tibble(
    candidate = labels,
    engine = vapply(models, function(z) z$engine %||% NA_character_, character(1)),
    role = vapply(models, function(z) z$role %||% NA_character_, character(1)),
    spatial_structure = vapply(models, function(z) z$spatial_structure %||% NA_character_, character(1)),
    formula = vapply(models, function(z) paste(deparse(z$formula), collapse = ""), character(1)),
    random = vapply(models, function(z) if (is.null(z$random)) NA_character_ else paste(deparse(z$random), collapse = ""), character(1)),
    likelihood = vapply(models, afs_boot_likelihood_label, character(1)),
    weight = if (is.null(weights)) NA_real_ else as.numeric(weights[labels]),
    model_hash = vapply(models, function(z) z$model_hash %||% NA_character_, character(1))
  )
}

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
  stats::setNames(as.numeric(out), names(out))
}

afs_model_fit_scalar <- function(model) {
  aic <- tryCatch(stats::AIC(model$fit), error = function(e) model$aic %||% NA_real_)
  if (!is.finite(aic)) aic <- tryCatch(as.numeric(afs_fit_field(model$fit, "aic")), error = function(e) NA_real_)
  rv <- tryCatch(stats::var(afs_model_residuals(model, "conditional"), na.rm = TRUE), error = function(e) NA_real_)
  c(aic = as.numeric(aic)[1L], residual_variance = rv)
}


# Fixed vs random role of a genotype/treatment term. The design policy is
# authoritative when present; without a design (role "unknown") the fitted
# structure decides: a random grouping factor in the fit/formula is random,
# a term in the fixed formula is fixed. Guessing BLUP for "unknown" made
# every classical rank replicate fail silently into the failure table.
afs_boot_term_role <- function(model, term) {
  role <- tryCatch(afs_genetic_term_role(model, term), error = function(e) "unknown")
  if (role %in% c("fixed", "random")) return(role)
  roles <- attr(model$data, "afs_roles", exact = TRUE) %||% list()
  col <- if (term %in% names(roles) && !is.null(roles[[term]])) roles[[term]] else term
  if (identical(model$engine, "SpATS") && identical(col, model$genotype %||% "")) {
    return(if (identical(model$genotype_as, "random")) "random" else "fixed")
  }
  if (identical(model$engine, "lme4") && requireNamespace("lme4", quietly = TRUE)) {
    groups <- tryCatch(names(lme4::ranef(model$fit)), error = function(e) character())
    if (col %in% groups) return("random")
  }
  f_txt <- paste(deparse(model$formula), collapse = "")
  r_txt <- if (is.null(model$random)) "" else paste(deparse(model$random), collapse = "")
  bar_pattern <- paste0("\\|\\s*`?", col, "`?\\s*\\)")
  if (grepl(bar_pattern, f_txt) || grepl(paste0("\\|\\s*`?", col, "`?(\\s|\\+|$)"), r_txt)) {
    return("random")
  }
  if (col %in% all.vars(model$formula)) return("fixed")
  "unknown"
}

afs_model_rank_vector <- function(model, term = "genotype") {
  g <- tryCatch({
    role <- afs_boot_term_role(model, term)
    if (identical(role, "random")) afs_blup(model, term, interval = FALSE, reliability = FALSE)
    else afs_blue(model, term, vcov = FALSE, interval = FALSE)
  }, error = function(e) NULL)
  if (is.null(g) || is.null(g$estimates) || !all(c("level", "estimate") %in% names(g$estimates))) return(NULL)
  v <- as.numeric(g$estimates$estimate); names(v) <- as.character(g$estimates$level); v
}

# --- Faithful refitting -------------------------------------------------------

afs_boot_reml_flag <- function(model, default = TRUE) {
  if (isTRUE(model$REML)) return(TRUE)
  if (identical(model$REML, FALSE)) return(FALSE)
  m <- afs_fit_field(model$fit, "method") %||% NULL
  if (is.character(m) && length(m) == 1L && toupper(m) %in% c("ML", "REML")) return(toupper(m) == "REML")
  default
}

# Copy template identity fields that a generic bundle does not carry, without
# copying stale estimates (parameters/logLik/rho are updated by each route).
afs_boot_finish_refit <- function(template, out, route, updates = list()) {
  volatile <- c("analysis_rows", "spatial_parameters", "logLik", "aic", "bic",
                "rho", "rho_row", "rho_col", "spatial_variance", "nugget",
                "backend_diagnostics", "routing_log", "fit", "data", "design",
                "formula", "random", "engine", "role", "REML", "plot_id",
                "response", "data_hash", "model_hash", "bootstrap_refit")
  for (nm in setdiff(names(template), c(names(out), volatile))) out[[nm]] <- template[[nm]]
  for (nm in names(updates)) out[[nm]] <- updates[[nm]]
  out$bootstrap_refit <- list(template_engine = template$engine, template_role = template$role,
                              route = route, likelihood = afs_boot_likelihood_label(out))
  out
}

afs_boot_lme4_random_text <- function(random) {
  txt <- paste(deparse(random[[2L]]), collapse = "")
  if (grepl("^\\(.*\\)(\\s*\\+\\s*\\(.*\\))*$", txt)) return(txt)
  parts <- trimws(strsplit(txt, "+", fixed = TRUE)[[1L]])
  paste(vapply(parts, function(z) if (startsWith(z, "(")) z else paste0("(", z, ")"), character(1)),
        collapse = " + ")
}

afs_refit_model_template <- function(model, data) {
  if (!afs_is_model(model)) afs_abort("AFS_E_BACKEND_CAPABILITY", "Refitting requires an `afs_model` template.")
  dat <- afs_get_data(data)
  des <- afs_rebuild_design(dat, model$design)
  dd <- as.data.frame(dat)
  reml <- afs_boot_reml_flag(model)
  bd <- model$backend_diagnostics %||% list()
  routing <- function(route) tibble::tibble(step = "bootstrap_refit", route = route,
                                            template_engine = model$engine,
                                            likelihood = if (reml) "REML" else "ML")

  if (model$engine == "classical") {
    if (inherits(model$fit, "aov")) {
      txt <- paste(deparse(stats::formula(model$fit)), collapse = "")
      m <- regmatches(txt, regexec("Error\\(([^)]*)\\)", txt))[[1L]]
      if (length(m) != 2L) afs_abort("AFS_E_BACKEND_CAPABILITY", "The stratified `aov` error stratum cannot be recovered from the template fit; refitting it faithfully is not validated.")
      out <- afs_fit_classical(model$formula, dat, des, error = trimws(m[[2L]]))
      return(afs_boot_finish_refit(model, out, "classical_aov_error_stratum"))
    }
    if (!inherits(model$fit, "lm")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Classical refitting requires an `lm`/`aov` template fit.")
    out <- afs_fit_classical(model$formula, dat, des)
    return(afs_boot_finish_refit(model, out, "classical_lm"))
  }

  if (model$engine == "lme4") {
    # Row-column templates store the FULL lmer formula (fixed + (1|block) +
    # (1|row) + (1|col)) with random = NULL; mixed baselines store fixed and
    # random separately. Refit exactly that structure with lmer directly:
    # routing either through afs_fit_mixed() would drop or duplicate terms.
    if (!requireNamespace("lme4", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `lme4` is not installed.")
    f_txt <- paste(deparse(model$formula), collapse = "")
    ff <- if (grepl("|", f_txt, fixed = TRUE)) {
      model$formula
    } else if (!is.null(model$random)) {
      stats::as.formula(paste0(f_txt, " + ", afs_boot_lme4_random_text(model$random)),
                        env = environment(model$formula))
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "The lme4 template declares no random-effects terms; refitting it as a mixed model is not faithful.")
    }
    fit <- tryCatch(lme4::lmer(ff, data = dd, REML = reml),
                    error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("lme4 bootstrap refit failed: ", conditionMessage(e))))
    out <- afs_model_bundle(fit, dat, des, ff, engine = "lme4", role = model$role %||% "baseline",
                            random = model$random, REML = reml,
                            routing_log = routing("lme4_lmer_template_formula"),
                            backend_diagnostics = bd)
    return(afs_boot_finish_refit(model, out, "lme4_lmer_template_formula"))
  }

  if (model$engine == "nlme") {
    if (!requireNamespace("nlme", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `nlme` is not installed.")
    method <- if (reml) "REML" else "ML"
    if (inherits(model$fit, "lme")) {
      if (is.null(model$random)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme `lme` template does not retain its random-effects formula; faithful refitting is not possible.")
      args <- list(fixed = model$formula, random = model$random, data = dd,
                   method = method, na.action = stats::na.exclude)
      cs <- model$fit$modelStruct$corStruct
      if (!is.null(cs)) args$correlation <- cs
      vs <- model$fit$modelStruct$varStruct
      if (!is.null(vs)) args$weights <- vs
      fit <- tryCatch(do.call(nlme::lme, args),
                      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme `lme` bootstrap refit failed: ", conditionMessage(e))))
      out <- afs_model_bundle(fit, dat, des, model$formula, engine = "nlme",
                              role = model$role %||% "baseline", random = model$random,
                              REML = reml, routing_log = routing("nlme_lme_template"),
                              backend_diagnostics = bd)
      return(afs_boot_finish_refit(model, out, "nlme_lme_template"))
    }
    if (!inherits(model$fit, "gls")) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme refitting is validated for `gls`/`lme` templates, not `", paste(class(model$fit), collapse = "/"), "`."))
    }
    # GLS templates are either geostatistical (corExp/corGaus/corSpher) or
    # one-dimensional AR1 (corAR1). Rebuild the SAME correlation structure;
    # never drop it into an uncorrelated mixed model.
    cs <- model$fit$modelStruct$corStruct
    if (is.null(cs)) {
      fit <- tryCatch(nlme::gls(model$formula, data = dd, method = method, na.action = stats::na.exclude),
                      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme `gls` bootstrap refit failed: ", conditionMessage(e))))
      out <- afs_model_bundle(fit, dat, des, model$formula, engine = "nlme",
                              role = model$role %||% "baseline", REML = reml,
                              routing_log = routing("nlme_gls_uncorrelated"),
                              backend_diagnostics = bd)
      return(afs_boot_finish_refit(model, out, "nlme_gls_uncorrelated"))
    }
    if (inherits(cs, "corAR1")) {
      axis <- bd$axis %||% model$axis %||% "col"
      coordinate <- bd$coordinate %||% axis
      group <- bd$group %||% NULL
      if (is.null(bd$coordinate)) {
        # Recover ~coord|group from the stored corStruct formula.
        fml <- attr(cs, "formula")
        vars <- all.vars(fml)
        if (length(vars) >= 1L) coordinate <- vars[[1L]]
        if (length(vars) >= 2L) group <- vars[[2L]]
      }
      rho_hat <- tryCatch(as.numeric(stats::coef(cs, unconstrained = FALSE))[1L], error = function(e) NA_real_)
      if (!is.finite(rho_hat) || abs(rho_hat) >= 1) rho_hat <- model$rho %||% 0.2
      fixed_rho <- isTRUE(attr(cs, "fixed"))
      form_txt <- if (is.null(group)) paste0("~", coordinate) else paste0("~", coordinate, "|", group)
      cor <- nlme::corAR1(value = rho_hat, form = stats::as.formula(form_txt), fixed = fixed_rho)
      fit <- tryCatch(nlme::gls(model$formula, data = dd, correlation = cor, method = method,
                                na.action = stats::na.exclude),
                      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme AR1 bootstrap refit failed: ", conditionMessage(e))))
      rho_new <- tryCatch(as.numeric(stats::coef(fit$modelStruct$corStruct, unconstrained = FALSE))[1L],
                          error = function(e) NA_real_)
      diag_new <- bd; diag_new$axis <- axis; diag_new$coordinate <- coordinate; diag_new$group <- group
      diag_new$rho_fixed <- fixed_rho
      out <- afs_model_bundle(fit, dat, des, model$formula, engine = "nlme",
                              role = model$role %||% "ar1", REML = reml,
                              routing_log = routing(if (fixed_rho) "nlme_gls_corAR1_fixed_rho" else "nlme_gls_corAR1_estimated_rho"),
                              backend_diagnostics = diag_new)
      return(afs_boot_finish_refit(model, out,
                                   if (fixed_rho) "nlme_gls_corAR1_fixed_rho" else "nlme_gls_corAR1_estimated_rho",
                                   updates = list(rho = rho_new, axis = axis,
                                                  spatial_structure = model$spatial_structure %||% "ar1")))
    }
    if (inherits(cs, "corSpatial")) {
      covariance <- model$covariance_family %||% bd$covariance %||%
        switch(class(cs)[1L], corExp = "exponential", corGaus = "gaussian",
               corSpher = "spherical", NA_character_)
      corfun <- switch(covariance, exponential = nlme::corExp, gaussian = nlme::corGaus,
                       spherical = nlme::corSpher, NULL)
      if (is.null(corfun)) {
        afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme spatial correlation `", class(cs)[1L], "` cannot be rebuilt faithfully for bootstrap refitting."))
      }
      nugget <- isTRUE(attr(cs, "nugget"))
      roles <- attr(dat, "afs_roles", exact = TRUE)
      if (!is.null(roles$x) && !is.null(roles$y)) {
        dd$.afs_x <- as.numeric(dat[[roles$x]]); dd$.afs_y <- as.numeric(dat[[roles$y]])
      } else if (!is.null(roles$row) && !is.null(roles$col)) {
        dd$.afs_x <- as.numeric(dat[[roles$col]]); dd$.afs_y <- as.numeric(dat[[roles$row]])
      } else {
        afs_abort("AFS_E_COORDINATE_INVALID", "nlme geostatistical refitting requires x/y or row/column coordinates.")
      }
      cor <- corfun(form = ~.afs_x + .afs_y, nugget = nugget)
      fit <- tryCatch(nlme::gls(model$formula, data = dd, correlation = cor, method = method,
                                na.action = stats::na.exclude),
                      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("nlme geostatistical bootstrap refit failed: ", conditionMessage(e))))
      diag_new <- bd; diag_new$covariance <- covariance; diag_new$nugget <- nugget
      diag_new$correlation <- tryCatch(stats::coef(fit$modelStruct$corStruct, unconstrained = FALSE),
                                       error = function(e) NULL)
      out <- afs_model_bundle(fit, dat, des, model$formula, engine = "nlme",
                              role = model$role %||% "geostatistical_likelihood", REML = reml,
                              routing_log = routing("nlme_gls_spatial_correlation"),
                              backend_diagnostics = diag_new)
      return(afs_boot_finish_refit(model, out, "nlme_gls_spatial_correlation",
                                   updates = list(covariance_family = covariance)))
    }
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
      "nlme correlation structure `", paste(class(cs), collapse = "/"),
      "` is not rebuilt by the bootstrap refitter; dropping it would fit a different model."))
  }

  if (model$engine %in% c("native_geostat", "geoR", "georob")) {
    eng <- switch(model$engine, native_geostat = "native", geoR = "geoR", georob = "georob")
    params <- model$spatial_parameters %||% bd$parameters %||% list()
    # A fitted nugget of exactly 0 means nugget = FALSE was declared (the
    # log-parameterised estimate is strictly positive when estimated).
    nugget <- isTRUE(is.finite(params$nugget %||% NA_real_) && params$nugget > 0)
    out <- afs_fit_geostat(model$formula, dat, des,
                           covariance = model$covariance_family %||% bd$covariance %||% "exponential",
                           nugget = nugget,
                           anisotropy = model$anisotropy %||% NULL,
                           method = if (reml) "reml" else "ml", engine = eng)
    return(afs_boot_finish_refit(model, out, paste0("geostat_", eng, "_", if (reml) "reml" else "ml")))
  }

  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
    spec <- model$spec %||% NULL
    if (is.null(spec)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY",
                "The AR1xAR1 template does not retain its specification, so fixed vs estimated rho cannot be recovered; refitting would have to guess the model.")
    }
    rs <- afs_prop(spec, "residual_structure")
    random_groups <- afs_random_terms_from_design(des)
    if (!length(random_groups) && length(model$fit$random_groups %||% character())) {
      random_groups <- model$fit$random_groups
    }
    # Direct native profile fit: preserves estimate = both/row/col/none
    # (fixed rho stays fixed), nugget inclusion and ML vs REML exactly.
    # afs_fit_ar1xar1() itself only exposes REML, so routing an ML template
    # through it would silently change the likelihood.
    fit <- afs_ar1xar1_native_fit(model$formula, dat,
                                  rho_row = rs$rho_row, rho_col = rs$rho_col,
                                  estimate = rs$estimate %||% "both",
                                  nugget = isTRUE(rs$nugget), REML = reml,
                                  random_groups = random_groups)
    diag_new <- list(rho_row = fit$rho_row, rho_col = fit$rho_col, sigma2 = fit$sigma2,
                     nugget = fit$nugget, random_variances = fit$random_variances,
                     objective = fit$objective, convergence = fit$convergence,
                     boundary = fit$boundary,
                     missing_cells = bd$missing_cells %||% NA_integer_)
    if (!is.null(fit$boundary_detail)) diag_new$boundary_detail <- fit$boundary_detail
    if (!is.null(fit$parameter_se)) diag_new$parameter_se <- fit$parameter_se
    if (!is.null(fit$optimizer)) diag_new$optimizer <- fit$optimizer
    out <- afs_model_bundle(fit, dat, des, model$formula, engine = model$engine,
                            role = "ar1xar1", REML = reml,
                            routing_log = routing("ar1xar1_native_profile_template_spec"),
                            backend_diagnostics = diag_new)
    out$analysis_rows <- fit$analysis_rows
    return(afs_boot_finish_refit(model, out, "ar1xar1_native_profile_template_spec",
                                 updates = list(rho_row = fit$rho_row, rho_col = fit$rho_col,
                                                spatial_variance = fit$sigma2, nugget = fit$nugget,
                                                spec = spec, spatial_structure = "ar1xar1")))
  }

  if (model$engine == "sommer") {
    if (!reml) afs_abort("AFS_E_BACKEND_CAPABILITY", "The sommer route is REML-only; an ML sommer template cannot be refitted faithfully.")
    if (!requireNamespace("sommer", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `sommer` is not installed.")
    if (identical(model$role, "row_column")) {
      random_terms <- bd$random_terms %||% character()
      if (!length(random_terms)) {
        afs_abort("AFS_E_BACKEND_CAPABILITY", "The sommer row-column template does not retain its random terms; faithful refitting is not possible.")
      }
      rand <- stats::as.formula(paste("~", paste(random_terms, collapse = " + ")))
      fit <- tryCatch(sommer::mmer(fixed = model$formula, random = rand, rcov = ~units,
                                   data = dd, verbose = FALSE),
                      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("sommer row-column bootstrap refit failed: ", conditionMessage(e))))
      out <- afs_model_bundle(fit, dat, des, model$formula, engine = "sommer",
                              role = "row_column", REML = TRUE,
                              routing_log = routing("sommer_rowcol_template"),
                              backend_diagnostics = bd)
      return(afs_boot_finish_refit(model, out, "sommer_rowcol_template"))
    }
    out <- afs_fit_mixed(model$formula, random = model$random, data = dat, design = des,
                         engine = "sommer", REML = TRUE)
    return(afs_boot_finish_refit(model, out, "sommer_mixed_template"))
  }

  if (model$engine == "SpATS") {
    roles <- attr(dat, "afs_roles", exact = TRUE)
    fixed <- NULL
    rhs <- paste(deparse(model$formula[[3L]]), collapse = "")
    if (!identical(trimws(rhs), "1")) fixed <- stats::as.formula(paste0("~", rhs))
    out <- afs_fit_spats(model$response, model$genotype, dat, des,
                         genotype_as = model$genotype_as %||% "fixed",
                         row = roles$row, col = roles$col,
                         spatial = toupper(sub("^spats_", "", model$spatial_structure %||% "spats_sap")),
                         fixed = fixed,
                         nseg = bd$nseg %||% NULL, degree = bd$degree %||% 3,
                         nest.div = bd$nest.div %||% 2)
    return(afs_boot_finish_refit(model, out, "spats_template"))
  }

  if (model$engine == "glmmTMB") {
    # Stored formula contains backend spatial/random terms over generated
    # columns; strip them and rebuild through the public fitters, which
    # regenerate those columns and re-add declared design random terms.
    terms_lab <- attr(stats::terms(model$formula), "term.labels")
    keep <- !grepl("^(ar1|exp|gau|mat|ou)\\(", terms_lab) & !grepl("^\\(1\\s*\\|", terms_lab)
    fixed_terms <- terms_lab[keep]
    lhs <- paste(deparse(model$formula[[2L]]), collapse = "")
    fixed_f <- stats::as.formula(paste(lhs, "~", if (length(fixed_terms)) paste(fixed_terms, collapse = " + ") else "1"))
    if (identical(model$role, "ar1") || identical(model$spatial_structure, "ar1") && identical(model$role, "ar1")) {
      out <- afs_fit_ar1(fixed_f, dat, axis = bd$axis %||% model$axis %||% "col",
                         group = bd$group %||% NULL, rho = NULL, estimate_rho = TRUE,
                         engine = "glmmTMB")
      return(afs_boot_finish_refit(model, out, "glmmTMB_ar1_template"))
    }
    if (identical(model$role, "spatial_glmm")) {
      out <- afs_fit_spatial_glmm(fixed_f, dat, des, family = model$family,
                                  spatial = bd$spatial %||% model$spatial_structure,
                                  engine = "glmmTMB")
      return(afs_boot_finish_refit(model, out, "glmmTMB_spatial_glmm_template"))
    }
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("glmmTMB refitting is validated for AR1/spatial-GLMM templates, not role `", model$role %||% "unknown", "`."))
  }

  afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
    "Bootstrap refitting is not validated for backend `", model$engine,
    "` (role `", model$role %||% "unknown",
    "`); the replicate is recorded as failed rather than refitted as a different model."))
}

# Gaussian draw with a possibly singular covariance (conditional covariances
# are singular when the nugget is zero).  The Cholesky factor is used when V
# is positive definite: it is unique (positive diagonal) and stable, whereas
# an eigenbasis rotates arbitrarily within near-degenerate eigenspaces, so
# tiny fit differences under row permutation produced completely different
# realisations from the same seed (B7).  Eigen-decomposition with clipping
# of numerically-zero eigenvalues is the singular fallback; a materially
# negative eigenvalue is an error.
afs_chol_sim <- function(mu, V) {
  if (!is.matrix(V) || nrow(V) != length(mu) || ncol(V) != length(mu)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained covariance matrix is not aligned to the model response.")
  }
  V <- (V + t(V)) / 2
  ch <- tryCatch(chol(V), error = function(e) NULL)
  if (!is.null(ch)) {
    return(as.numeric(mu + crossprod(ch, stats::rnorm(length(mu)))))
  }
  ee <- eigen(V, symmetric = TRUE)
  scale <- max(1, max(ee$values))
  if (min(ee$values) < -1e-8 * scale) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained covariance matrix is not positive semi-definite enough for parametric simulation.")
  }
  vals <- pmax(ee$values, 0)
  as.numeric(mu + ee$vectors %*% (sqrt(vals) * stats::rnorm(length(mu))))
}

# Gaussian draw generated in canonical plot_id order and mapped back, so the
# same seed gives the same per-plot realisation whatever order the input
# rows were supplied in (B7).
afs_chol_sim_canonical <- function(mu, V, ids) {
  ord <- afs_canonical_order(ids)
  draw <- afs_chol_sim(mu[ord], V[ord, ord, drop = FALSE])
  out <- numeric(length(mu)); out[ord] <- draw; out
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
        rr <- match(dat[[roles$row]], sort(unique(dat[[roles$row]])))
        cc <- match(dat[[roles$col]], sort(unique(dat[[roles$col]])))
        return(paste((rr - 1L) %/% br, (cc - 1L) %/% bc, sep = ":"))
      }
    }
  }
  if (is.character(group) && length(group) == 1L && group %in% names(dat)) return(as.character(dat[[group]]))
  if (length(group) == nrow(dat)) return(as.character(group))
  afs_abort("AFS_E_REPLICATION", paste0("A valid ", kind, " definition aligned to all plots is required for this resampling method."))
}

# Residuals for transplant/block resampling. Classical residuals are
# leverage-scaled (r / sqrt(1 - h), capped) because raw residuals are shrunk
# by (I - H); other engines expose no validated leverage, so their
# conditional residuals are used unscaled and that limitation is declared by
# callers in the routing log.
afs_boot_scaled_residuals <- function(model) {
  r <- afs_model_residuals(model, "conditional")
  if (identical(model$engine, "classical") && inherits(model$fit, "lm")) {
    h <- tryCatch(stats::hatvalues(model$fit), error = function(e) NULL)
    rows <- model$analysis_rows
    if (!is.null(h) && length(h) == length(rows) && all(is.finite(h))) {
      r[rows] <- r[rows] / sqrt(pmax(1 - as.numeric(h), 0.01))
    }
  }
  r
}

afs_cluster_degeneracy <- function(labels) {
  spl <- split(seq_along(labels), labels)
  sizes <- vapply(spl, length, integer(1))
  pools <- vapply(sizes, function(s) sum(sizes == s), integer(1))
  list(n_clusters = length(spl), sizes = sizes, donor_pools = pools,
       min_pool = if (length(pools)) min(pools) else 0L,
       n_self_only = sum(pools <= 1L),
       distinct_combinations = prod(as.numeric(pools)),
       identical_probability = prod(1 / as.numeric(pools)))
}

afs_boot_warn_cluster_degeneracy <- function(labels, B, context = "design_cluster") {
  dg <- afs_cluster_degeneracy(labels)
  problems <- c(
    if (dg$n_self_only > 0L) paste0(dg$n_self_only, " of ", dg$n_clusters,
                                    " clusters have no same-size donor other than themselves"),
    if (is.finite(dg$distinct_combinations) && dg$distinct_combinations < B)
      paste0("only ", format(dg$distinct_combinations, scientific = FALSE),
             " distinct donor combinations exist for B = ", B, " replicates"),
    if (dg$n_clusters < 5L) paste0("only ", dg$n_clusters, " clusters define the resampling support")
  )
  if (length(problems)) {
    afs_warn("AFS_W_BOOTSTRAP_DEGENERATE", paste0(
      "Degenerate ", context, " bootstrap support: ", paste(problems, collapse = "; "),
      ". Replicates will repeat (identical-replicate probability ",
      sprintf("%.3g", dg$identical_probability),
      ") and bootstrap variance will be understated. Use a parametric or ",
      "spatial-block mechanism, or coarser clusters with same-size donors."))
  }
  invisible(dg)
}

afs_cluster_residual_resample <- function(model, labels) {
  r <- afs_boot_scaled_residuals(model)
  f <- afs_model_fitted_aligned(model)
  if (anyNA(labels) || length(labels) != length(r)) afs_abort("AFS_E_REPLICATION", "Resampling labels must be complete and aligned to all plots.")
  dat <- model$data
  roles <- attr(dat, "afs_roles", exact = TRUE)
  geno_col <- roles$genotype %||% roles$treatment
  # Alignment key inside a cluster: genotype/treatment and relative position,
  # so a donor residual lands on the same design position when the donor and
  # target clusters share that structure (e.g. RCBD blocks).
  cluster_key <- function(idx) {
    parts <- list()
    if (!is.null(geno_col) && geno_col %in% names(dat)) parts$geno <- as.character(dat[[geno_col]][idx])
    if (!is.null(roles$row) && roles$row %in% names(dat)) parts$row <- match(dat[[roles$row]][idx], sort(unique(dat[[roles$row]])))
    if (!is.null(roles$col) && roles$col %in% names(dat)) parts$col <- match(dat[[roles$col]][idx], sort(unique(dat[[roles$col]])))
    if (!length(parts)) return(NULL)
    do.call(paste, c(parts, sep = "::"))
  }
  spl <- split(seq_along(labels), labels)
  # Canonical within-cluster order by plot identity: donor/target alignment
  # must not depend on supplied row order.
  pid <- model$plot_id %||% as.character(seq_along(labels))
  spl <- lapply(spl, function(idx) idx[afs_canonical_order(pid[idx])])
  sizes <- vapply(spl, length, integer(1))
  out <- rep(NA_real_, length(r))
  for (nm in sort(names(spl))) {
    target <- spl[[nm]]; donors <- sort(names(spl)[sizes == length(target)])
    if (!length(donors)) afs_abort("AFS_E_REPLICATION", "No donor cluster with matching size is available for residual-pattern resampling.")
    donor <- spl[[sample(donors, 1L)]]
    tk <- cluster_key(target); dk <- cluster_key(donor)
    if (!is.null(tk) && !is.null(dk) && !anyDuplicated(tk) && !anyDuplicated(dk) && setequal(tk, dk)) {
      donor <- donor[match(tk, dk)]
    }
    out[target] <- r[donor]
  }
  if (any(!is.finite(out))) afs_abort("AFS_E_REPLICATION", "Cluster residual resampling produced non-finite values.")
  f + out
}

# Moving-block resampling of a complete rectangular grid: partition into
# contiguous blocks (about sqrt(n) per side) and resample whole blocks with
# replacement, matching block shapes at the edges. This replaces the former
# single toroidal shift, whose replicates were rotations of one field with
# near-identical variograms (degenerate uncertainty).
afs_boot_block_resample_matrix <- function(M) {
  nr <- nrow(M); nc <- ncol(M)
  br <- if (nr >= 4L) max(2L, as.integer(round(sqrt(nr)))) else max(1L, nr)
  bc <- if (nc >= 4L) max(2L, as.integer(round(sqrt(nc)))) else max(1L, nc)
  r_starts <- seq(1L, nr, by = br); c_starts <- seq(1L, nc, by = bc)
  blocks <- list()
  for (rs in r_starts) for (cs in c_starts) {
    rr <- rs:min(nr, rs + br - 1L); cc <- cs:min(nc, cs + bc - 1L)
    blocks[[length(blocks) + 1L]] <- list(rows = rr, cols = cc,
                                          shape = paste(length(rr), length(cc), sep = "x"))
  }
  shapes <- vapply(blocks, `[[`, character(1), "shape")
  out <- matrix(NA_real_, nr, nc)
  for (b in blocks) {
    donors <- which(shapes == b$shape)
    donor <- blocks[[donors[sample.int(length(donors), 1L)]]]
    out[b$rows, b$cols] <- M[donor$rows, donor$cols, drop = FALSE]
  }
  out
}

afs_boot_grid_matrix <- function(model, values) {
  dat <- model$data; roles <- attr(dat, "afs_roles", exact = TRUE)
  if (is.null(roles$row) || is.null(roles$col)) {
    afs_abort("AFS_E_REPLICATION", "Spatial-block resampling requires row/column geometry; supply explicit `block` labels otherwise.")
  }
  rr <- sort(unique(dat[[roles$row]])); cc <- sort(unique(dat[[roles$col]]))
  if (length(rr) * length(cc) != nrow(dat)) {
    afs_abort("AFS_E_REPLICATION", "Automatic spatial-block resampling requires a complete rectangular field grid; supply explicit `block` labels for irregular layouts.")
  }
  row_idx <- match(dat[[roles$row]], rr); col_idx <- match(dat[[roles$col]], cc)
  if (anyNA(row_idx) || anyNA(col_idx) || anyDuplicated(paste(row_idx, col_idx, sep = "::"))) {
    afs_abort("AFS_E_REPLICATION", "Automatic spatial-block resampling requires a complete rectangular field grid.")
  }
  M <- matrix(NA_real_, nrow = length(rr), ncol = length(cc))
  M[cbind(row_idx, col_idx)] <- values
  if (anyNA(M)) afs_abort("AFS_E_REPLICATION", "Automatic spatial-block resampling requires a complete rectangular field grid.")
  list(matrix = M, row_idx = row_idx, col_idx = col_idx,
       n_row = length(rr), n_col = length(cc))
}

afs_spatial_block_residual_resample <- function(model) {
  r <- afs_boot_scaled_residuals(model)
  g <- afs_boot_grid_matrix(model, r)
  M2 <- afs_boot_block_resample_matrix(g$matrix)
  shifted <- M2[cbind(g$row_idx, g$col_idx)]
  afs_model_fitted_aligned(model) + shifted
}

# Retained for internal compatibility; no longer the spatial_block mechanism
# (a toroidal rotation has only n_row * n_col distinct replicates and a
# near-degenerate variogram distribution).
afs_toroidal_residual_shift <- function(model) {
  r <- afs_boot_scaled_residuals(model)
  g <- afs_boot_grid_matrix(model, r)
  sr <- sample.int(g$n_row, 1L) - 1L; sc <- sample.int(g$n_col, 1L) - 1L
  M <- g$matrix
  M2 <- M[c(((seq_len(g$n_row) - 1L + sr) %% g$n_row) + 1L),
          c(((seq_len(g$n_col) - 1L + sc) %% g$n_col) + 1L), drop = FALSE]
  shifted <- M2[cbind(g$row_idx, g$col_idx)]
  afs_model_fitted_aligned(model) + shifted
}

# --- Parametric / conditional simulation --------------------------------------

afs_boot_assemble_group_cov <- function(vc, group_values) {
  n <- length(group_values)
  if (is.matrix(vc)) {
    if (nrow(vc) != n || ncol(vc) != n) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "The backend covariance matrix cannot be aligned to the analysis rows.")
    }
    return(vc)
  }
  if (!is.list(vc) || is.null(names(vc))) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The backend covariance structure cannot be aligned to the analysis rows.")
  }
  V <- matrix(0, n, n)
  for (nm in names(vc)) {
    idx <- which(group_values == nm)
    block <- as.matrix(vc[[nm]])
    if (length(idx) != nrow(block)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "A backend covariance block cannot be aligned to its group rows.")
    }
    V[idx, idx] <- block
  }
  V
}

# nlme has no simulate() method for gls/lme, so the plug-in Gaussian DGP is
# constructed from the fitted mean and covariance directly.
afs_boot_nlme_mu_cov <- function(model, latent) {
  fit <- model$fit
  if (inherits(fit, "lme")) {
    groups_df <- fit$groups
    if (is.null(groups_df) || !ncol(groups_df)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme `lme` fit does not expose its grouping structure for parametric simulation.")
    }
    gvals <- as.character(groups_df[[1L]])
    type <- if (identical(latent, "conditional")) "conditional" else "marginal"
    vc <- tryCatch(nlme::getVarCov(fit, individuals = unique(gvals), type = type),
                   error = function(e) NULL)
    if (is.null(vc)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme `lme` marginal/conditional covariance could not be extracted for parametric simulation.")
    V <- afs_boot_assemble_group_cov(vc, gvals)
    mu <- if (identical(latent, "conditional")) as.numeric(stats::fitted(fit))
          else as.numeric(stats::predict(fit, level = 0))
    if (length(mu) != nrow(V)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme fitted mean cannot be aligned to its covariance matrix.")
    return(list(mu = mu, V = V))
  }
  if (!inherits(fit, "gls")) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Parametric simulation is not validated for nlme class `", paste(class(fit), collapse = "/"), "`."))
  }
  if (identical(latent, "conditional")) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "Conditioning on estimated latent effects is not defined for an nlme GLS correlation model; use the unconditional parametric DGP or `conditional_spatial` on a native spatial model.")
  }
  if (!is.null(fit$modelStruct$varStruct)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme GLS template carries a variance/weights structure that the bootstrap DGP does not reproduce; simulation would use the wrong covariance.")
  }
  mu <- as.numeric(stats::fitted(fit))
  cs <- fit$modelStruct$corStruct
  sigma2 <- as.numeric(fit$sigma)^2
  if (!is.finite(sigma2) || sigma2 <= 0) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme GLS fit has no positive residual scale for parametric simulation.")
  if (is.null(cs)) return(list(mu = mu, V = sigma2 * diag(length(mu))))
  cm <- tryCatch(nlme::corMatrix(cs), error = function(e) NULL)
  if (is.null(cm)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme correlation matrix could not be extracted for parametric simulation.")
  V <- if (is.matrix(cm)) {
    sigma2 * cm
  } else {
    gvals <- tryCatch(as.character(nlme::getGroups(fit)), error = function(e) NULL)
    if (is.null(gvals) || length(gvals) != length(mu)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme grouped correlation blocks cannot be aligned to the analysis rows.")
    }
    sigma2 * afs_boot_assemble_group_cov(cm, gvals)
  }
  list(mu = mu, V = V)
}

# lme4 Gaussian plug-in DGP constructed directly from X/Z/beta/Lambda.
# stats::simulate() with re.form = NULL fails on these template fits
# (formula-environment lookup of grouping variables), which made every
# random-genotype rank-bootstrap replicate fail (B3); and its draw order
# follows input row order (B7).  Unconditional: new u ~ N(0, sigma^2
# Lambda Lambda') plus fresh residual noise.  Conditional: mu = X beta +
# Z u-hat (plug-in conditional modes) plus fresh residual noise only.
# Residual noise is drawn in canonical plot_id order.
afs_boot_simulate_lme4 <- function(model, latent, rows) {
  fit <- model$fit
  fam <- tryCatch(stats::family(fit)$family, error = function(e) NA_character_)
  if (!identical(fam, "gaussian")) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
      "Parametric bootstrap simulation for lme4 is validated for Gaussian fits, not family `",
      fam %||% "unknown", "`; replicates are recorded as failed rather than generated from a substitute model."))
  }
  X <- as.matrix(lme4::getME(fit, "X")); Z <- lme4::getME(fit, "Z")
  beta <- lme4::fixef(fit); sigma <- stats::sigma(fit)
  if (nrow(X) != length(rows) || !is.finite(sigma) || sigma <= 0) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The lme4 fitted mean/scale cannot be aligned to the analysis rows for parametric simulation.")
  }
  mu <- as.numeric(X %*% beta)
  if (identical(latent, "conditional")) {
    mu <- mu + as.numeric(Z %*% lme4::getME(fit, "b"))
  } else {
    Lambda <- lme4::getME(fit, "Lambda")
    u_new <- as.numeric(sigma * (Lambda %*% stats::rnorm(ncol(Lambda))))
    mu <- mu + as.numeric(Z %*% u_new)
  }
  ids <- model$plot_id[rows]
  ord <- afs_canonical_order(ids)
  noise <- numeric(length(rows)); noise[ord] <- stats::rnorm(length(rows), 0, sigma)
  mu + noise
}

afs_boot_native_covariance <- function(model) {
  if (identical(model$engine, "native_geostat")) {
    V <- afs_fit_field(model$fit, "covariance_matrix")
    nugget <- (model$spatial_parameters %||% afs_fit_field(model$fit, "parameters") %||% list())$nugget
  } else {
    V <- afs_fit_field(model$fit, "covariance")
    nugget <- afs_fit_field(model$fit, "nugget") %||% model$nugget
  }
  if (is.null(V) || !is.matrix(V)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The native spatial template does not retain its covariance matrix for simulation.")
  }
  list(V = V, nugget = if (is.null(nugget) || !is.finite(nugget)) 0 else as.numeric(nugget))
}

# True conditional spatial simulation: latent field (spatial + random-group
# components, covariance V - nugget I) drawn from its plug-in Gaussian
# conditional distribution given the observed response, plus fresh nugget
# noise. Mean = mu + C_lat V^-1 (y - mu);
# Cov  = C_lat - C_lat V^-1 C_lat + nugget I.
afs_boot_conditional_latent_sim <- function(model, rows) {
  cov <- afs_boot_native_covariance(model)
  V <- cov$V; nugget <- max(cov$nugget, 0)
  mu <- afs_model_fitted_aligned(model)[rows]
  y <- afs_model_observed(model)[rows]
  if (nrow(V) != length(mu)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained spatial covariance is not aligned to the analysis rows.")
  }
  C_lat <- V - nugget * diag(length(mu))
  C_lat <- (C_lat + t(C_lat)) / 2
  solve_V <- function(B) {
    jitter <- 0
    for (attempt in 1:6) {
      out <- tryCatch(solve(V + jitter * diag(length(mu)), B), error = function(e) NULL)
      if (!is.null(out)) return(out)
      jitter <- if (jitter == 0) 1e-10 * max(1, mean(diag(V))) else jitter * 100
    }
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The retained spatial covariance is too singular for conditional simulation.")
  }
  mean_cond <- as.numeric(mu + C_lat %*% solve_V(y - mu))
  cov_cond <- C_lat - C_lat %*% solve_V(C_lat) + nugget * diag(length(mu))
  afs_chol_sim_canonical(mean_cond, cov_cond, model$plot_id[rows])
}

afs_simulate_model_response <- function(model, method, block = NULL, cluster = NULL,
                                        latent = c("unconditional", "conditional")) {
  method <- afs_match(method, c("parametric", "conditional_spatial", "spatial_block", "design_cluster"), "method")
  latent <- afs_match(latent, c("unconditional", "conditional"), "latent")
  y <- afs_model_observed(model); rows <- model$analysis_rows
  out <- y
  if (method == "parametric") {
    if (model$engine == "classical") {
      ss <- tryCatch(stats::sigma(model$fit), error = function(e) NA_real_)
      if (!is.finite(ss) || ss <= 0) afs_abort("AFS_E_BACKEND_CAPABILITY", "Classical parametric bootstrap requires a positive residual standard deviation.")
      ord <- afs_canonical_order(model$plot_id[rows])
      noise <- numeric(length(rows)); noise[ord] <- stats::rnorm(length(rows), 0, ss)
      out[rows] <- afs_model_fitted_aligned(model)[rows] + noise
    } else if (model$engine == "lme4") {
      if (!requireNamespace("lme4", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `lme4` is not installed.")
      vals <- afs_boot_simulate_lme4(model, latent, rows)
      if (length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The lme4 backend could not generate an aligned parametric bootstrap response.")
      out[rows] <- as.numeric(vals)
    } else if (model$engine == "nlme") {
      mc <- afs_boot_nlme_mu_cov(model, latent)
      vals <- afs_chol_sim_canonical(mc$mu, mc$V, model$plot_id[rows])
      if (length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The nlme simulated response could not be aligned to preserved plot IDs.")
      out[rows] <- vals
    } else if (model$engine %in% c("native_geostat", "native_ar1xar1", "sommer_profile")) {
      out[rows] <- if (identical(latent, "conditional")) {
        afs_boot_conditional_latent_sim(model, rows)
      } else {
        afs_chol_sim_canonical(afs_model_fitted_aligned(model)[rows],
                               afs_boot_native_covariance(model)$V, model$plot_id[rows])
      }
    } else if (model$engine == "glmmTMB") {
      if (identical(latent, "conditional")) {
        afs_abort("AFS_E_BACKEND_CAPABILITY", "Conditioning on estimated latent effects is not validated for the glmmTMB backend; use the unconditional parametric DGP.")
      }
      sm <- tryCatch(stats::simulate(model$fit, nsim = 1L)[[1L]], error = function(e) NULL)
      vals <- suppressWarnings(as.numeric(sm))
      if (is.null(sm) || length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The glmmTMB backend could not generate an aligned parametric bootstrap response.")
      out[rows] <- vals
    } else if (model$engine == "SpATS") {
      if (identical(latent, "conditional")) {
        afs_abort("AFS_E_BACKEND_CAPABILITY", "Conditioning on estimated latent effects is not validated for the SpATS backend; use the unconditional parametric DGP or spatial-block bootstrap.")
      }
      sm <- tryCatch(stats::simulate(model$fit, nsim = 1L), error = function(e) NULL)
      vals <- suppressWarnings(as.numeric(sm))
      if (is.null(sm) || length(vals) != length(rows)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The installed SpATS backend does not expose a validated simulation route for this fit; use spatial-block bootstrap or developer-side precomputation.")
      out[rows] <- vals
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
        "Parametric simulation is not validated for backend `", model$engine,
        "`; replicates under this DGP are recorded as failed rather than generated from a substitute model."))
    }
  } else if (method == "conditional_spatial") {
    if (!model$engine %in% c("native_geostat", "native_ar1xar1", "sommer_profile")) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
        "`conditional_spatial` requires a fitted native geostatistical or AR1xAR1 covariance model ",
        "(latent field conditioned on the observed response); backend `", model$engine,
        "` has no validated conditional latent-field route. Use `parametric` for its unconditional plug-in DGP."))
    }
    out[rows] <- afs_boot_conditional_latent_sim(model, rows)
  } else if (method == "spatial_block") {
    out <- if (!is.null(block)) {
      afs_cluster_residual_resample(model, afs_group_labels(model, block, "block"))
    } else {
      afs_spatial_block_residual_resample(model)
    }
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
