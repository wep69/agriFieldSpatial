test_that("spatial extraction refuses unsupported model engines", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  m <- afs_fit_classical(yield ~ block + genotype,d)
  expect_error(afs_spatial_trend(m),class="AFS_E_BACKEND_CAPABILITY")
  expect_error(afs_effective_dimension(m),class="AFS_E_BACKEND_CAPABILITY")
})
