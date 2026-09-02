test_that("kriging CV retains reproducible folds and correct metrics", {
  f <- make_kriging_fixture(FALSE)
  a <- suppressWarnings(afs_krige_cv(f$data,f$fit,folds="kfold",k=3,seed=260831,backend="native"))
  b <- suppressWarnings(afs_krige_cv(f$data,f$fit,folds="kfold",k=3,seed=260831,backend="native"))
  expect_s3_class(a,"afs_kriging_cv")
  expect_equal(a$predictions$fold,b$predictions$fold)
  expect_equal(sort(a$metrics$metric),sort(c("rmse","mae","bias","mspe","coverage","std_error")))
  expect_true(all(is.finite(a$predictions$prediction)))
})

test_that("spatial block CV creates spatially based folds", {
  f <- make_kriging_fixture(FALSE)
  z <- suppressWarnings(afs_krige_cv(f$data,f$fit,folds="spatial_block",k=3,seed=260831,backend="native"))
  expect_equal(length(unique(z$predictions$fold)),3)
  expect_false(z$model_refit)
})
