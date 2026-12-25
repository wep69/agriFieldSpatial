# Regressions for the blind-verification contestations B1-B7 on 1.0.0.9001
# (fase1/verificacao_cega.md) plus the PC suite errors (cokriging legal
# model, INLA rho grid, SpATS random factors).  Each test names its
# contestation so a future failure points at the original defect.

.afs_contest_wheat <- function() {
  data(afs_wheat_grid)
  afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
           block = "block", genotype = "genotype")
}

test_that("B1: afs_compare works with lme4 candidates and warns on dropped criteria", {
  skip_if_not_installed("lme4")
  x <- .afs_contest_wheat()
  d_fix <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                      fixed = c("block", "genotype"))
  d_mix <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                      fixed = "genotype", random = "block")
  m0 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x, d_fix)
  m_ml <- afs_fit_mixed(yield ~ factor(genotype), random = ~1 | block,
                        data = x, design = d_mix, engine = "lme4", REML = FALSE)
  cmp <- suppressWarnings(afs_compare(classical = m0, lme4 = m_ml,
                                      criteria = c("aicc", "bic", "sed")))
  expect_true(all(is.finite(cmp$table$aicc)))
  expect_true(all(is.finite(cmp$table$sed)))
  expect_true(all(is.finite(cmp$table$df)))
  m_reml <- afs_fit_mixed(yield ~ factor(genotype), random = ~1 | block,
                          data = x, design = d_mix, engine = "lme4", REML = TRUE)
  cmp2 <- suppressWarnings(afs_compare(classical = m0, lme4 = m_reml,
                                       criteria = c("sed", "residual_variance")))
  expect_true(all(is.finite(cmp2$table$sed)))
  # pev is undefined for fixed genotype: dropped, but never silently.
  expect_warning(
    afs_compare(classical = m0, lme4 = m_ml, criteria = c("sed", "pev")),
    "pev")
})

test_that("B2: MCMC diagnostics never approve unequal/NaN/constant/single chains", {
  diag_fn <- agriFieldSpatial:::afs_bayes_mcmc_diagnostics
  set.seed(21)
  good <- lapply(1:4, function(i) cbind(mu = stats::rnorm(1500, 2, 1),
                                        tau = stats::rnorm(1500, 10, 1)))
  d_good <- diag_fn(good)
  expect_true(d_good$gate_passed)
  expect_true(all(d_good$summary$ess_bulk <= 6000))

  unequal <- good; unequal[[1]] <- unequal[[1]][1:1200, , drop = FALSE]
  d_un <- diag_fn(unequal)
  expect_false(d_un$gate_passed)
  expect_true(length(d_un$issues) > 0L)
  expect_true(all(d_un$summary$ess_bulk <= d_un$n_draws_retained |
                    is.na(d_un$summary$ess_bulk)))

  with_nan <- good; with_nan[[2]][1:150, "mu"] <- NaN
  d_nan <- diag_fn(with_nan)
  expect_false(d_nan$gate_passed)
  expect_true(is.na(d_nan$summary$rhat[d_nan$summary$parameter == "mu"]))

  constant <- lapply(1:4, function(i) cbind(mu = rep(2, 1500)))
  d_const <- diag_fn(constant)
  expect_false(d_const$gate_passed)
  expect_true(is.na(d_const$max_rhat))
  expect_true(is.na(d_const$min_ess))

  d_one <- diag_fn(good[1])
  expect_false(d_one$gate_passed)
  expect_true(is.na(d_one$max_rhat))

  # Columns are aligned by name, not position.
  swapped <- good; swapped[[3]] <- swapped[[3]][, c("tau", "mu")]
  d_sw <- diag_fn(swapped)
  expect_equal(d_sw$summary$mean[d_sw$summary$parameter == "mu"], 2,
               tolerance = 0.1)
  expect_equal(d_sw$summary$mean[d_sw$summary$parameter == "tau"], 10,
               tolerance = 0.1)
})

test_that("B3: rank_boot with random genotype via lme4 succeeds", {
  skip_if_not_installed("lme4")
  x <- .afs_contest_wheat()
  d_rnd <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                      fixed = "block", random = "genotype")
  m <- afs_fit_mixed(yield ~ factor(block), random = ~1 | genotype,
                     data = x, design = d_rnd, engine = "lme4")
  rb <- suppressWarnings(afs_rank_boot(m, B = 19, seed = 7))
  expect_equal(rb$n_success, 19L)
  expect_true(all(is.finite(rb$summary$mean_rank)))
  expect_true(all(is.finite(rb$top_k$probability_top_k_attempted)))
})

test_that("B4: BLUE/SED work for nlme lme fits", {
  skip_if_not_installed("nlme")
  x <- .afs_contest_wheat()
  d_mix <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                      fixed = "genotype", random = "block")
  m <- afs_fit_mixed(yield ~ factor(genotype), random = ~1 | block,
                     data = x, design = d_mix, engine = "nlme")
  blue <- afs_blue(m, "genotype")
  expect_true(all(is.finite(blue$estimates$estimate)))
  expect_true(all(is.finite(blue$estimates$se)))
  sed <- afs_sed(m, "genotype", summary = "mean")
  expect_true(is.finite(sed) && sed > 0)
  # Oracle: BLUEs equal fixed effects averaged over the (absent) other
  # fixed factors, i.e. intercept + genotype contrast.
  fe <- nlme::fixed.effects(m$fit)
  expect_equal(blue$estimates$estimate[1], unname(fe[1]), tolerance = 1e-8)
})

test_that("B5: geostat nugget=FALSE counts one fewer parameter", {
  x <- .afs_contest_wheat()
  d_fix <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                      fixed = c("block", "genotype"))
  mg0 <- suppressWarnings(afs_fit_geostat(
    yield ~ factor(block) + factor(genotype), x, d_fix,
    engine = "native", nugget = FALSE, method = "ml"))
  mg1 <- suppressWarnings(afs_fit_geostat(
    yield ~ factor(block) + factor(genotype), x, d_fix,
    engine = "native", nugget = TRUE, method = "ml"))
  p <- length(mg0$fit$coefficients)
  expect_equal(agriFieldSpatial:::afs_model_df(mg0), p + 2)
  expect_equal(agriFieldSpatial:::afs_model_df(mg1), p + 3)
  expect_equal(mg0$aic, -2 * mg0$logLik + 2 * (p + 2), tolerance = 1e-8)
  expect_equal(mg0$spatial_parameters$nugget, 0)
})

test_that("B6: power coverage honours alpha and failures stay in every denominator", {
  d <- afs_simulate_design("rcbd", c("A", "B", "C", "D"), reps = 6, seed = 61)
  tr <- list(intercept = 10,
             treatment_effects = c(A = 0, B = .3, C = .6, D = .9),
             response = list(family = "gaussian", sd = 1))
  cov_at <- function(alpha) {
    z <- suppressWarnings(afs_power(d, tr, n_sim = 40, target = "prediction",
                                    alpha = alpha, seed = 62))
    z$summary$estimate[z$summary$metric == "coverage"]
  }
  expect_gt(cov_at(0.01), cov_at(0.10))

  counter <- new.env(); counter$i <- 0L
  flaky <- function(dat, design, truth, effect, alpha, target) {
    counter$i <- counter$i + 1L
    if (counter$i %% 2L == 0L) stop("analysis failed")
    list(success = TRUE, reject = TRUE, coverage = 0.95, rank_accuracy = 1)
  }
  zp <- suppressWarnings(afs_power(d, tr, analysis = flaky, n_sim = 20,
                                   target = "prediction", seed = 63))
  expect_equal(zp$summary$estimate[zp$summary$metric == "coverage"], 0.475)
  expect_equal(zp$summary$estimate[zp$summary$metric == "coverage_success"], 0.95)
  expect_equal(zp$summary$denominator[zp$summary$metric == "coverage"],
               "attempted")
  counter$i <- 0L
  zs <- suppressWarnings(afs_power(d, tr, analysis = flaky,
                                   effect = list(top_k = 1), n_sim = 20,
                                   target = "selection", seed = 63))
  expect_equal(zs$summary$estimate[zs$summary$metric == "rank_accuracy"], 0.5)
  expect_equal(zs$summary$estimate[zs$summary$metric == "rank_accuracy_success"], 1)
})

test_that("B7: data hash and bootstrap realisations are row-order invariant", {
  data(afs_wheat_grid)
  mk <- function(df) afs_data(df, "yield", "plot_id", row = "row", col = "col",
                              block = "block", genotype = "genotype")
  x <- mk(afs_wheat_grid)
  set.seed(71)
  perm <- sample(nrow(afs_wheat_grid))
  xp <- mk(afs_wheat_grid[perm, ])
  expect_identical(attr(x, "afs_hash"), attr(xp, "afs_hash"))

  m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x)
  mp <- afs_fit_classical(yield ~ factor(block) + factor(genotype), xp)
  b <- suppressWarnings(afs_bootstrap(m, method = "parametric", B = 5,
                                      seed = 72, refit = FALSE))
  bp <- suppressWarnings(afs_bootstrap(mp, method = "parametric", B = 5,
                                       seed = 72, refit = FALSE))
  resp <- sapply(b$replicates, function(z) z$response)
  resp_p <- sapply(bp$replicates, function(z) z$response)
  # Match permuted responses back to the original plot order.
  resp_p_matched <- resp_p[order(perm), , drop = FALSE]
  expect_equal(resp_p_matched, resp, tolerance = 1e-8)
  expect_identical(b$dgp$likelihood, "ML")

  # Native AR1xAR1: covariance draw must also match by plot identity.
  set.seed(4); nr <- 8; nc <- 8
  z <- expand.grid(col = 1:nc, row = 1:nr)
  z$plot_id <- paste0("p", seq_len(nrow(z)))
  z$block <- factor((z$row - 1) %/% 2 + 1)
  z$genotype <- factor(rep(LETTERS[1:8], length.out = nrow(z)))
  R <- kronecker(.7^abs(outer(1:nr, 1:nr, "-")), .3^abs(outer(1:nc, 1:nc, "-")))
  z$yield <- 10 + as.numeric(t(chol(1.2 * R)) %*% stats::rnorm(nrow(z))) +
    stats::rnorm(nrow(z), sd = sqrt(.4))
  fit_ar <- function(df) {
    za <- mk(df)
    da <- afs_design(za, "custom", block = "block", genotype = "genotype",
                     fixed = c("genotype", "block"))
    suppressWarnings(afs_fit_ar1xar1(yield ~ genotype + factor(block), za, da))
  }
  ma <- fit_ar(z)
  set.seed(10); perma <- sample(nrow(z))
  map <- fit_ar(z[perma, ])
  ba <- suppressWarnings(afs_bootstrap(ma, method = "parametric", B = 5,
                                       seed = 6, refit = FALSE))
  bap <- suppressWarnings(afs_bootstrap(map, method = "parametric", B = 5,
                                        seed = 6, refit = FALSE))
  ra <- sapply(ba$replicates, function(zz) zz$response)
  rap <- sapply(bap$replicates, function(zz) zz$response)[order(perma), ]
  expect_equal(rap, ra, tolerance = 1e-6)
})

test_that("cokriging LMC projection repairs a boundary-singular model", {
  gf <- list(model = list(
    primary = data.frame(model = c("Nug", "Exp"), psill = c(.84, 4.59),
                         range = c(0, 1.67)),
    secondary = data.frame(model = c("Nug", "Exp"), psill = c(.84, 2.90),
                           range = c(0, 1.67)),
    primary.secondary = data.frame(model = c("Nug", "Exp"),
                                   psill = c(-.84, 3.646), range = c(0, 1.67))))
  proj <- agriFieldSpatial:::afs_cokrige_project_lmc(gf)
  expect_true(proj$projected)
  for (i in 1:2) {
    M <- matrix(c(proj$gf$model$primary$psill[i],
                  proj$gf$model$primary.secondary$psill[i],
                  proj$gf$model$primary.secondary$psill[i],
                  proj$gf$model$secondary$psill[i]), nrow = 2)
    expect_true(min(eigen(M, symmetric = TRUE, only.values = TRUE)$values) > 0)
  }
})

test_that("minors: n_lags honoured, quantile MCSE NA under point mass, definitions present", {
  g <- expand.grid(row = 1:6, col = 1:6)
  g$plot_id <- paste0("p", seq_len(nrow(g)))
  set.seed(81); g$yield <- stats::rnorm(nrow(g))
  x <- afs_data(g, "yield", "plot_id", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "yield", n_lags = 8))
  expect_equal(v$width, v$cutoff / 8, tolerance = 1e-12)
  expect_equal(v$n_lags, 8L)

  atom <- c(rep(13.397, 30), stats::rnorm(20, 10, 2))
  expect_true(is.na(agriFieldSpatial:::afs_boot_quantile_mcse(atom, 0.975)))

  xw <- .afs_contest_wheat()
  d_fix <- afs_design(xw, "rcbd", block = "block", genotype = "genotype",
                      fixed = c("block", "genotype"))
  m0 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), xw, d_fix)
  pg <- afs_precision_gain(m0, m0, metrics = c("sed", "pev", "cv_rmse"))
  expect_true(all(!is.na(pg$table$definition)))
})
