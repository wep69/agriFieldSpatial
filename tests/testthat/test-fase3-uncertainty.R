# Fase 3: posterior HDI/pd/ROPE, decision, prior sensitivity, calibration.
# Analytic regressions: Normal and Exponential HDI/pd/ROPE against closed
# forms, weighted-grid and Normal-mixture posteriors against hand-computed
# values, and the bootstrap-frequency refusal.

mk_mcmc <- function(draws, gate = TRUE, priors = list(x = "declared")) {
  if (is.null(colnames(draws))) colnames(draws) <- "x"
  # Four chains, as the convergence gate requires; a single chain
  # invalidates R-hat/ESS by design (Fase 1).
  chains <- lapply(split(seq_len(nrow(draws)),
                         rep(1:4, each = ceiling(nrow(draws) / 4))[seq_len(nrow(draws))]),
                   function(i) draws[i, , drop = FALSE])
  structure(list(engine = "mcmc", role = "mcmc_spatial",
                 posterior = list(samples = chains),
                 diagnostics = list(gate_passed = gate),
                 priors = priors, data_hash = "same"),
            class = "afs_bayes")
}

test_that("Normal posterior: HDI, pd and ROPE match closed forms", {
  set.seed(42)
  b <- mk_mcmc(matrix(stats::rnorm(40000, mean = 1, sd = 1), ncol = 1))
  s <- afs_posterior_summary(b, threshold = 0, rope = 0.1)$table
  expect_equal(s$source, "mcmc_draws")
  # 95% HDI of N(1,1) is 1 +/- 1.96; pd = Phi(1); ROPE mass = Phi(-0.9)-Phi(-1.1)
  expect_equal(s$hdi_lower, 1 - 1.959964, tolerance = 0.05)
  expect_equal(s$hdi_upper, 1 + 1.959964, tolerance = 0.05)
  expect_equal(s$pd, stats::pnorm(1), tolerance = 0.01)
  expect_equal(s$prob_gt_threshold, stats::pnorm(1), tolerance = 0.01)
  expect_equal(s$pct_in_rope, stats::pnorm(-0.9) - stats::pnorm(-1.1),
               tolerance = 0.06)
  expect_equal(s$hdi_rope_relation, "hdi_overlaps_rope")
  expect_true(is.finite(s$ess) && s$ess > 0)
  expect_true(is.finite(s$mcse_mean) && is.finite(s$pd_mcse))
  expect_true(s$gate_passed)
})

test_that("Exponential posterior: HDI starts at the boundary", {
  set.seed(43)
  b <- mk_mcmc(matrix(stats::rexp(40000, rate = 1), ncol = 1))
  s <- afs_posterior_summary(b, threshold = 0.5)$table
  # 95% HDI of Exp(1) is [0, -log(0.05)]; pd vs 0.5 is P(X > 0.5) = exp(-0.5)
  expect_lt(s$hdi_lower, 0.02)
  expect_equal(s$hdi_upper, -log(0.05), tolerance = 0.08)
  expect_equal(s$pd, exp(-0.5), tolerance = 0.01)
  # HDI is strictly narrower than the equal-tail interval here.
  expect_lt(s$hdi_upper - s$hdi_lower, s$credible_upper - s$credible_lower)
})

test_that("threshold/ROPE are declared, never silently defaulted", {
  set.seed(44)
  b <- mk_mcmc(matrix(stats::rnorm(2000), ncol = 1))
  s <- afs_posterior_summary(b)$table
  expect_true(is.na(s$pd) && is.na(s$pct_in_rope) && is.na(s$threshold))
  expect_error(afs_posterior_summary(b, rope = 0.1),
               class = "AFS_E_ARGUMENT") # delta without threshold
  s2 <- afs_posterior_summary(b, rope = c(-0.1, 0.1))$table
  expect_equal(c(s2$rope_lower, s2$rope_upper), c(-0.1, 0.1))
  expect_true(is.finite(s2$pct_in_rope))
})

test_that("bootstrap frequencies and raw vectors are refused by name", {
  boot <- structure(list(summary = data.frame(frequency_top_k = 0.8)),
                    class = "afs_rank_bootstrap")
  err <- tryCatch(afs_posterior_summary(boot, threshold = 0),
                  error = function(e) e)
  expect_true(inherits(err, "AFS_E_POSTERIOR_SOURCE"))
  expect_match(conditionMessage(err), "bootstrap frequency|sampling")
  expect_error(afs_posterior_summary(stats::rnorm(100), threshold = 0),
               class = "AFS_E_POSTERIOR_SOURCE")
  expect_error(afs_posterior_decision(boot, "x", threshold = 0),
               class = "AFS_E_POSTERIOR_SOURCE")
})

test_that("weighted INLA grid posterior: exact HDI/pd/ROPE, MCSE declared NA", {
  grid <- expand.grid(rho_row = c(-0.5, 0, 0.5, 0.9),
                      rho_col = c(0, 0.5), KEEP.OUT.ATTRS = FALSE)
  # Marginal rho_row weights: 0.05, 0.15, 0.50, 0.30 (split over rho_col).
  grid$posterior_weight <- c(0.025, 0.075, 0.25, 0.15,
                             0.025, 0.075, 0.25, 0.15)
  b <- structure(list(engine = "INLA", role = "ar1xar1",
                      posterior = list(grid = tibble::as_tibble(grid)),
                      diagnostics = list(), priors = list()),
                 class = "afs_bayes")
  s <- afs_posterior_summary(b, parameters = "rho_row", threshold = 0,
                             rope = 0.1, level = 0.8)$table
  expect_equal(s$source, "inla_rho_grid_weighted_marginal")
  expect_equal(s$mean, -0.5 * 0.05 + 0.5 * 0.5 + 0.9 * 0.3)
  expect_equal(s$prob_gt_threshold, 0.8)
  expect_equal(s$pd, 0.8)
  expect_equal(s$pct_in_rope, 0.15) # only rho = 0 inside [-0.1, 0.1]
  # Shortest 80% interval on the support is [0.5, 0.9] with mass 0.8.
  expect_equal(c(s$hdi_lower, s$hdi_upper), c(0.5, 0.9))
  expect_equal(s$hdi_mass, 0.8)
  expect_true(is.na(s$mcse_mean))
  expect_match(s$ess_type, "effective_grid_support")
  expect_true(is.na(s$gate_passed))
})

test_that("Normal-mixture marginal: pd/ROPE/HDI from the mixture CDF", {
  comps <- list(contrast = data.frame(mean = c(0, 2), sd = c(1, 1),
                                      weight = c(0.25, 0.75)))
  b <- structure(list(engine = "INLA", role = "ar1xar1",
                      posterior = list(fixed_mixture_components = comps),
                      diagnostics = list(), priors = list()),
                 class = "afs_bayes")
  s <- afs_posterior_summary(b, threshold = 0, rope = c(-0.5, 0.5))$table
  expect_equal(s$source, "grid_weighted_normal_mixture_marginal")
  expect_equal(s$mean, 1.5)
  expect_equal(s$prob_gt_threshold,
               0.25 * 0.5 + 0.75 * stats::pnorm(2), tolerance = 1e-8)
  expect_equal(s$pct_in_rope,
               0.25 * (stats::pnorm(0.5) - stats::pnorm(-0.5)) +
                 0.75 * (stats::pnorm(-1.5) - stats::pnorm(-2.5)),
               tolerance = 1e-8)
  expect_true(is.na(s$mcse_mean) && is.na(s$ess))
  # HDI no wider than the equal-tail interval, mass at nominal level.
  expect_lte(s$hdi_upper - s$hdi_lower,
             s$credible_upper - s$credible_lower + 1e-6)
  expect_equal(s$hdi_mass, 0.95)
})

test_that("INLA marginal density grid recovers the Normal HDI", {
  x <- seq(-4, 6, length.out = 2001)
  fit <- list(marginals.fixed = list(
    contrast = cbind(x = x, y = stats::dnorm(x, mean = 1, sd = 1))))
  b <- structure(list(engine = "INLA", role = "spde_matern", fit = fit,
                      posterior = list(fixed = data.frame(
                        mean = 1, sd = 1, row.names = "contrast")),
                      diagnostics = list(), priors = list()),
                 class = "afs_bayes")
  s <- afs_posterior_summary(b, threshold = 0)$table
  expect_equal(s$source, "inla_fixed_marginal_density")
  expect_equal(s$hdi_lower, 1 - 1.959964, tolerance = 0.02)
  expect_equal(s$hdi_upper, 1 + 1.959964, tolerance = 0.02)
  expect_equal(s$pd, stats::pnorm(1), tolerance = 0.005)
})

test_that("mixture components are retained by the grid mixture helper", {
  s1 <- data.frame(mean = c(0, 1), sd = c(1, 2),
                   row.names = c("a", "b"))
  s2 <- data.frame(mean = c(2, 3), sd = c(1, 2),
                   row.names = c("a", "b"))
  out <- agriFieldSpatial:::afs_bayes_mixture_fixed(list(s1, s2), c(0.25, 0.75))
  comps <- attr(out, "components")
  expect_equal(comps$a$mean, c(0, 2))
  expect_equal(comps$a$weight, c(0.25, 0.75))
})

test_that("failed gate warns in summary and errors in decision by default", {
  set.seed(45)
  b <- mk_mcmc(matrix(stats::rnorm(2000, 1, 1), ncol = 1), gate = FALSE)
  expect_warning(afs_posterior_summary(b, threshold = 0),
                 class = "AFS_W_BAYES_GATE_FAILED")
  s <- suppressWarnings(afs_posterior_summary(b, threshold = 0))$table
  expect_false(s$gate_passed)
  expect_error(afs_posterior_summary(b, threshold = 0,
                                     on_gate_failed = "error"),
               class = "AFS_E_BAYES_GATE_FAILED")
  expect_error(afs_posterior_decision(b, "x", threshold = 0),
               class = "AFS_E_BAYES_GATE_FAILED")
  d <- suppressWarnings(afs_posterior_decision(
    b, "x", threshold = 0, on_gate_failed = "warn"))
  expect_false(d$gate$gate_passed)
})

test_that("decision needs a declared loss plan; expected loss is exact", {
  set.seed(46)
  b <- mk_mcmc(matrix(stats::rnorm(40000, 1, 1), ncol = 1))
  d0 <- afs_posterior_decision(b, "x", threshold = 0)
  expect_equal(d0$prob_claim, stats::pnorm(1), tolerance = 0.01)
  expect_true(is.na(d0$recommendation))
  expect_equal(d0$decision_status, "no_decision_without_declared_loss_plan")
  # E[max(X,0)] for N(1,1) = phi(1) + Phi(1)
  expect_equal(d0$expected_exceedance_above,
               stats::dnorm(1) + stats::pnorm(1), tolerance = 0.02)
  d1 <- afs_posterior_decision(b, "x", threshold = 0,
                               loss = c(false_positive = 4,
                                        false_negative = 1))
  expect_equal(d1$prob_needed_to_act, 0.8)
  expect_equal(d1$expected_loss_act, 4 * (1 - d1$prob_claim))
  expect_equal(d1$expected_loss_do_not_act, d1$prob_claim)
  expect_equal(d1$recommendation, "act_on_claim") # 0.841 > 0.8
  d2 <- afs_posterior_decision(b, "x", threshold = 0,
                               loss = c(false_positive = 9,
                                        false_negative = 1))
  expect_equal(d2$recommendation, "do_not_act_on_claim") # 0.841 < 0.9
  expect_error(afs_posterior_decision(b, "x"),
               class = "AFS_E_ARGUMENT") # threshold never defaulted
})

test_that("prior sensitivity compares declared priors and checks data", {
  set.seed(47)
  weak <- mk_mcmc(matrix(stats::rnorm(20000, 1, 1), ncol = 1),
                  priors = list(x = "N(0, 10^2)"))
  sceptical <- mk_mcmc(matrix(stats::rnorm(20000, 0.6, 0.8), ncol = 1),
                       priors = list(x = "N(0, 0.5^2)"))
  ps <- afs_bayes_prior_sensitivity(list(weak = weak, sceptical = sceptical),
                                    threshold = 0)
  tab <- as.data.frame(ps$table)
  expect_equal(sort(unique(tab$scenario)), c("sceptical", "weak"))
  expect_equal(tab$delta_mean_vs_reference[tab$scenario == "weak"], 0)
  expect_equal(tab$delta_mean_vs_reference[tab$scenario == "sceptical"],
               -0.4, tolerance = 0.05)
  expect_true(all(nzchar(tab$priors_declared)))
  same <- mk_mcmc(matrix(stats::rnorm(2000, 1, 1), ncol = 1),
                  priors = list(x = "N(0, 10^2)"))
  expect_warning(afs_bayes_prior_sensitivity(list(a = weak, b = same),
                                             threshold = 0),
                 class = "AFS_W_BAYES_PRIOR")
  other <- sceptical; other$data_hash <- "different"
  expect_error(afs_bayes_prior_sensitivity(list(a = weak, b = other),
                                           threshold = 0),
               class = "AFS_E_DESIGN_INCONSISTENT")
})

test_that("calibration runs end to end with MCSE and declared n_sim", {
  cal <- suppressWarnings(afs_calibration(
    n_sim = 6, B = 39, seed = 11,
    truth = list(genotype_effects = c(A = 0, B = 0.4, C = 0.8, D = 1.2)),
    prior = list(mean = 0, sd = 5)))
  expect_s3_class(cal, "afs_calibration")
  expect_equal(cal$n_sim, 6L)
  expect_equal(cal$true_contrast, 1.2)
  sm <- as.data.frame(cal$summary)
  expect_true(all(c("bootstrap_percentile_coverage", "posterior_hdi_coverage",
                    "posterior_credible_coverage", "topk_accuracy",
                    "mean_frequency_true_topk",
                    "mean_frequency_false_topk", "brier_prob_gt_threshold",
                    "spearman_rank_correlation") %in% sm$metric))
  cov_rows <- sm[grepl("coverage$", sm$metric), ]
  expect_true(all(cov_rows$estimate >= 0 & cov_rows$estimate <= 1))
  expect_true(all(is.finite(sm$mcse)))
  expect_true(all(sm$n_sim == 6L))
  expect_equal(nrow(cal$replicates), 6L)
  # Prior and truth are never defaulted.
  expect_error(afs_calibration(n_sim = 2, B = 19, seed = 1,
                               truth = list(genotype_effects =
                                              c(A = 0, B = 1, C = 2))),
               class = "AFS_E_BAYES_PRIOR")
  expect_error(afs_calibration(n_sim = 2, B = 19, seed = 1,
                               prior = list(mean = 0, sd = 5)),
               class = "AFS_E_ARGUMENT")
})

test_that("calibration declares spatial misspecification in its output", {
  cal <- suppressWarnings(afs_calibration(
    n_sim = 6, B = 39, seed = 12,
    truth = list(genotype_effects = c(A = 0, B = 0.4, C = 0.8, D = 1.2),
                 sd_spatial = 1.5, rho_row = 0.7, rho_col = 0.7),
    prior = list(mean = 0, sd = 5)))
  expect_equal(cal$truth$sd_spatial, 1.5)
  sm <- as.data.frame(cal$summary)
  expect_true("undercoverage" %in% names(sm))
  expect_match(cal$declaration, "frequencies, not posterior probabilities")
})

# --- Blind-verification regressions (Fase 3, dev 1.0.0.9006) -----------------
# Attempted-denominator failure values: a failed replicate must not flatter
# the Brier score (0 = perfect) nor vanish from the failure rate, and bias
# (not a coverage) must never carry the under-coverage flag.
test_that("calibration all-fail replicates score failure, not perfection", {
  cal <- suppressWarnings(afs_calibration(
    n_sim = 4, B = 19, seed = 3,
    truth = list(genotype_effects = c(A = 0, B = 1e308, C = 1.5e308,
                                      D = 1.7e308)),
    prior = list(mean = 0, sd = 5)))
  expect_equal(cal$n_success, 0L)
  expect_equal(cal$failure_rate, 1)
  sm <- as.data.frame(cal$summary)
  get <- function(m) sm[sm$metric == m, ]
  expect_equal(get("replicate_failure_rate")$estimate, 1)
  # True contrast > threshold 0, so a failed replicate scores the Brier
  # error of a 0 probability: (0 - 1)^2 = 1, never 0.
  expect_equal(get("brier_prob_gt_threshold")$estimate, 1)
  expect_equal(get("bootstrap_percentile_coverage")$estimate, 0)
  expect_equal(get("posterior_hdi_coverage")$estimate, 0)
  expect_equal(get("topk_accuracy")$estimate, 0)
  # Bias is not a coverage: no nominal level, no under-coverage flag.
  expect_true(is.na(get("contrast_bias")$nominal))
  expect_false(get("contrast_bias")$undercoverage)
})

test_that("posterior representations refuse invalid retained distributions", {
  bad_mix <- structure(list(
    engine = "inla", role = "ar1xar1",
    posterior = list(fixed_mixture_components = list(theta =
      data.frame(mean = 0, sd = -1, weight = 1))),
    diagnostics = list(gate_passed = TRUE), priors = list(),
    data_hash = "h"), class = "afs_bayes")
  expect_error(afs_posterior_summary(bad_mix, threshold = 0),
               class = "AFS_E_POSTERIOR_SOURCE")
  bad_grid <- structure(list(
    engine = "inla", role = "ar1xar1",
    posterior = list(grid = data.frame(rho_row = c(0, 0.5),
                                       rho_col = c(0, 0),
                                       posterior_weight = c(0.5, NA))),
    diagnostics = list(gate_passed = NA), priors = list(),
    data_hash = "h"), class = "afs_bayes")
  expect_error(afs_posterior_summary(bad_grid), class = "AFS_E_POSTERIOR_SOURCE")
  set.seed(5)
  draws <- matrix(stats::rnorm(4000), ncol = 1)
  draws[1:40] <- NA
  expect_warning(afs_posterior_summary(mk_mcmc(draws), threshold = 0),
                 class = "AFS_W_BAYES_DIAGNOSTICS")
})
