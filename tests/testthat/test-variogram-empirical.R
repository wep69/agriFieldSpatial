test_that("variogram cloud preserves exact pair identities and semivariances", {
  d <- data.frame(plot = paste0("P", 1:4), row = c(1,1,2,2), col = c(1,2,1,2), y = c(0,1,1,2))
  x <- afs_data(d, "y", "plot", row = "row", col = "col")
  cl <- suppressWarnings(afs_variogram_cloud(x, variable = "y", backend = "native"))
  expect_s3_class(cl, "afs_variogram")
  expect_equal(nrow(cl$pairs), 6)
  expect_equal(sort(cl$pairs$semivariance), sort(c(0.5,0.5,0.5,0.5,0,2)))
  expect_false(cl$sampled)
  expect_true(cl$formal_fit_allowed)
})

test_that("Matheron lag bins are numerically correct on a 2x2 fixture", {
  d <- data.frame(plot = paste0("P", 1:4), row = c(1,1,2,2), col = c(1,2,1,2), y = c(0,1,1,2))
  x <- afs_data(d, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 1.5, width = 0.6, estimator = "matheron", backend = "native"))
  expect_s3_class(v, "afs_variogram")
  expect_equal(v$type, "omnidirectional")
  expect_equal(v$empirical$np, c(4,2))
  expect_equal(v$empirical$gamma, c(0.5,1.0), tolerance = 1e-12)
})

test_that("directional variograms keep direction support explicit", {
  d <- data.frame(plot = paste0("P", 1:9), row = rep(1:3, each = 3), col = rep(1:3, 3), y = 1:9)
  x <- afs_data(d, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram_directional(x, variable = "y", alpha = c(0,90), tol.hor = 20, cutoff = 3, width = 1))
  expect_s3_class(v, "afs_variogram")
  expect_true(all(c(0,90) %in% v$direction_support$direction))
  expect_true(all(v$direction_support$pairs > 0))
})

test_that("sampled clouds are deterministic and cannot be fitted", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
  c1 <- suppressWarnings(afs_variogram_cloud(d, variable = "yield", max_pairs = 40, sample_pairs = TRUE, seed = 44, backend = "native"))
  c2 <- suppressWarnings(afs_variogram_cloud(d, variable = "yield", max_pairs = 40, sample_pairs = TRUE, seed = 44, backend = "native"))
  expect_identical(c1$empirical, c2$empirical)
  expect_false(c1$formal_fit_allowed)
  expect_error(afs_variogram_fit(c1, family = "exponential"), class = "AFS_E_VARIOGRAM_INVALID")
})

test_that("Cressie-Hawkins bin estimator matches the finite-sample formula", {
  diff <- c(1, 1, 2, 0)
  n <- length(diff)
  expected <- 0.5 * mean(sqrt(abs(diff)))^4 / (0.457 + 0.494 / n + 0.045 / n^2)
  expect_equal(agriFieldSpatial:::afs_vgm_estimate_bin(diff, "cressie"), expected, tolerance = 1e-14)
})

test_that("incomplete coordinates are removed pairwise without changing plot identity", {
  d <- data.frame(plot = paste0("P", 1:5), row = c(1,1,2,2,NA), col = c(1,2,1,2,3), y = c(0,1,1,2,3))
  x <- afs_data(d, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 1.5, width = 0.6, backend = "native"))
  expect_equal(length(v$plot_id), 4)
  expect_false("P5" %in% v$plot_id)
  expect_equal(nrow(v$pairs), 6)
})

test_that("Cressie-Hawkins and modulus recover known gamma under Gaussian differences", {
  set.seed(20261225)
  diff <- stats::rnorm(200000, 0, sqrt(2 * 2))  # gamma = 2
  expect_equal(agriFieldSpatial:::afs_vgm_estimate_bin(diff, "matheron"), 2, tolerance = 0.03)
  expect_equal(agriFieldSpatial:::afs_vgm_estimate_bin(diff, "cressie"), 2, tolerance = 0.03)
  expect_equal(agriFieldSpatial:::afs_vgm_estimate_bin(diff, "modulus"), 2, tolerance = 0.03)
  expect_equal(agriFieldSpatial:::afs_vgm_gamma(0, "exponential", nugget = 0.2, psill = 1, range = 3), 0)
})
