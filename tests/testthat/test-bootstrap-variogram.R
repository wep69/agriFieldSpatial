test_that("variogram bootstrap keeps attempted denominator, bounds and boundary flags", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m<-afs_fit_classical(yield~factor(block)+factor(genotype),x)
 v<-afs_variogram(m,n_lags=6); f<-afs_variogram_fit(v,family="exponential"); b<-suppressWarnings(afs_variogram_boot(f,B=3,seed=9))
 expect_equal(b$B,3); expect_true(all(b$selection_frequency$attempted==3))
 expect_true("boundary" %in% names(b$draws)); expect_false(is.null(b$bounds$exponential$range))
 expect_true(all(b$draws$range <= b$bounds$exponential$range[2] * (1 + 1e-6), na.rm=TRUE))
 expect_true(grepl("baseline-refit", b$pipeline))
})
