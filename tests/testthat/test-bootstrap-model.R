test_that("model bootstrap simulates under each candidate, never list order", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m0<-afs_fit_classical(yield~factor(block)+factor(genotype),x); m1<-afs_fit_geostat(yield~factor(block)+factor(genotype),x,engine="native",method="ml")
 b<-suppressWarnings(afs_model_boot(list(classical=m0,geostat=m1),B=3,seed=10,compare=FALSE))
 expect_s3_class(b,"afs_model_bootstrap"); expect_equal(sort(b$candidates),sort(c("classical","geostat")))
 expect_equal(b$B_total,6); expect_true(all(b$frequencies$attempted==3))
 expect_equal(sort(unique(b$frequencies$dgp)),c("classical","geostat"))
 expect_true(all(c("selection_mcse","selection_frequency_attempted") %in% names(b$frequencies)))
})
