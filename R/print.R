#' Print methods with declared truncation
#'
#' Every table print declares how many rows are shown (`showing k of n rows`)
#' when it truncates, honours `n` (rows shown, default 12; `n = Inf` shows
#' all) and `digits` (significant digits for numeric columns) passed through
#' `...`, and headers carry the scientific essentials: interval level/type,
#' alpha, convergence, candidate/reference and failure counts where the
#' object stores them. Display renaming (variogram `bin_lower`/`bin_upper`,
#' bootstrap `frequency_*`) never alters the stored object.
#'
#' @param x A result object.
#' @param ... Optional `n` and `digits`.
#' @return `x`, invisibly.
#' @name afs_print
NULL

afs_print_opts <- function(dots) {
  n <- dots$n %||% 12L
  if (!is.numeric(n) || length(n) != 1L || is.na(n) || n < 0)
    afs_abort("AFS_E_ARGUMENT", "`n` must be a non-negative number of rows to show (Inf shows all).")
  digits <- dots$digits %||% NULL
  if (!is.null(digits) && (!is.numeric(digits) || length(digits) != 1L ||
      !is.finite(digits) || digits < 1))
    afs_abort("AFS_E_ARGUMENT", "`digits` must be a positive number of significant digits.")
  list(n = n, digits = digits)
}
afs_print_table <- function(tab, dots = list()) {
  if (is.null(tab)) { cat(" (unavailable)\n"); return(invisible(NULL)) }
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  if (all(c("lower", "upper", "gamma") %in% names(tab))) {
    names(tab)[names(tab) == "lower"] <- "bin_lower"
    names(tab)[names(tab) == "upper"] <- "bin_upper"
  }
  for (pc in grep("^probability_", names(tab), value = TRUE)) {
    if (sub("^probability_", "frequency_", pc) %in% names(tab)) tab[[pc]] <- NULL
  }
  opt <- afs_print_opts(dots); total <- nrow(tab)
  show <- if (is.infinite(opt$n)) total else min(total, as.integer(opt$n))
  out <- tab[seq_len(show), , drop = FALSE]
  if (!is.null(opt$digits)) for (cc in names(out))
    if (is.numeric(out[[cc]])) out[[cc]] <- signif(out[[cc]], opt$digits)
  print(tibble::as_tibble(out))
  if (show < total)
    cat(" showing ", show, " of ", total, " rows (use print(x, n = Inf) for all)\n", sep = "")
  invisible(tab)
}
afs_fmt <- function(z, digits = 4L) {
  if (is.null(z) || !length(z) || !is.finite(suppressWarnings(as.numeric(z)[1L]))) "NA" else
    format(signif(as.numeric(z)[1L], digits))
}

#' @export
print.afs_data <- function(x, ...) {
  cat("<afs_data>\n plots:", nrow(x), " variables:", ncol(x), "\n")
  cat(" response:", attr(x, "afs_response", exact = TRUE), "\n")
  cat(" hash:", substr(attr(x, "afs_hash", exact = TRUE), 1, 16), "...\n")
  afs_print_table(as.data.frame(x), list(...)); invisible(x)
}
#' @export
print.afs_roles <- function(x, ...) { cat("<afs_roles>\n"); afs_print_table(x$roles, list(...)); invisible(x) }
#' @export
print.afs_validation <- function(x, ...) { cat("<afs_validation> level=", x$level, "\n", sep = ""); afs_print_table(x$results, list(...)); invisible(x) }
#' @export
print.afs_capabilities <- function(x, ...) { cat("<afs_capabilities>\n"); afs_print_table(as.data.frame(x), list(...)); invisible(x) }
#' @export
print.afs_doctor <- function(x, ...) { cat("<afs_doctor>", x$title, "\n"); afs_print_table(x$results, list(...)); invisible(x) }
#' @export
print.afs_map <- function(x, ...) { print(x$plot); invisible(x) }
#' @export
print.afs_model <- function(x, ...) {
  dg <- list(...)$digits %||% 5L
  cat("<afs_model>\n role:", x$role, " engine:", x$engine, "\n")
  cat(" formula:", paste(deparse(x$formula), collapse = ""), "\n")
  if (!is.null(x$random)) cat(" random:", paste(deparse(x$random), collapse = ""), "\n")
  conv <- tryCatch(afs_model_converged(x), error = function(e) NA)
  cat(" plots:", nrow(x$data), " convergence:",
      if (length(conv) && !is.na(conv)) conv else "unknown",
      " logLik:", afs_fmt(tryCatch(afs_model_loglik(x), error = function(e) NA_real_), dg),
      " AICc:", afs_fmt(tryCatch(afs_model_aicc(x), error = function(e) NA_real_), dg),
      " likelihood:", tryCatch(afs_model_likelihood_type(x), error = function(e) "unknown"), "\n")
  if (length(x$spatial_parameters %||% list()))
    cat(" spatial parameters:", paste(names(x$spatial_parameters),
        vapply(x$spatial_parameters, function(z) afs_fmt(z, dg), character(1)),
        sep = "=", collapse = ", "), "\n")
  cat(" hash:", substr(x$model_hash, 1, 16), "...\n"); invisible(x)
}
#' @export
print.afs_neighbor_map <- function(x, ...) {
  cat("<afs_neighbor_map> rule=", x$rule, " edges=", nrow(x$edges), " plots=", nrow(x$data), "\n", sep = "")
  print(x$plot); invisible(x)
}
#' @export
print.afs_moran <- function(x, ...) { cat("<afs_moran> (permutation p-value; MCSE not stored)\n"); afs_print_table(as.data.frame(x), list(...)); invisible(x) }
#' @export
print.afs_trend <- function(x, ...) { cat("<afs_trend> target=", x$target, " adjusted=", x$adjusted, "\n", sep = ""); afs_print_table(x$summary, list(...)); invisible(x) }
#' @export
print.afs_spatial_signal <- function(x, ...) {
  cat("<afs_spatial_signal> target=", x$target, " adjusted=", x$adjusted, " alpha=", x$alpha %||% NA, "\n", sep = "")
  cat(" evidence:", x$evidence_count, " material:", x$material, "\n")
  afs_print_table(x$evidence, list(...)); invisible(x)
}
#' @export
print.afs_variogram <- function(x, ...) {
  cat("<afs_variogram> type=", x$type, " target=", x$target, " adjusted=", x$adjusted, "\n", sep = "")
  cat(" coordinates:", x$coordinate_system,
      if (!is.null(x$coordinate_units)) paste0(" (", x$coordinate_units, ")") else "",
      " estimator:", x$estimator, " pairs:", nrow(x$pairs), "\n")
  if (!is.null(x$direction_support)) afs_print_table(x$direction_support, list(...))
  else afs_print_table(tidy(x), list(...))
  invisible(x)
}
#' @export
print.afs_vgm_fit <- function(x, ...) {
  dots <- list(...); dg <- dots$digits %||% 5L
  cat("<afs_vgm_fit> family=", x$family, " method=", x$method, " backend=", x$backend,
      " status=", x$status, " convergence=", isTRUE(x$convergence), "\n", sep = "")
  if (length(x$parameters))
    cat(" parameters:", paste(names(x$parameters),
        vapply(x$parameters, function(z) afs_fmt(z, dg), character(1)),
        sep = "=", collapse = ", "), "\n")
  if (length(x$metrics)) afs_print_table(as.data.frame(x$metrics, optional = TRUE), dots)
  if (!is.null(x$cv)) cat(" CV RMSE:", afs_fmt(x$cv$cv_rmse, dg), " mode:", x$cv$mode, "\n")
  if (length(x$warnings)) cat(" warnings:", paste(x$warnings, collapse = "; "), "\n")
  invisible(x)
}
#' @export
print.afs_anisotropy <- function(x, ...) {
  dots <- list(...); dg <- dots$digits %||% 5L
  cat("<afs_anisotropy> method=", x$method, " family=", x$family, "\n", sep = "")
  cat(" selected angle:", afs_fmt(x$selected$angle, dg), " ratio:", afs_fmt(x$selected$ratio, dg),
      " isotropic:", x$isotropic, "\n rule:", x$rule, "\n")
  afs_print_table(x$candidates, dots); invisible(x)
}
#' @export
print.afs_vgm_rank <- function(x, ...) {
  cat("<afs_vgm_rank> selection=", x$selection, " selected=", paste(x$selected, collapse = ", "),
      "\n rule:", x$rule, "\n", sep = "")
  afs_print_table(x$table, list(...)); invisible(x)
}
#' @export
print.afs_kriging <- function(x, ...) {
  cat("<afs_kriging> type=", x$type, " target=", x$target, " backend=", x$backend,
      " support=", x$support, "\n", sep = "")
  cat(" predictions:", nrow(x$predictions), " adjusted training target:", x$adjusted,
      " coordinate units:", x$coordinate_units %||% "undeclared",
      " (std_error is the kriging SD; see tidy() for labelled prediction intervals)\n")
  afs_print_table(x$predictions, list(...)); invisible(x)
}
#' @export
print.afs_kriging_cv <- function(x, ...) {
  cat("<afs_kriging_cv> strategy=", x$folds, " k=", x$k, " backend=", x$backend,
      " model_refit=", x$model_refit, "\n", sep = "")
  afs_print_table(x$metrics, list(...)); invisible(x)
}
#' @export
print.afs_ar1xar1_profile <- function(x, ...) {
  dots <- list(...); dg <- dots$digits %||% 4L
  cat("<afs_ar1xar1_profile> best rho_row=", afs_fmt(x$best$rho_row, dg),
      " rho_col=", afs_fmt(x$best$rho_col, dg),
      " objective=", afs_fmt(x$best$objective, max(dg, 6L)), "\n", sep = "")
  afs_print_table(x$table, dots); invisible(x)
}
#' @export
print.afs_ar1xar1_diagnostic <- function(x, ...) { cat("<afs_ar1xar1_diagnostic>\n"); afs_print_table(x$results, list(...)); invisible(x) }
#' @export
print.afs_spatial_trend <- function(x, ...) {
  cat("<afs_spatial_trend> engine=", x$engine, " component=", x$component,
      " se_available=", isTRUE(x$se_available), "\n", sep = "")
  afs_print_table(x$data, list(...)); invisible(x)
}
#' @export
print.afs_comparison <- function(x, ...) {
  cat("<afs_comparison> selected/equivalent:", paste(x$selected, collapse = ", "), "\n")
  cat(" baseline:", x$baseline %||% "(first candidate)",
      " criteria used:", paste(x$criteria_used, collapse = ", "),
      " directions:", paste(names(x$directions), x$directions, sep = "=", collapse = ", "), "\n")
  afs_print_table(x$table, list(...)); invisible(x)
}
#' @export
print.afs_precision <- function(x, ...) {
  cat("<afs_precision> candidate vs reference (direction declared per metric; point gains, bootstrap interval via afs_precision_boot)\n")
  afs_print_table(x$table, list(...)); invisible(x)
}
#' @export
print.afs_genetic <- function(x, ...) {
  tab <- tidy(x)
  cat("<afs_genetic> type=", x$type, " term=", x$term, " engine=", x$engine %||% "derived",
      " interval level=", x$level %||% NA, " interval type=", unique(tab$interval_type), "\n", sep = "")
  afs_print_table(tab, list(...)); invisible(x)
}
#' @export
print.afs_rank_stability <- function(x, ...) { cat("<afs_rank_stability> reference=", x$reference, "\n", sep = ""); afs_print_table(x$table, list(...)); invisible(x) }
#' @export
print.afs_influence <- function(x, ...) { cat("<afs_influence> unit=", x$unit, " method=", x$method, " failures=", nrow(x$failures), "\n", sep = ""); afs_print_table(x$table, list(...)); invisible(x) }
#' @export
print.afs_spatial_residuals <- function(x, ...) { cat("<afs_spatial_residuals> residual=", x$residual_type, "\n", sep = ""); afs_print_table(x$summary, list(...)); invisible(x) }
#' @export
print.afs_sensitivity <- function(x, ...) { cat("<afs_sensitivity> engine=", x$engine, "\n", sep = ""); afs_print_table(x$comparison, list(...)); invisible(x) }
#' @export
print.afs_bootstrap <- function(x, ...) {
  cat("<afs_bootstrap> method=", x$method, " B=", x$B, " attempted=", x$n_attempted %||% x$B,
      " success=", x$n_success, " failed=", x$n_failed %||% NA,
      " failure_rate=", afs_fmt(x$failure_rate), "\n", sep = "")
  tab <- tryCatch(tidy(x), error = function(e) NULL)
  if (!is.null(tab) && nrow(tab)) afs_print_table(tab, list(...))
  else if (!is.null(x$status)) afs_print_table(x$status, list(...))
  invisible(x)
}
#' @export
print.afs_model_bootstrap <- function(x, ...) {
  cat("<afs_model_bootstrap> B=", x$B, " attempted=", x$n_attempted %||% NA,
      " compared=", x$n_compared, " failed=", x$n_failed %||% NA,
      " (frequencies are bootstrap frequencies, not posterior probabilities)\n", sep = "")
  afs_print_table(x$frequencies, list(...)); invisible(x)
}
#' @export
print.afs_precision_bootstrap <- function(x, ...) {
  cat("<afs_precision_bootstrap> B=", x$B, " attempted=", x$n_attempted %||% NA,
      " success=", x$n_success, " failed=", x$n_failed %||% NA,
      " interval: 95% percentile bootstrap; frequency_gain_positive is a bootstrap frequency\n", sep = "")
  afs_print_table(x$summary, list(...)); invisible(x)
}
#' @export
print.afs_rank_bootstrap <- function(x, ...) {
  cat("<afs_rank_bootstrap> B=", x$B, " attempted=", x$n_attempted %||% x$B,
      " success=", x$n_success, " failed=", x$n_failed %||% NA, " term=", x$term,
      " interval: 95% percentile bootstrap; frequency_top_k is a bootstrap frequency\n", sep = "")
  if (!nrow(x$summary %||% data.frame()))
    cat(" summary is empty: no successful replicate produced ranks; see $failures\n")
  afs_print_table(x$summary, list(...)); invisible(x)
}
#' @export
print.afs_bayes <- function(x, ...) {
  d <- x$diagnostics %||% list()
  cat("<afs_bayes> engine=", x$engine, " role=", x$role,
      " approximation=", x$approximation$type %||% "backend_native",
      " interval: 95% credible (posterior quantiles)\n", sep = "")
  if (!is.null(d$max_rhat) || !is.null(d$min_ess))
    cat(" convergence: max R-hat=", afs_fmt(d$max_rhat), " min ESS=", afs_fmt(d$min_ess),
        " gate_passed=", if (is.null(d$gate_passed)) "unknown" else isTRUE(d$gate_passed), "\n", sep = "")
  if (!is.null(x$priors)) cat(" priors: declared in $priors (report them with any posterior summary)\n")
  tab <- tidy(x)
  if (nrow(tab)) afs_print_table(tab, list(...))
  else if (!is.null(x$posterior$n_success))
    cat(" chains success=", x$posterior$n_success, " failed=", x$posterior$n_failed, "\n", sep = "")
  else cat(" posterior summary unavailable in this object\n")
  invisible(x)
}
#' @export
print.afs_simulation <- function(x, ...) { cat("<afs_simulation> component=", x$component, " engine=", x$engine, " n=", length(x$draws), "\n", sep = ""); cat(" hash:", substr(x$simulation_hash, 1, 16), "...\n"); invisible(x) }
#' @export
print.afs_power <- function(x, ...) {
  cat("<afs_power> target=", x$target, " alpha=", x$alpha,
      " nominal coverage level=", 1 - (x$alpha %||% NA_real_),
      " n_sim=", x$n_sim, " success=", x$n_success,
      " failure_rate=", afs_fmt(x$failure_rate), "\n", sep = "")
  afs_print_table(x$summary, list(...)); invisible(x)
}
#' @export
print.afs_design_candidates <- function(x, ...) { cat("<afs_design_candidates> requested=", x$n_requested, " accepted=", x$n_accepted, " rejected=", nrow(x$rejected), "\n", sep = ""); afs_print_table(x$accepted, list(...)); invisible(x) }
#' @export
print.afs_design_evaluation <- function(x, ...) {
  cat("<afs_design_evaluation> candidates=", nrow(x$summary), " truth_states=", x$n_sim,
      " paired=", x$paired_truth, " metrics=", paste(x$metrics, collapse = ","),
      " (MCSE columns are Monte Carlo uncertainty)\n", sep = "")
  afs_print_table(x$summary, list(...)); invisible(x)
}
#' @export
print.afs_design_recommendation <- function(x, ...) {
  cat("<afs_design_recommendation> rule=", x$rule, " selected/equivalent=",
      paste(x$selected_or_equivalent, collapse = ", "),
      " practical_tolerance=", x$practical_tolerance %||% NA, "\n", sep = "")
  afs_print_table(x$table, list(...)); invisible(x)
}
#' @export
print.afs_workflow <- function(x, ...) { cat("<afs_workflow> spatial=", x$settings$spatial, " uncertainty=", x$settings$uncertainty, " selected/equivalent=", paste(x$selected_or_equivalent, collapse = ", "), "\n", sep = ""); afs_print_table(x$routing_log, list(...)); invisible(x) }
#' @export
print.afs_report_manifest <- function(x, ...) { cat("<afs_report_manifest> format=", x$format, " recomputed=", x$recomputed, "\n file: ", x$file, "\n", sep = ""); invisible(x) }
