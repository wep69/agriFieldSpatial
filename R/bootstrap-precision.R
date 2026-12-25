#' Bootstrap uncertainty for precision gain
#'
#' Candidate and reference are refitted on the same generated response in
#' each replicate, so pairing is preserved and uncertainty in the difference
#' is not inflated by independent resampling. The data-generating process
#' (DGP) is declared explicitly: simulating only from the reference would
#' report the gain distribution in a world where the reference is true, not
#' uncertainty about the observed gain.
#'
#' @details
#' `dgp` selects the plug-in truth used to generate responses:
#' * `"candidate"` (default): the candidate model as fitted. The gain
#'   distribution is centred near the observed gain if the candidate captures
#'   the dependence structure; this is the usual parametric-bootstrap
#'   uncertainty statement for the estimated gain.
#' * `"reference"`: the reference model as fitted. This is a null-like
#'   calibration (gain expected near zero by construction), useful to check
#'   that the procedure does not manufacture gains, but it is NOT an interval
#'   for the observed gain.
#' * `"both"`: `B` replicates under each of candidate and reference, reported
#'   side by side by `dgp` in `draws`/`summary` (total `2 * B`).
#' * `"mixture"`: `B` replicates with the DGP drawn per replicate using
#'   declared `dgp_weights` over candidate/reference (equal by default).
#'
#' Summaries report attempted replicates, finite-gain replicates, percentile
#' interval, median and `frequency_gain_positive` (deprecated alias `probability_gain_positive`), each with Monte Carlo
#' standard errors (MCSE; quantile MCSE is a spacing approximation).
#' `frequency_gain_positive_attempted` keeps failed/non-finite replicates
#' in the denominator. `B` below 199 (per DGP for `"both"`) triggers a
#' small-B warning.
#'
#' @param model Candidate fitted model.
#' @param reference Reference fitted model.
#' @param B Number of paired bootstrap replicates (per DGP for `dgp = "both"`).
#' @param method Parametric bootstrap (plug-in DGP as declared by `dgp`).
#' @param metrics Precision metrics.
#' @param seed Reproducibility seed.
#' @param dgp Data-generating process: `"candidate"` (default), `"reference"`,
#'   `"both"`, or `"mixture"`.
#' @param dgp_weights Mixture weights over `c(candidate, reference)`, named or
#'   in that order; only used with `dgp = "mixture"`.
#' @param ... Reserved.
#' @return S3 `afs_precision_bootstrap` with DGP declaration, paired gain draws
#'   by DGP, percentile intervals with MCSE, and retained failures.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,engine="native")
#' afs_precision_boot(m1,m0,B=5,metrics="residual_variance",seed=23)
#' afs_precision_boot(m1,m0,B=5,metrics="residual_variance",seed=23,dgp="both")
#' \dontrun{afs_precision_boot(m1,m0,B=999,metrics=c("sed","pev","cv_rmse"),seed=260901)}
#' @export
afs_precision_boot <- function(model, reference, B = 999, method = "parametric",
                               metrics = c("sed","pev","cv_rmse"), seed = NULL,
                               dgp = c("candidate", "reference", "both", "mixture"),
                               dgp_weights = NULL, ...) {
  if (!afs_is_model(model) || !afs_is_model(reference)) {
    afs_abort("AFS_E_MODEL_COMPARISON", "`model` and `reference` must be fitted `afs_model` objects.")
  }
  if (!identical(model$data_hash, reference$data_hash)) {
    afs_abort("AFS_E_MODEL_COMPARISON", "Paired precision bootstrap requires models fitted to the same frozen data state.")
  }
  if (!identical(method, "parametric")) {
    afs_abort("AFS_E_ARGUMENT", "`afs_precision_boot()` validates `method='parametric'` with the DGP declared by `dgp`.")
  }
  dgp <- afs_match(dgp, c("candidate", "reference", "both", "mixture"), "dgp")
  invisible(afs_seed_stream(B, seed))  # validates B
  afs_boot_warn_small_B(B, "afs_precision_boot", per_dgp = identical(dgp, "both"))

  generators <- list(candidate = model, reference = reference)
  weights <- NULL
  tasks <- list()
  if (dgp %in% c("candidate", "reference")) {
    if (!is.null(dgp_weights)) afs_abort("AFS_E_ARGUMENT", "`dgp_weights` only applies to `dgp = 'mixture'`.")
    s <- afs_boot_stream_seeds(B, seed, afs_boot_model_key(generators[[dgp]]))
    for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp = dgp, seed = s[[i]])
    B_per_dgp <- as.integer(B)
  } else if (identical(dgp, "both")) {
    if (!is.null(dgp_weights)) afs_abort("AFS_E_ARGUMENT", "`dgp_weights` only applies to `dgp = 'mixture'`; `dgp = 'both'` runs B replicates under each DGP.")
    for (lab in c("candidate", "reference")) {
      s <- afs_boot_stream_seeds(B, seed, afs_boot_model_key(generators[[lab]]))
      for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp = lab, seed = s[[i]])
    }
    B_per_dgp <- as.integer(B)
  } else {
    weights <- afs_boot_validate_weights(dgp_weights, c("candidate", "reference"))
    mix <- afs_boot_mixture_tasks(B, seed, c("candidate", "reference"), weights)
    for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp = mix$dgp[[i]], seed = mix$seeds[[i]])
    B_per_dgp <- NA_integer_
  }

  rows <- vector("list", length(tasks))
  failures <- vector("list", length(tasks))
  replicate_warnings <- vector("list", length(tasks))
  for (i in seq_along(tasks)) {
    task <- tasks[[i]]; s <- task$seed; generator <- generators[[task$dgp]]
    res <- afs_boot_try(afs_with_seed(s, {
      yy <- afs_simulate_model_response(generator, "parametric")
      bd <- afs_recanonicalize_response(generator$data, yy,
                                        metadata_note = paste0("paired precision bootstrap dgp=", task$dgp, " seed=", s))
      r0 <- afs_refit_model_template(reference, bd)
      r1 <- afs_refit_model_template(model, bd)
      pg <- afs_precision_gain(r1, r0, metrics = metrics)
      transform(pg$table, dgp = task$dgp, replicate = i, seed = s, status = "ok")
    }))
    replicate_warnings[[i]] <- res$warnings
    if (res$ok) {
      rows[[i]] <- res$value
    } else {
      failures[[i]] <- data.frame(dgp = task$dgp, replicate = i, seed = s,
                                  status = "failed", message = res$error,
                                  stringsAsFactors = FALSE)
    }
  }
  draws <- if (any(lengths(rows) > 0)) tibble::as_tibble(do.call(rbind, rows[lengths(rows) > 0])) else tibble::tibble()
  fail <- if (any(lengths(failures) > 0)) tibble::as_tibble(do.call(rbind, failures[lengths(failures) > 0])) else tibble::tibble()

  # Attempted replicates per DGP label (mixture also reported pooled).
  attempted_by_dgp <- table(vapply(tasks, `[[`, character(1), "dgp"))
  summary_rows <- list()
  dgp_levels <- if (identical(dgp, "mixture")) c("mixture", names(attempted_by_dgp)) else names(attempted_by_dgp)
  for (dl in dgp_levels) {
    attempted <- if (identical(dl, "mixture")) length(tasks) else as.integer(attempted_by_dgp[[dl]])
    d_sub <- if (nrow(draws) && "dgp" %in% names(draws)) {
      if (identical(dl, "mixture")) draws else draws[draws$dgp == dl, , drop = FALSE]
    } else draws
    for (met in metrics) {
      d <- if (nrow(d_sub) && "metric" %in% names(d_sub)) d_sub[d_sub$metric == met, , drop = FALSE] else d_sub[0, , drop = FALSE]
      g <- if (nrow(d) && "gain_percent" %in% names(d)) d$gain_percent[is.finite(d$gain_percent)] else numeric()
      n_finite <- length(g)
      med <- if (n_finite) stats::median(g) else NA_real_
      lo <- if (n_finite) unname(stats::quantile(g, .025)) else NA_real_
      hi <- if (n_finite) unname(stats::quantile(g, .975)) else NA_real_
      p_pos <- if (n_finite) mean(g > 0) else NA_real_
      p_pos_att <- if (attempted > 0L) sum(g > 0) / attempted else NA_real_
      summary_rows[[length(summary_rows) + 1L]] <- data.frame(
        dgp = dl, metric = met,
        attempted = attempted, n = n_finite, n_finite = n_finite,
        n_failed_or_nonfinite = attempted - n_finite,
        median = med, median_mcse = afs_boot_quantile_mcse(g, 0.5),
        mean = if (n_finite) mean(g) else NA_real_,
        mean_mcse = afs_boot_mean_mcse(g),
        lower = lo, lower_mcse = afs_boot_quantile_mcse(g, .025),
        upper = hi, upper_mcse = afs_boot_quantile_mcse(g, .975),
        frequency_gain_positive = p_pos,
        frequency_gain_positive_mcse = afs_boot_mcse_prop(p_pos, n_finite),
        frequency_gain_positive_attempted = p_pos_att,
        frequency_gain_positive_attempted_mcse = afs_boot_mcse_prop(p_pos_att, attempted),
        # Deprecated aliases (identical values): a bootstrap frequency is not
        # a posterior probability; new code should use frequency_*.
        probability_gain_positive = p_pos,
        probability_gain_positive_mcse = afs_boot_mcse_prop(p_pos, n_finite),
        probability_gain_positive_attempted = p_pos_att,
        probability_gain_positive_attempted_mcse = afs_boot_mcse_prop(p_pos_att, attempted),
        interval_level = 0.95,
        interval_type = "percentile bootstrap interval (2.5%/97.5% quantiles)",
        interval_source = "precision_bootstrap",
        stringsAsFactors = FALSE)
    }
  }
  summary <- tibble::as_tibble(do.call(rbind, summary_rows))
  n_failed <- nrow(fail)
  if (n_failed > 0L) {
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      n_failed, " of ", length(tasks), " paired precision-bootstrap replicates failed and remain in the ",
      "attempted denominator. First failure: ", fail$message[[1L]]))
  }
  nonfinite <- summary$n_failed_or_nonfinite - ifelse(summary$dgp == "mixture", n_failed,
                                                      vapply(summary$dgp, function(dl) sum(fail$dgp == dl), integer(1)))
  if (any(nonfinite > 0L)) {
    bad <- summary[nonfinite > 0L, , drop = FALSE]
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      "Non-finite precision gains (metric unavailable for a refitted candidate/reference) in: ",
      paste(paste0(bad$dgp, "/", bad$metric, " (", nonfinite[nonfinite > 0L], ")"), collapse = ", "),
      ". They are excluded from percentile summaries but kept in attempted denominators."))
  }
  semantics <- switch(dgp,
    candidate = "DGP = candidate model as fitted (plug-in truth); gain distribution is uncertainty about the observed gain under the candidate",
    reference = "DGP = reference model as fitted (null-like calibration); gain near zero by construction, NOT an interval for the observed gain",
    both = "B replicates under candidate-as-truth and B under reference-as-truth, reported side by side by dgp",
    mixture = "DGP drawn per replicate from candidate/reference with declared dgp_weights; 'mixture' summary pools them")
  structure(
    list(method = method, dgp = dgp, dgp_weights = weights,
         B = as.integer(B), B_per_dgp = B_per_dgp, B_total = length(tasks),
         metrics = metrics, seeds = vapply(tasks, function(z) as.integer(z$seed), integer(1)),
         draws = draws, summary = summary, failures = fail,
         replicate_warnings = replicate_warnings,
         n_attempted = length(tasks), n_success = length(tasks) - n_failed,
         n_failed = n_failed,
         failure_rate = if (length(tasks)) n_failed / length(tasks) else NA_real_,
         failure_rate_mcse = afs_boot_mcse_prop(if (length(tasks)) n_failed / length(tasks) else NA_real_, length(tasks)),
         dgp_declaration = afs_boot_dgp_declaration(generators, c("candidate", "reference"), weights),
         semantics = semantics,
         model_hash = model$model_hash, reference_hash = reference$model_hash),
    class = "afs_precision_bootstrap")
}
