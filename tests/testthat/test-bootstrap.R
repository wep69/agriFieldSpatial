test_that("bootstrap seeds and failures are explicit", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m<-afs_fit_classical(yield~factor(block)+factor(genotype),x)
 b1<-afs_bootstrap(m,B=3,seed=8,refit=FALSE); b2<-afs_bootstrap(m,B=3,seed=8,refit=FALSE); expect_s3_class(b1,"afs_bootstrap"); expect_equal(b1$seeds,b2$seeds); expect_equal(nrow(b1$status),3)
})
