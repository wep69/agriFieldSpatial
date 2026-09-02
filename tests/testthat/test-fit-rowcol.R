test_that("row-column model preserves design randomization", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  des <- afs_design(d,"rcbd",block="block",genotype="genotype",fixed="genotype",random="block")
  if (!requireNamespace("lme4", quietly=TRUE) && !requireNamespace("sommer", quietly=TRUE)) skip("row-column backend not installed")
  m <- afs_fit_rowcol(yield ~ genotype,d,des,row="row",col="col",row_effect="random",col_effect="random",engine="auto")
  expect_s3_class(m,"afs_model")
  expect_equal(m$spatial_structure,"row_column")
  expect_true(m$engine %in% c("lme4","sommer"))
})

test_that("row-column requires an explicit design", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  expect_error(afs_fit_rowcol(yield ~ genotype,d,design=NULL),class="AFS_E_DESIGN_UNDEFINED")
})
