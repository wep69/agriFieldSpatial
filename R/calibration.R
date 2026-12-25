# Known-truth calibration of bootstrap and posterior intervals ---------------
# Fase 3.  A calibration claim needs a known truth, a declared n_sim, MCSE
# on every operating characteristic, and under-coverage reported rather
# than hidden.  The built-in scenario is deliberately transparent: an RCBD
# with known genotype effects, an optional separable AR1xAR1 spatial field
# the classical analysis does NOT model (so misspecification shows up as
# measurable under-coverage instead of being assumed away), the package's
# own parametric bootstrap (`afs_bootstrap()`) for the percentile interval
# and top-k selection frequencies, and a conjugate Normal-Normal posterior
# for the declared contrast under an explicit prior (plug-in contrast SE;
# labelled as that approximation, not as a full spatial Bayes fit).

#' Known-truth calibration of bootstrap and HDI/credible intervals
#'
#' Simulates `n_sim` field experiments with known genotype effects
#' (RCBD, genotypes randomised within block, optional separable AR1xAR1
#' spatial field plus iid noise), then measures, against the known truth:
#' coverage and width of the parametric-bootstrap percentile interval for
#' a declared genotype contrast, coverage and width of the posterior
#' HDI and equal-tail credible interval for the same contrast (conjugate
#' Normal-Normal posterior from the BLUE contrast and its plug-in SE under
#' the explicit `prior`; no prior is defaulted), bias/RMSE of the contrast
#' estimate, Brier score of the posterior exceedance probability, and
#' selection/rank performance: top-k accuracy of the estimated ranking,
#' mean bootstrap `frequency_top_k` assigned to truly-top-k vs other
#' genotypes (a bootstrap frequency, never a posterior probability), and
#' Spearman rank correlation with the truth. Every metric carries its
#' Monte Carlo standard error (MCSE) over the attempted `n_sim`
#' replicates (a failed replicate counts as non-coverage / zero accuracy,
#' never disappears), and coverage significantly below the nominal level
#' (estimate + 1.96 MCSE < level) warns with
#' `AFS_W_CALIBRATION_UNDERCOVERAGE` and is flagged in the summary --
#' under-coverage is a result, not something to hide. With
#' `sd_spatial > 0` the classical analysis is misspecified by design, so
#' under-coverage there measures the cost of ignoring spatial correlation;
#' it does not calibrate a full spatial Bayes fit (INLA/MCMC), which needs
#' its own backend-specific study.
#'
#' @param n_sim Number of simulated experiments (declared; MCSEs scale
#'   with it). Small values are smoke tests.
#' @param B Bootstrap replicates per simulated experiment.
#' @param level Nominal interval level.
#' @param seed Reproducible seed.
#' @param truth List with named `genotype_effects` (required), and optional
#'   `n_block` (default 4), `intercept` (10), `block_effects` (default
#'   equally spaced 0..0.6), `sd_noise` (1), `sd_spatial` (0),
#'   `rho_row`/`rho_col` (0.6/0.6, used when `sd_spatial > 0`).
#' @param prior Explicit Normal prior for the contrast,
#'   `list(mean = , sd = )` (required; never defaulted).
#' @param contrast Two genotype labels; estimand is second minus first.
#'   Default: last minus first declared genotype effect.
#' @param threshold Threshold for the posterior exceedance probability /
#'   Brier score (declared; default 0 is stated in the output).
#' @param top_k Selection set size for rank/top-k calibration.
#' @return S3 `afs_calibration` with `summary` (metric, estimate, MCSE,
#'   nominal, n_sim, n_success, definition, under-coverage flag),
#'   per-replicate ledger, truth, prior and declarations.
#' @examples
#' afs_calibration(n_sim = 8, B = 39, seed = 11,
#'                 truth = list(genotype_effects = c(A = 0, B = 0.4, C = 0.8, D = 1.2)),
#'                 prior = list(mean = 0, sd = 5))
#' @export
afs_calibration <- function(n_sim = 100, B = 199, level = 0.95, seed = NULL,
                            truth, prior, contrast = NULL, threshold = 0,
                            top_k = 1) {
  n_sim <- afs_assert_positive_integer(n_sim, "n_sim")
  B <- afs_assert_positive_integer(B, "B")
  afs_posterior_validate_args(level, threshold, NULL)
  if (missing(truth) || !is.list(truth) || is.null(truth$genotype_effects)) {
    afs_abort("AFS_E_ARGUMENT", "`truth` must be a list with named `genotype_effects`: calibration is against a declared known truth, never an assumed one.")
  }
  if (missing(prior) || !is.list(prior) || is.null(prior$mean) ||
      is.null(prior$sd) || !is.finite(prior$mean) || !is.finite(prior$sd) ||
      prior$sd <= 0) {
    afs_abort("AFS_E_BAYES_PRIOR", "`prior = list(mean = , sd = )` for the contrast is required and is never defaulted.")
  }
  eff <- truth$genotype_effects
  if (!is.numeric(eff) || is.null(names(eff)) || length(eff) < 3L ||
      any(!is.finite(eff)) || anyDuplicated(names(eff))) {
    afs_abort("AFS_E_ARGUMENT", "`truth$genotype_effects` must be a named numeric vector of at least three finite genotype effects.")
  }
  genotypes <- names(eff)
  n_block <- afs_assert_positive_integer(truth$n_block %||% 4L, "truth$n_block")
  intercept <- as.numeric(truth$intercept %||% 10)
  block_effects <- truth$block_effects %||%
    seq(0, 0.6, length.out = n_block)
  if (!is.numeric(block_effects) || length(block_effects) != n_block ||
      any(!is.finite(block_effects))) {
    afs_abort("AFS_E_ARGUMENT", "`truth$block_effects` must be finite with one value per block.")
  }
  sd_noise <- as.numeric(truth$sd_noise %||% 1)
  sd_spatial <- as.numeric(truth$sd_spatial %||% 0)
  rho_row <- as.numeric(truth$rho_row %||% 0.6)
  rho_col <- as.numeric(truth$rho_col %||% 0.6)
  if (!is.finite(sd_noise) || sd_noise <= 0 || !is.finite(sd_spatial) ||
      sd_spatial < 0 || abs(rho_row) >= 1 || abs(rho_col) >= 1) {
    afs_abort("AFS_E_ARGUMENT", "Require sd_noise > 0, sd_spatial >= 0 and |rho_row|, |rho_col| < 1.")
  }
  contrast <- contrast %||% c(genotypes[1L], genotypes[length(genotypes)])
  if (!is.character(contrast) || length(contrast) != 2L ||
      !all(contrast %in% genotypes) || contrast[1L] == contrast[2L]) {
    afs_abort("AFS_E_ARGUMENT", "`contrast` must name two distinct declared genotypes; the estimand is second minus first.")
  }
  top_k <- afs_assert_positive_integer(top_k, "top_k")
  if (top_k >= length(genotypes)) {
    afs_abort("AFS_E_ARGUMENT", "`top_k` must be smaller than the number of genotypes.")
  }
  true_contrast <- unname(eff[contrast[2L]] - eff[contrast[1L]])
  true_top <- names(sort(eff, decreasing = TRUE))[seq_len(top_k)]
  seeds <- afs_sim_seed_stream(n_sim, seed)

  # Separable AR1xAR1 field covariance over the block x position lattice.
  ar1_cov <- function(n, rho) rho^abs(outer(seq_len(n), seq_len(n), "-"))
  spatial_chol <- NULL
  if (sd_spatial > 0) {
    cov_field <- sd_spatial^2 *
      kronecker(ar1_cov(n_block, rho_row), ar1_cov(length(genotypes), rho_col))
    spatial_chol <- chol(cov_field + diag(1e-10, nrow(cov_field)))
  }

  one <- function(i) {
    s <- seeds[[i]]
    layout <- afs_with_seed(s, {
      do.call(rbind, lapply(seq_len(n_block), function(b) {
        data.frame(block = paste0("B", b), row = b,
                   col = seq_along(genotypes),
                   genotype = sample(genotypes),
                   stringsAsFactors = FALSE)
      }))
    })
    layout$plot_id <- paste0("P", seq_len(nrow(layout)))
    field <- if (!is.null(spatial_chol)) {
      as.numeric(crossprod(spatial_chol,
                           afs_with_seed(s + 101L, stats::rnorm(nrow(layout)))))
    } else rep(0, nrow(layout))
    layout$yield <- intercept + block_effects[layout$row] +
      unname(eff[layout$genotype]) + field +
      afs_with_seed(s + 202L, stats::rnorm(nrow(layout), sd = sd_noise))
    x <- afs_data(layout, "yield", "plot_id", row = "row", col = "col",
                  block = "block", genotype = "genotype")
    model <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x)
    blue <- afs_blue(model, "genotype", vcov = TRUE, interval = FALSE)
    est_tab <- as.data.frame(blue$estimates)
    est <- stats::setNames(est_tab$estimate, est_tab$level)
    V <- blue$vcov
    if (is.null(V) || !all(contrast %in% rownames(V))) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "BLUE contrast covariance unavailable for calibration.")
    }
    cc <- numeric(length(genotypes)); names(cc) <- genotypes
    cc[contrast[2L]] <- 1; cc[contrast[1L]] <- -1
    est_contrast <- sum(cc[genotypes] * est[genotypes])
    se_contrast <- sqrt(as.numeric(crossprod(cc[genotypes],
                                             V[genotypes, genotypes] %*% cc[genotypes])))

    # Package parametric bootstrap: percentile interval for the contrast
    # and top-k selection frequencies from the same refits.
    boot <- suppressWarnings(
      afs_bootstrap(model, method = "parametric", B = B,
                    seed = s + 303L, refit = TRUE))
    boot_contrast <- numeric(); boot_top <- stats::setNames(
      numeric(length(genotypes)), genotypes)
    n_boot_ok <- 0L
    for (rep in boot$replicates) {
      if (!identical(rep$status, "ok") || is.null(rep$refit)) next
      btab <- tryCatch(as.data.frame(
        afs_blue(rep$refit, "genotype", vcov = FALSE, interval = FALSE)$estimates),
        error = function(e) NULL)
      if (is.null(btab)) next
      best <- stats::setNames(btab$estimate, btab$level)[genotypes]
      if (any(!is.finite(best))) next
      n_boot_ok <- n_boot_ok + 1L
      boot_contrast <- c(boot_contrast, sum(cc * best))
      ranks <- rank(-best, ties.method = "average")
      boot_top <- boot_top + as.numeric(ranks <= top_k)
    }
    if (n_boot_ok < 10L) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
        "Only ", n_boot_ok, " of ", B, " bootstrap refits succeeded in a ",
        "calibration replicate; percentile interval is not defensible."))
    }
    alpha <- 1 - level
    boot_ci <- unname(stats::quantile(boot_contrast,
                                      c(alpha / 2, 1 - alpha / 2), type = 7))
    freq_top <- boot_top / n_boot_ok
    freq_top_attempted <- boot_top / B

    # Conjugate Normal-Normal posterior for the contrast (explicit prior,
    # plug-in SE), summarised through the same posterior machinery as any
    # afs_bayes object so HDI/pd definitions cannot drift apart.
    post_var <- 1 / (1 / prior$sd^2 + 1 / se_contrast^2)
    post_mean <- post_var * (prior$mean / prior$sd^2 +
                             est_contrast / se_contrast^2)
    bayes_obj <- structure(list(
      engine = "conjugate_normal", role = "calibration_contrast",
      posterior = list(fixed_summary = tibble::tibble(
        term = "contrast", mean = post_mean, sd = sqrt(post_var),
        q025 = post_mean + stats::qnorm(0.025) * sqrt(post_var),
        median = post_mean,
        q975 = post_mean + stats::qnorm(0.975) * sqrt(post_var)),
        fixed_summary_method = "conjugate_normal_normal_plugin_se"),
      diagnostics = list(gate_passed = NA),
      priors = list(contrast = prior), data_hash = NA_character_),
      class = "afs_bayes")
    ps <- afs_posterior_summary(bayes_obj, parameters = "contrast",
                                level = level, threshold = threshold,
                                on_gate_failed = "ignore")$table
    est_top <- names(sort(est[genotypes], decreasing = TRUE))[seq_len(top_k)]
    list(
      success = TRUE, seed = s,
      estimate = est_contrast, se = se_contrast,
      boot_lower = boot_ci[1L], boot_upper = boot_ci[2L],
      boot_coverage = as.numeric(true_contrast >= boot_ci[1L] &&
                                 true_contrast <= boot_ci[2L]),
      boot_width = boot_ci[2L] - boot_ci[1L],
      hdi_lower = ps$hdi_lower, hdi_upper = ps$hdi_upper,
      hdi_coverage = as.numeric(true_contrast >= ps$hdi_lower &&
                                true_contrast <= ps$hdi_upper),
      hdi_width = ps$hdi_upper - ps$hdi_lower,
      credible_coverage = as.numeric(true_contrast >= ps$credible_lower &&
                                     true_contrast <= ps$credible_upper),
      prob_gt_threshold = ps$prob_gt_threshold,
      brier = (ps$prob_gt_threshold -
               as.numeric(true_contrast > threshold))^2,
      topk_accuracy = length(intersect(est_top, true_top)) / top_k,
      mean_frequency_true_topk = mean(freq_top[true_top]),
      mean_frequency_false_topk = mean(freq_top[setdiff(genotypes, true_top)]),
      mean_frequency_true_topk_attempted = mean(freq_top_attempted[true_top]),
      spearman_rank = suppressWarnings(
        stats::cor(est[genotypes], eff[genotypes], method = "spearman")),
      n_boot_success = n_boot_ok, boot_failure_rate = 1 - n_boot_ok / B)
  }

  res <- lapply(seq_len(n_sim), function(i) {
    tryCatch(one(i), error = function(e) list(
      success = FALSE, seed = seeds[[i]], error = conditionMessage(e)))
  })
  ok <- vapply(res, function(z) isTRUE(z$success), logical(1))
  failures <- tibble::tibble(
    sim_id = which(!ok), seed = seeds[!ok],
    message = vapply(res[!ok], function(z) z$error %||% "unknown failure",
                     character(1)))
  pull <- function(nm) vapply(res, function(z) {
    v <- z[[nm]] %||% NA_real_; as.numeric(v)[1L]
  }, numeric(1))
  reps <- tibble::tibble(sim_id = seq_len(n_sim), seed = seeds, success = ok)
  for (nm in c("estimate", "se", "boot_lower", "boot_upper", "boot_coverage",
               "boot_width", "hdi_lower", "hdi_upper", "hdi_coverage",
               "hdi_width", "credible_coverage", "prob_gt_threshold", "brier",
               "topk_accuracy", "mean_frequency_true_topk",
               "mean_frequency_false_topk",
               "mean_frequency_true_topk_attempted", "spearman_rank",
               "n_boot_success", "boot_failure_rate")) {
    reps[[nm]] <- pull(nm)
  }

  # Attempted denominator throughout: a failed replicate contributes its
  # declared `failure_value` (non-coverage / zero accuracy by default;
  # the Brier score of a 0 probability and a failure indicator of 1 for
  # the metrics where 0 would flatter failure).  Conditional-on-success
  # coverage is beside it, labelled.
  metric_row <- function(metric, values, nominal, definition,
                         attempted = TRUE, failure_value = 0) {
    vv <- if (attempted) ifelse(ok & is.finite(values), values, failure_value)
          else values[ok & is.finite(values)]
    n <- if (attempted) n_sim else length(vv)
    est <- if (n) mean(vv) else NA_real_
    mcse <- if (n > 1L) stats::sd(vv) / sqrt(n) else NA_real_
    data.frame(metric = metric, estimate = est, mcse = mcse,
               nominal = nominal, n_sim = n_sim, n_success = sum(ok),
               denominator = if (attempted) "attempted" else "successful",
               undercoverage = is.finite(nominal) && is.finite(est) &&
                 is.finite(mcse) && (est + 1.96 * mcse < nominal),
               definition = definition, stringsAsFactors = FALSE)
  }
  summary <- do.call(rbind, list(
    metric_row("bootstrap_percentile_coverage", reps$boot_coverage, level,
               "parametric-bootstrap percentile interval covers the true contrast; failure = non-coverage"),
    metric_row("bootstrap_percentile_coverage_success", reps$boot_coverage,
               level, "same, conditional on successful replicates", FALSE),
    metric_row("posterior_hdi_coverage", reps$hdi_coverage, level,
               "posterior HDI (conjugate Normal, explicit prior, plug-in SE) covers the true contrast; failure = non-coverage"),
    metric_row("posterior_credible_coverage", reps$credible_coverage, level,
               "equal-tail credible interval covers the true contrast; failure = non-coverage"),
    metric_row("bootstrap_interval_width", reps$boot_width, NA_real_,
               "mean bootstrap percentile interval width, successful replicates", FALSE),
    metric_row("posterior_hdi_width", reps$hdi_width, NA_real_,
               "mean posterior HDI width, successful replicates", FALSE),
    # Nominal is NA: bias is not a coverage, so it must never carry the
    # under-coverage flag/warning (its expected value 0 is in the text).
    metric_row("contrast_bias", reps$estimate - true_contrast, NA_real_,
               "mean BLUE contrast estimate minus true contrast (expected 0), successful replicates", FALSE),
    metric_row("contrast_mse", (reps$estimate - true_contrast)^2, NA_real_,
               "mean squared contrast error, successful replicates (RMSE = sqrt of this, in declaration)", FALSE),
    metric_row("brier_prob_gt_threshold", reps$brier, NA_real_,
               "Brier score of posterior P(contrast > threshold) vs known truth indicator; failure scores as the Brier error of a 0 probability, (0 - indicator)^2, via attempted denominator", TRUE,
               failure_value = (0 - as.numeric(true_contrast > threshold))^2),
    metric_row("topk_accuracy", reps$topk_accuracy, NA_real_,
               "fraction of estimated top-k set that is truly top-k; failure = 0"),
    metric_row("mean_frequency_true_topk", reps$mean_frequency_true_topk,
               NA_real_,
               "mean bootstrap frequency_top_k (successful-refit denominator) of truly top-k genotypes; a frequency, not a posterior probability", FALSE),
    metric_row("mean_frequency_false_topk", reps$mean_frequency_false_topk,
               NA_real_,
               "mean bootstrap frequency_top_k of genotypes that are not truly top-k", FALSE),
    metric_row("mean_frequency_true_topk_attempted",
               reps$mean_frequency_true_topk_attempted, NA_real_,
               "mean bootstrap frequency_top_k with attempted-B denominator, truly top-k genotypes", FALSE),
    metric_row("spearman_rank_correlation", reps$spearman_rank, NA_real_,
               "Spearman correlation of estimated genotype means with true effects, successful replicates", FALSE),
    metric_row("bootstrap_failure_rate", reps$boot_failure_rate, NA_real_,
               "mean within-replicate bootstrap refit failure rate", FALSE),
    metric_row("replicate_failure_rate", as.numeric(!ok), NA_real_,
               "failed calibration replicates / attempted n_sim",
               failure_value = 1)
  ))
  rmse <- sqrt(summary$estimate[summary$metric == "contrast_mse"])
  under <- summary$metric[summary$undercoverage]
  if (length(under)) {
    afs_warn("AFS_W_CALIBRATION_UNDERCOVERAGE", paste0(
      "Calibration under-coverage at nominal level ", level, " (n_sim = ",
      n_sim, "): ", paste(vapply(under, function(m) {
        r <- summary[summary$metric == m, ]
        paste0(m, " = ", round(r$estimate, 3), " (MCSE ",
               round(r$mcse, 3), ")")
      }, character(1)), collapse = "; "),
      ". This is reported, not adjusted away",
      if (sd_spatial > 0) paste0(
        ": with sd_spatial = ", sd_spatial,
        " the classical analysis ignores the AR1xAR1 field, so ",
        "under-coverage measures that misspecification cost") else "",
      "."))
  }
  if (any(!ok)) {
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      sum(!ok), " of ", n_sim, " calibration replicates failed and remain ",
      "in the attempted denominator. First failure: ", failures$message[1L]))
  }
  structure(list(
    summary = tibble::as_tibble(summary), replicates = reps,
    failures = failures, n_sim = n_sim, B = B, level = level,
    n_success = sum(ok), failure_rate = mean(!ok),
    contrast = contrast, true_contrast = true_contrast,
    true_top_k = true_top, top_k = top_k, threshold = threshold,
    truth = list(genotype_effects = eff, n_block = n_block,
                 intercept = intercept, block_effects = block_effects,
                 sd_noise = sd_noise, sd_spatial = sd_spatial,
                 rho_row = rho_row, rho_col = rho_col),
    prior = prior, contrast_rmse = rmse, seeds = seeds,
    declaration = paste0(
      "Known-truth calibration, n_sim = ", n_sim, " attempted replicates, ",
      "B = ", B, " bootstrap refits each, nominal level = ", level,
      ". Contrast ", contrast[2L], " - ", contrast[1L], " (true value ",
      true_contrast, "); threshold = ", threshold,
      "; prior N(", prior$mean, ", ", prior$sd, "^2) declared. ",
      "Bootstrap top-k values are frequencies, not posterior probabilities. ",
      "Posterior is conjugate Normal-Normal with plug-in SE, not a full ",
      "spatial Bayes fit. Contrast RMSE = ", signif(rmse, 4), ".")),
    class = "afs_calibration")
}

#' @export
print.afs_calibration <- function(x, digits = 3L, ...) {
  cat("Known-truth calibration (n_sim = ", x$n_sim, " attempted, ",
      x$n_success, " successful; B = ", x$B, "; level = ", x$level, ")\n",
      sep = "")
  cat(x$declaration, "\n")
  tab <- as.data.frame(x$summary)
  print(tab[, c("metric", "estimate", "mcse", "nominal", "denominator",
                "undercoverage")], digits = digits, row.names = FALSE)
  invisible(x)
}

#' @export
tidy.afs_calibration <- function(x, ...) x$summary

#' @export
glance.afs_calibration <- function(x, ...) {
  tibble::tibble(class = "afs_calibration", n_sim = x$n_sim, B = x$B,
                 level = x$level, n_success = x$n_success,
                 failure_rate = x$failure_rate,
                 true_contrast = x$true_contrast, top_k = x$top_k)
}
