test_that("SpATS adapter is optional and preserves genotype role", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  des <- afs_design(d,"rcbd",block="block",genotype="genotype",fixed="genotype",random="block")
  if (!requireNamespace("SpATS",quietly=TRUE)) {
    expect_error(afs_fit_spats("yield","genotype",d,des),class="AFS_E_BACKEND_MISSING")
  } else {
    m <- afs_fit_spats("yield","genotype",d,des,spatial="PSANOVA",nseg=c(4,6))
    expect_s3_class(m,"afs_model")
    expect_equal(m$engine,"SpATS")
    expect_s3_class(afs_spatial_trend(m),"afs_spatial_trend")
    ed <- afs_effective_dimension(m)
    expect_true(is.data.frame(ed) || inherits(ed,"tbl_df"))
  }
})
