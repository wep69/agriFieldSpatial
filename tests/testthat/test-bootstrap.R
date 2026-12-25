test_that("bootstrap seeds, failures and small-B warning are explicit", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m<-afs_fit_classical(yield~factor(block)+factor(genotype),x)
 expect_warning(afs_bootstrap(m,B=3,seed=8,refit=FALSE), "AFS_W_BOOTSTRAP_SMALL_B")
 b1<-suppressWarnings(afs_bootstrap(m,B=3,seed=8,refit=FALSE)); b2<-suppressWarnings(afs_bootstrap(m,B=3,seed=8,refit=FALSE))
 expect_s3_class(b1,"afs_bootstrap"); expect_equal(b1$seeds,b2$seeds); expect_equal(nrow(b1$status),3)
 expect_equal(b1$n_attempted,3); expect_true(is.finite(b1$failure_rate_mcse)); expect_true(nzchar(b1$semantics))
})
