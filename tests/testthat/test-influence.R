test_that("influence and flags preserve observations", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
 m<-afs_fit_classical(yield~factor(block)+factor(genotype),x)
 inf<-afs_influence(m,method="approx"); expect_s3_class(inf,"afs_influence"); expect_equal(nrow(inf$table),nrow(x))
 fl<-suppressWarnings(afs_outlier(m,threshold=3)); expect_equal(nrow(fl),nrow(x)); expect_true(all(fl$action=="review_only"))
})
