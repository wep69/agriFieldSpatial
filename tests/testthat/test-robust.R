test_that("refit sensitivity is explicitly secondary", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
 m<-afs_fit_classical(yield~factor(block)+factor(genotype),x); z<-suppressWarnings(afs_robust_sensitivity(model=m,engine="refit",compare="fixed")); expect_s3_class(z,"afs_sensitivity"); expect_identical(z$role,"sensitivity")
})
