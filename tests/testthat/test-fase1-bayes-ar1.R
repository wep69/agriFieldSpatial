# Fase 1 (B9/B10/B16): AR1 optimizer robustness/recovery, INLA grid posterior
# arithmetic, and real MCMC R-hat/ESS. INLA-dependent end-to-end checks skip
# with a declared reason where INLA is absent (local VM); they are meant to
# run on the PC with INLA installed.

afs_sim_ar1 <- function(nr, nc, rho_r, rho_c, sigma2, nugget, seed, ng = 10L) {
  set.seed(seed)
  z <- expand.grid(col = seq_len(nc), row = seq_len(nr))
  R <- kronecker(rho_r^abs(outer(seq_len(nr), seq_len(nr), "-")),
                 rho_c^abs(outer(seq_len(nc), seq_len(nc), "-")))
  z$genotype <- factor(sample(rep(LETTERS[seq_len(ng)], length.out = nrow(z))))
  ge <- stats::setNames(stats::rnorm(ng, 0, .5), LETTERS[seq_len(ng)])
  z$yield <- 20 + ge[as.character(z$genotype)] +
    as.numeric(t(chol(sigma2 * R)) %*% stats::rnorm(nrow(z))) +
    stats::rnorm(nrow(z), sd = sqrt(nugget))
  z$plot_id <- paste0("p", seq_len(nrow(z)))
  z$block <- factor((z$row - 1) %/% 3 + 1)
  z
}

test_that("AR1xAR1 optimizer recovers known truth on realistic grids (B16)", {
  # Verificador scenario: 12x12, rho = (0.6, 0.3) -- previously 18/18 failures.
  z <- afs_sim_ar1(12, 12, .6, .3, 1, .25, seed = 2)
  d <- afs_data(z, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  des <- afs_design(d, "custom", block = "block", genotype = "genotype",
                    fixed = c("genotype", "block"))
  m <- suppressWarnings(afs_fit_ar1xar1(yield ~ genotype + factor(block), d, des))
  expect_s3_class(m, "afs_model")
  expect_true(abs(m$rho_row) < 1 && abs(m$rho_col) < 1)
  expect_lt(abs(m$rho_row - .6), .35)
  expect_lt(abs(m$rho_col - .3), .45)
  expect_true(m$spatial_variance > 0 && m$nugget >= 0)
  # Multi-start audit and Hessian SEs are retained.
  expect_gte(m$fit$optimizer$n_starts, 2L)
  expect_true(any(m$fit$optimizer$starts$selected))
  expect_true(all(c("rho_row", "rho_col") %in% m$fit$parameter_se$parameter))
})

test_that("AR1xAR1 strong-correlation truth does not abort (B9/B16)", {
  z <- afs_sim_ar1(12, 10, .92, .2, 1.5, .4, seed = 3)
  d <- afs_data(z, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  des <- afs_design(d, "custom", block = "block", genotype = "genotype",
                    fixed = c("genotype", "block"))
  m <- suppressWarnings(afs_fit_ar1xar1(yield ~ genotype + factor(block), d, des))
  expect_gt(m$rho_row, .55)
  expect_true(is.logical(m$fit$boundary))
  expect_true(!is.null(m$fit$boundary_detail))
})

test_that("default rho grid reaches +-0.98 and quadrature weights are used (B9)", {
  g <- agriFieldSpatial:::afs_bayes_grid(list())
  expect_gte(max(g), .98)
  expect_lte(min(g), -.98)
  # Flat marginal likelihood + symmetric Fisher-z prior on the non-uniform
  # default grid must give a symmetric posterior (quadrature widths matter).
  grid <- expand.grid(rho_row = g, rho_col = g)
  grid$log_mlik <- 0
  grid$log_prior <- agriFieldSpatial:::afs_bayes_log_rho_prior(grid$rho_row, list(mean = 0, sd = .75)) +
    agriFieldSpatial:::afs_bayes_log_rho_prior(grid$rho_col, list(mean = 0, sd = .75))
  grid$status <- "ok"
  gp <- agriFieldSpatial:::afs_bayes_grid_posterior(grid)
  expect_equal(sum(gp$grid$posterior_weight), 1, tolerance = 1e-10)
  expect_equal(sum(gp$grid$rho_row * gp$grid$posterior_weight), 0, tolerance = 1e-8)
  expect_equal(sum(gp$grid$posterior_weight[gp$grid$rho_row > 0]), .5, tolerance = 1e-8)
  expect_true(all(unlist(gp$boundary_mass) < .05))
})

test_that("grid failures concentrated at high |rho| are flagged (B9)", {
  g <- c(-.95, -.5, 0, .5, .95)
  grid <- expand.grid(rho_row = g, rho_col = g)
  grid$log_mlik <- ifelse(abs(grid$rho_row) > .9, NA_real_, 0)
  grid$log_prior <- 0
  grid$status <- ifelse(abs(grid$rho_row) > .9, "failed", "ok")
  gp <- agriFieldSpatial:::afs_bayes_grid_posterior(grid)
  expect_true(gp$failures$concentrated_outer)
  expect_gt(gp$failures$failure_fraction_outer, gp$failures$failure_fraction_inner)
  expect_equal(sum(gp$grid$posterior_weight), 1, tolerance = 1e-10)
})

test_that("fixed-effect mixture over the grid recovers cell summaries (B9)", {
  mk <- function(m, s) data.frame(mean = m, sd = s, row.names = "genotypeB")
  out <- agriFieldSpatial:::afs_bayes_mixture_fixed(
    list(mk(1, .5), mk(3, .5)), weights = c(.25, .75))
  expect_equal(out$mean, 2.5, tolerance = 1e-8)
  expect_gt(out$sd, .5)
  expect_lt(out$q025, out$median)
  expect_gt(out$q975, out$median)
})

test_that("MCMC diagnostics are real: iid passes, AR(0.99) and shifted chains fail (B10)", {
  set.seed(11)
  iid <- lapply(1:4, function(i) cbind(a = stats::rnorm(2000)))
  d_iid <- agriFieldSpatial:::afs_bayes_mcmc_diagnostics(iid)
  expect_lt(d_iid$max_rhat, 1.01)
  expect_gt(d_iid$min_ess, 4000)
  expect_true(d_iid$gate_passed)
  expect_true(is.finite(d_iid$summary$mcse_mean))

  set.seed(12)
  ar <- lapply(1:4, function(i) {
    x <- numeric(2000)
    for (t in 2:2000) x[t] <- .99 * x[t - 1] + stats::rnorm(1, sd = sqrt(1 - .99^2))
    cbind(a = x)
  })
  d_ar <- agriFieldSpatial:::afs_bayes_mcmc_diagnostics(ar)
  expect_lt(d_ar$min_ess, 400)
  expect_false(d_ar$gate_passed)

  set.seed(13)
  shifted <- lapply(1:4, function(i) cbind(a = stats::rnorm(500, mean = i * 2)))
  d_sh <- agriFieldSpatial:::afs_bayes_mcmc_diagnostics(shifted)
  expect_gt(d_sh$max_rhat, 1.1)
  expect_false(d_sh$gate_passed)
})

test_that("starting values are overdispersed across chains by default (B10)", {
  prep <- agriFieldSpatial:::afs_bayes_overdispersed_starting(
    list(sigma.sq = 1, phi = .3), chains = 4)
  expect_identical(prep$mode, "overdispersed")
  sig <- vapply(prep$starting, function(z) z$sigma.sq, numeric(1))
  expect_true(all(diff(sig) > 0))
  phi <- vapply(prep$starting, function(z) z$phi, numeric(1))
  expect_true(all(phi > 0 & phi < 1))
})

test_that("Bayesian AR1xAR1 validates priors before the INLA backend check (B9)", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  expect_error(
    afs_bayes_ar1xar1(yield ~ genotype, d, prior_rho_col = c(0, .7),
                      prior_precision = c(5, .05)),
    class = "AFS_E_BAYES_PRIOR")
})

test_that("Bayesian AR1xAR1 recovers strong rho with INLA (B9, PC route)", {
  skip_if_not(requireNamespace("INLA", quietly = TRUE),
              "INLA not installed locally; run on the PC (E:) with INLA")
  skip_on_cran()
  z <- afs_sim_ar1(12, 10, .92, .2, 1.5, .4, seed = 3)
  d <- afs_data(z, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  des <- afs_design(d, "custom", block = "block", genotype = "genotype",
                    fixed = c("genotype", "block"))
  b <- suppressWarnings(afs_bayes_ar1xar1(
    yield ~ genotype + factor(block), d, des,
    prior_rho_row = c(0, .75), prior_rho_col = c(0, .75),
    prior_precision = c(5, .05)))
  sm <- b$posterior$rho_summary
  expect_gt(sm$mean[sm$parameter == "rho_row"], .55)
  expect_true(!is.null(b$posterior$fixed_summary))
  expect_true(!is.null(b$diagnostics$boundary_mass))
  expect_true(!is.null(b$priors$observation_precision))
})
