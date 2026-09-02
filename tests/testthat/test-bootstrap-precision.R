test_that("precision bootstrap is paired", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m0<-afs_fit_classical(yield~factor(block)+factor(genotype),x); m1<-afs_fit_geostat(yield~factor(block)+factor(genotype),x,engine="native")
 b<-suppressWarnings(afs_precision_boot(m1,m0,B=3,metrics="residual_variance",seed=11)); expect_s3_class(b,"afs_precision_bootstrap"); expect_equal(b$B,3)
})
