# Fase 1 (nucleo) regression tests: blockers B11-B15 + verificador/estrutura.

wheat_models <- function() {
  data(afs_wheat_grid)
  x <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  d <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                  fixed = c("block", "genotype"))
  list(x = x, d = d,
       m0 = afs_fit_classical(yield ~ factor(block) + factor(genotype), x, d))
}

test_that("documented mixed baseline is a random intercept, not a random slope", {
  skip_if_not_installed("lme4")
  d <- data.frame(plot = 1:12, block = rep(1:3, each = 4), row = rep(1:3, each = 4),
                  col = rep(1:4, 3), trt = rep(letters[1:4], 3),
                  y = c(4,5,6,7, 5,6,7,8, 4.5,5.5,6.5,7.5))
  x <- afs_data(d, "y", "plot", row = "row", col = "col", block = "block", treatment = "trt")
  des <- afs_design(x, "rcbd", block = "block", treatment = "trt",
                    fixed = "treatment", random = "block")
  m <- suppressWarnings(afs_fit_mixed(y ~ trt, ~ 1 | block, x, des, engine = "lme4"))
  expect_s3_class(m, "afs_model")
  expect_identical(names(lme4::ranef(m$fit)), "block")
  expect_equal(ncol(lme4::ranef(m$fit)$block), 1L)
})

test_that("BLUE and SED work on teaching data and native geostatistical model", {
  w <- wheat_models()
  blue0 <- afs_blue(w$m0, "genotype")
  expect_equal(nrow(blue0$estimates), length(unique(afs_wheat_grid$genotype)))
  expect_true(all(is.finite(blue0$estimates$se)))
  expect_true(is.finite(afs_sed(w$m0, "genotype", summary = "mean")))
  mg <- suppressWarnings(afs_fit_geostat(yield ~ factor(block) + factor(genotype),
                                         w$x, w$d, engine = "native"))
  blueg <- afs_blue(mg, "genotype")
  expect_equal(blueg$estimates$level, blue0$estimates$level)
  expect_true(all(is.finite(blueg$estimates$estimate)))
  expect_true(is.finite(afs_sed(mg, "genotype", summary = "mean")))
  # BLUE transform is coherent across estimate/SE/interval.
  bt <- afs_blue(w$m0, "genotype", transform = log)
  expect_equal(bt$estimates$estimate, log(blue0$estimates$estimate), tolerance = 1e-10)
  expect_equal(bt$estimates$lower, log(blue0$estimates$lower), tolerance = 1e-10)
  expect_lt(bt$estimates$se[1], blue0$estimates$se[1])
})

test_that("compare never compares ML against REML and counts full df", {
  w <- wheat_models()
  mg_reml <- suppressWarnings(afs_fit_geostat(yield ~ factor(block) + factor(genotype),
                                              w$x, w$d, engine = "native", method = "reml"))
  cmp <- suppressWarnings(afs_compare(classical = w$m0, geostat = mg_reml,
                                      criteria = c("aicc", "residual_variance", "sed")))
  expect_true(all(is.na(cmp$table$aicc)))
  expect_true(all(is.finite(cmp$table$residual_variance)))
  # residual_variance is conditional (nugget), marginal reported separately.
  expect_equal(cmp$table$residual_variance[2], mg_reml$spatial_parameters$nugget)
  expect_gt(cmp$table$marginal_variance[2], cmp$table$residual_variance[2])
  # df includes covariance parameters (35 fixed coefs + 3 covariance).
  expect_equal(cmp$table$df[2], 38)
  mg_ml <- suppressWarnings(afs_fit_geostat(yield ~ factor(block) + factor(genotype),
                                            w$x, w$d, engine = "native", method = "ml"))
  cmp_ml <- suppressWarnings(afs_compare(classical = w$m0, geostat = mg_ml,
                                         criteria = c("aicc", "bic")))
  expect_true(all(is.finite(cmp_ml$table$aicc)))
  # Different data are refused.
  x2 <- afs_data(transform(afs_wheat_grid, yield = yield + 100), "yield", "plot_id",
                 row = "row", col = "col", block = "block", genotype = "genotype")
  m2 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x2, NULL)
  expect_error(afs_compare(a = w$m0, b = m2), class = "AFS_E_MODEL_COMPARISON")
  expect_error(afs_precision_gain(m2, w$m0, metrics = "residual_variance"),
               class = "AFS_E_MODEL_COMPARISON")
})

test_that("precision gain uses the single conditional residual-variance definition", {
  w <- wheat_models()
  mg <- suppressWarnings(afs_fit_geostat(yield ~ factor(block) + factor(genotype),
                                         w$x, w$d, engine = "native"))
  pg <- afs_precision_gain(mg, w$m0, metrics = c("residual_variance", "sed"))
  expect_true(all(is.finite(pg$table$gain_percent)))
  expect_gt(pg$table$gain_percent[1], -100)  # not the old -5050% artefact
  expect_error(afs_precision_gain(mg, w$m0, metrics = "sed", by = "genotype"),
               class = "AFS_E_ARGUMENT")
})

test_that("BLUP location averages fixed blocks; reliability is conditional", {
  skip_if_not_installed("lme4")
  data(afs_wheat_grid)
  x <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  dr <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                   fixed = "block", random = "genotype")
  mr <- suppressWarnings(afs_fit_mixed(yield ~ factor(block), random = ~ 1 | genotype,
                                       data = x, design = dr, engine = "lme4"))
  bl <- afs_blup(mr, "genotype")
  expect_true(all(c("pev", "pev_conditional", "reliability") %in% names(bl$estimates)))
  expect_true(all(bl$estimates$pev_conditional <= bl$estimates$pev + 1e-8))
  hc <- afs_heritability(mr, "genotype", method = "cullis")$estimate
  hr <- afs_heritability(mr, "genotype", method = "reliability")$estimate
  expect_true(is.finite(hc) && is.finite(hr))
  expect_lt(abs(hc - hr), 0.05)
})

test_that("native block kriging example runs and hull boundary is inside", {
  w <- wheat_models()
  v <- afs_variogram(w$m0, n_lags = 8)
  vf <- suppressWarnings(afs_variogram_fit(v, family = "exponential", backend = "native"))
  kb <- afs_krige_block(w$m0, vf, data.frame(row = 6, col = 9, width = 1, height = 1),
                        discretization = 3, backend = "native")
  expect_true(is.finite(kb$predictions$prediction[1]))
  expect_gte(kb$predictions$variance[1], 0)
  corner <- suppressWarnings(afs_krige(w$m0, vf, data.frame(row = 1, col = 1), backend = "native"))
  expect_true(corner$predictions$inside_observed_hull[1])
  # Kriging against a different data state is refused.
  x2 <- afs_data(transform(afs_wheat_grid, yield = yield + 1000), "yield", "plot_id",
                 row = "row", col = "col", block = "block", genotype = "genotype")
  expect_error(afs_krige(x2, vf, data.frame(row = 2, col = 2), backend = "native"),
               class = "AFS_E_DESIGN_INCONSISTENT")
})

test_that("regression kriging variance includes mean uncertainty", {
  w <- wheat_models()
  nd <- transform(as.data.frame(w$x[1:3, ]), row = row + 0.2, col = col + 0.2)
  rk <- suppressWarnings(afs_regression_krige(
    yield ~ factor(block) + factor(genotype), w$x, newdata = nd,
    residual_model = "exponential", backend = "native"))
  expect_equal(rk$predictions$prediction,
               rk$predictions$mean_prediction + rk$predictions$spatial_prediction,
               tolerance = 1e-12)
  expect_true("spatial_variance" %in% names(rk$predictions))
  expect_true(all(is.finite(rk$predictions$variance)))
})

test_that("power tests the declared contrast, not the omnibus F", {
  d <- afs_simulate_design("rcbd", c("A", "B", "C", "D"), reps = 6, seed = 1)
  # Contrast A-D exactly null while B/C differ strongly: omnibus power ~1,
  # contrast rejection must stay near alpha.
  tr <- list(intercept = 10, treatment_effects = c(A = 0, B = 2, C = -2, D = 0),
             response = list(family = "gaussian", sd = 1))
  pw <- afs_power(d, tr, effect = c("A", "D"), n_sim = 200, target = "test", seed = 2)
  est <- pw$summary$estimate[pw$summary$metric == "power_or_type1"]
  expect_lt(est, 0.15)
  expect_true(all(is.finite(pw$replicates$se)))
  expect_lt(abs(mean(pw$replicates$estimate)), 0.2)
})

test_that("variogram WLS is bounded and periodic is not kriging-admissible", {
  w <- wheat_models()
  v <- afs_variogram(w$m0, n_lags = 8)
  vf <- suppressWarnings(afs_variogram_fit(v, family = "exponential", method = "wls",
                                           backend = "native",
                                           anisotropy = list(angle = 0, ratio = 4)))
  expect_true(is.finite(vf$parameters$psill) && vf$parameters$psill < 1e4)
  expect_true(is.finite(vf$parameters$range) && vf$parameters$range > 1e-6)
  kri <- afs_variogram_candidates(target = "kriging", families = c("exponential", "periodic"),
                                  tier_max = 3, include_expert = TRUE)
  expect_false("periodic" %in% names(kri))
})

test_that("workflow with fixed genotype fits classical baseline and compares", {
  data(afs_maize_rcbd)
  w <- afs_workflow(afs_maize_rcbd, "yield", spatial = "none", compare = FALSE,
                    plot_id = "plot_id", row = "row", col = "col", block = "block",
                    treatment = "nitrogen", seed = 80)
  expect_s3_class(w, "afs_workflow")
  expect_identical(w$baseline$engine, "classical")
  expect_equal(w$selected_or_equivalent, "baseline")
})
