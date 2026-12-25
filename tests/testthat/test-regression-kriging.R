test_that("regression kriging combines mean and spatial components exactly", {
  z <- data.frame(plot_id=paste0("P",1:12), row=rep(1:3,each=4), col=rep(1:4,3))
  z$elev <- z$row + 0.5*z$col
  z$yield <- 10 + 2*z$elev + c(-.4,.2,.1,-.2,.3,-.1,.2,-.3,.2,-.2,.1,.1)
  d <- afs_data(z,"yield","plot_id",row="row",col="col")
  lm0 <- afs_fit_classical(yield ~ elev,d)
  v <- afs_variogram(lm0,cutoff=3.5,width=0.75)
  vf <- afs_variogram_fit(v,family="exponential",backend="native")
  nd <- data.frame(row=c(1.5,2.5),col=c(2.5,3.5),elev=c(2.75,4.25))
  rk <- suppressWarnings(afs_regression_krige(yield ~ elev,d,model=vf,newdata=nd,backend="native"))
  expect_equal(rk$predictions$prediction, rk$predictions$mean_prediction + rk$predictions$spatial_prediction, tolerance=1e-12)
  expect_equal(rk$type,"regression")
})
