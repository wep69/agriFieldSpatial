test_that("AR1xAR1 specification validates correlations", {
  s <- afs_ar1xar1(rho_row=.4,rho_col=.2,estimate="none")
  expect_s7_class(s,AfsModelSpec)
  expect_equal(S7::prop(s,"model_id"),"ar1xar1")
  expect_error(afs_ar1xar1(rho_row=1),class="AFS_E_ARGUMENT")
})
