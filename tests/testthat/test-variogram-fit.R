test_that("native WLS fit returns positive admissible parameters", {
  g <- expand.grid(row = 1:5, col = 1:6)
  g$plot <- seq_len(nrow(g))
  g$y <- sin(g$col / 2) + cos(g$row / 3) + 0.05 * g$row
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 5, width = 0.75, backend = "native"))
  f <- afs_variogram_fit(v, family = "exponential", method = "wls", backend = "native")
  expect_s3_class(f, "afs_vgm_fit")
  expect_true(f$status %in% c("ok", "unstable"))
  expect_gt(f$parameters$nugget, 0)
  expect_gt(f$parameters$psill, 0)
  expect_gt(f$parameters$range, 0)
  expect_true(is.finite(f$metrics$weighted_sse))
})

test_that("native ML and REML retain likelihood criteria separately", {
  g <- expand.grid(row = 1:5, col = 1:5)
  g$plot <- seq_len(nrow(g))
  g$y <- sin(g$col / 2) + cos(g$row / 3)
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 4.5, width = 0.75, backend = "native"))
  ml <- afs_variogram_fit(v, family = "gaussian", method = "ml", backend = "native")
  re <- afs_variogram_fit(v, family = "gaussian", method = "reml", backend = "native")
  expect_true(is.finite(ml$metrics$logLik))
  expect_true(is.finite(re$metrics$logLik))
  expect_equal(ml$method, "ml")
  expect_equal(re$method, "reml")
})

test_that("multiple candidates retain failures rather than disappearing", {
  g <- expand.grid(row = 1:4, col = 1:5)
  g$plot <- seq_len(nrow(g)); g$y <- sin(g$col) + cos(g$row)
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 4, width = 0.75, backend = "native"))
  cands <- afs_variogram_candidates(v, families = c("exponential", "spherical"))
  fits <- afs_variogram_fit(v, candidates = cands, method = "wls", backend = "native")
  expect_s3_class(fits, "afs_vgm_fit_list")
  expect_length(fits, 2)
  expect_true(all(vapply(fits, inherits, logical(1), what = "afs_vgm_fit")))
})

test_that("native bounds constrain fitted parameters on the natural scale", {
  g <- expand.grid(row = 1:5, col = 1:6)
  g$plot <- seq_len(nrow(g))
  g$y <- sin(g$col / 2) + cos(g$row / 3) + 0.05 * g$row
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 5, width = 0.75, backend = "native"))
  f <- suppressWarnings(afs_variogram_fit(
    v, family = "exponential", method = "wls", backend = "native",
    bounds = list(nugget = c(1e-8, 0.25), psill = c(1e-6, 10), range = c(0.25, 20))
  ))
  expect_gte(f$parameters$nugget, 1e-8 * (1 - 1e-8))
  expect_lte(f$parameters$nugget, 0.25 * (1 + 1e-8))
  expect_gte(f$parameters$psill, 1e-6 * (1 - 1e-8))
  expect_lte(f$parameters$psill, 10 * (1 + 1e-8))
  expect_gte(f$parameters$range, 0.25 * (1 - 1e-8))
  expect_lte(f$parameters$range, 20 * (1 + 1e-8))
  expect_true(isTRUE(f$backend_diagnostics$transformed_bounds))
})

test_that("invalid native bounds fail before optimization", {
  g <- expand.grid(row = 1:4, col = 1:4)
  g$plot <- seq_len(nrow(g)); g$y <- sin(g$col) + cos(g$row)
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 4, width = 0.75))
  f <- afs_variogram_fit(v, family = "exponential", bounds = list(range = c(5, 1)), backend = "native")
  expect_equal(f$status, "failed")
  expect_match(f$backend_diagnostics$error, "lower <= upper", fixed = TRUE)
})
