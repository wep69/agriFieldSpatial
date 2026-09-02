test_that("spatial residual bundle uses model residuals", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
 m<-afs_fit_classical(yield~factor(block)+factor(genotype),x); z<-afs_spatial_residuals(m,diagnostics=c("moran","rowcol")); expect_s3_class(z,"afs_spatial_residuals")
})
