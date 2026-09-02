test_that("candidate registry filters intrinsic models from kriging", {
  fit <- afs_variogram_candidates(target = "fit", families = c("exponential", "power"), tier_max = 3, include_expert = TRUE)
  kri <- afs_variogram_candidates(target = "kriging", families = c("exponential", "power"), tier_max = 3, include_expert = TRUE)
  expect_true("power" %in% names(fit))
  expect_false("power" %in% names(kri))
  expect_true("exponential" %in% names(kri))
})

test_that("recommended candidates are conservative Tier 1 families", {
  z <- afs_variogram_candidates()
  expect_true(all(names(z) %in% c("exponential", "spherical", "gaussian", "matern", "stable")))
  expect_true(all(vapply(z, function(s) S7::prop(s, "kriging_admissibility")$covariance_valid, logical(1))))
})

test_that("nested model retains named structured components", {
  z <- afs_variogram_nested(components = c("exponential", "spherical"), nugget = TRUE)
  expect_true(S7::S7_inherits(z, AfsVariogramSpec))
  expect_equal(S7::prop(z, "family"), "nested")
  expect_length(S7::prop(z, "nested_components"), 2)
  expect_equal(S7::prop(z, "nugget_policy"), "estimate")
})
