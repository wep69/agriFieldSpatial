test_that("capability registry has stable required columns", {
  x <- afs_capabilities(refresh=TRUE,details=TRUE)
  req <- c("feature","scientific_family","backend","R_or_Python_package","minimum_version_policy","installed","installed_version","validation_tier")
  expect_true(all(req %in% names(x)))
  expect_true(all(c("data_contract","spats_pspline","python_gstools") %in% x$feature))
})

test_that("doctor never requires optional packages for core", {
  x <- afs_doctor(verbose=FALSE)
  expect_s3_class(x,"afs_doctor")
  expect_true(all(x$results$status=="READY"))
})

test_that("future backend availability is distinct from feature implementation", {
  x <- afs_capabilities(refresh = TRUE, details = TRUE)
  expect_true(all(c("feature_implemented", "backend_available", "ready") %in% names(x)))
  core <- x[x$feature == "data_contract", ]
  expect_true(core$feature_implemented)
  expect_true(core$backend_available)
  expect_true(core$ready)
  # spats_pspline is implemented since 0.5.0; when SpATS is installed it is ready
  future <- x[x$feature == "spats_pspline", ]
  expect_true(future$feature_implemented)
  # python_gstools remains a future tier-3 feature, not implemented in 1.0.0
  py <- x[x$feature == "python_gstools", ]
  expect_false(py$feature_implemented)
  expect_false(py$ready)
})
