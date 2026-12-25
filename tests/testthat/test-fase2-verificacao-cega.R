# Regression tests from the blind visual verification of Fase 2 (9003 -> 9004).
test_that("long subtitles/captions wrap instead of clipping", {
  g <- structure(list(estimates = tibble::tibble(level = c("A", "B"),
      estimate = c(5, 6), se = c(.2, .3), lower = c(4.6, 5.4), upper = c(5.4, 6.6)),
      term = "genotype", type = "BLUE", engine = "classical", level = 0.95),
      class = "afs_genetic")
  p <- autoplot(g)
  expect_true(grepl("\n", p$labels$caption, fixed = TRUE))
  # zero reference must not compress response-scale BLUE means
  built <- ggplot2::ggplot_build(p)
  expect_gt(built$layout$panel_params[[1]]$x.range[1], 0)
})

test_that("directional variogram facets are in numeric order and y starts at 0", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d)
  v <- afs_variogram(m, n_lags = 6, directional = TRUE)
  p <- autoplot(v)
  expect_identical(levels(p$data$direction_label),
                   paste0(sort(unique(v$empirical$direction)), " degrees"))
  built <- ggplot2::ggplot_build(p)
  expect_lte(built$layout$panel_params[[1]]$y.range[1], 0.01)
})

test_that("units accept named vector and coordinate aliases", {
  df <- data.frame(plot_id = paste0("P", 1:6), row = rep(1:2, each = 3),
                   col = rep(1:3, 2), x = rep(0:2, 2) * 1.5, y = rep(0:1, each = 3) * 3,
                   trt = rep(c("A", "B", "C"), 2), yield = c(5, 6, 7, 6, 7, 8))
  d <- afs_data(df, "yield", "plot_id", row = "row", col = "col", x = "x", y = "y",
                treatment = "trt", units = c(response = "Mg ha-1", coordinates = "m"))
  expect_identical(attr(d, "afs_units")$coordinate_units, "m")
  expect_identical(attr(attr(d, "afs_field"), "coordinate_units"), "m")
})

test_that("Bayes glance gate is NA when not evaluated", {
  x <- structure(list(engine = "INLA", role = "bayes_ar1xar1",
                      diagnostics = list(max_rhat = NA_real_, min_ess = NA_real_,
                                         gate_passed = NA)),
                 class = "afs_bayes")
  expect_true(is.na(glance(x)$gate_passed))
})

test_that("power plot facets metrics on their own scales", {
  d <- afs_simulate_design("rcbd", c("A", "B"), reps = 4, seed = 1)
  pw <- afs_power(d, list(intercept = 10, treatment_effects = c(A = 0, B = .8),
                          response = list(family = "gaussian", sd = 1)),
                  effect = c("A", "B"), n_sim = 20, target = "test", seed = 2)
  p <- autoplot(pw)
  expect_true(inherits(p$facet, "FacetWrap"))
})
