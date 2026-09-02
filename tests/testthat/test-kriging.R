test_that("native ordinary kriging returns finite prediction and nonnegative variance", {
  f <- make_kriging_fixture(FALSE)
  k <- suppressWarnings(afs_krige(f$data, f$fit, data.frame(row=2.5,col=2.5), backend="native"))
  expect_s3_class(k,"afs_kriging")
  expect_true(is.finite(k$predictions$prediction[1]))
  expect_gte(k$predictions$variance[1],0)
})

test_that("simple kriging requires known beta", {
  f <- make_kriging_fixture(FALSE)
  expect_error(afs_krige(f$data,f$fit,data.frame(row=2,col=2),type="simple",backend="native"), class="AFS_E_ARGUMENT")
})

test_that("raw experimental response kriging is guarded", {
  f <- make_kriging_fixture(TRUE)
  expect_error(afs_krige(f$data,f$fit,data.frame(row=2,col=2),backend="native"), class="AFS_E_KRIGING_TARGET")
  expect_warning(afs_krige(f$data,f$fit,data.frame(row=2,col=2),allow_response_kriging=TRUE,backend="native"), class="AFS_W_RAW_SPATIAL_TARGET", fixed=FALSE)
})

test_that("surface prediction respects field mask", {
  f <- make_kriging_fixture(FALSE)
  s <- suppressWarnings(afs_krige_surface(f$data,f$fit,resolution=0.5,backend="native"))
  expect_s3_class(s,"afs_kriging")
  expect_true(all(s$predictions$inside_observed_hull))
})

test_that("native block kriging returns block-support uncertainty", {
  f <- make_kriging_fixture(FALSE)
  b <- data.frame(row=2,col=2,width=1,height=1)
  z <- suppressWarnings(afs_krige_block(f$data,f$fit,b,discretization=3,backend="native"))
  expect_equal(z$support,"block")
  expect_gte(z$predictions$variance[1],0)
})
