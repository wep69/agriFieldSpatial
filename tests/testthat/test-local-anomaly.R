test_that("local anomaly preserves edge support", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
 a<-suppressWarnings(afs_local_anomaly(x,statistic="neighbor_z")); expect_s3_class(a,"afs_local_anomaly"); expect_equal(nrow(a),nrow(x)); expect_true(any(a$edge))
})
