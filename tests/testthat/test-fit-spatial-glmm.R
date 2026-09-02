test_that("spatial GLMM requires explicit supported family and design", {
  z <- expand.grid(row=1:4,col=1:4); z$plot_id <- paste0("p",1:16); z$block <- factor(z$row); z$trt <- factor(rep(c("A","B"),8)); z$count <- rep(c(1,2,3,4),4)
  d <- afs_data(z,"count","plot_id",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(d,"custom",block="block",treatment="trt",fixed="treatment",random="block")
  if (!requireNamespace("glmmTMB",quietly=TRUE)) {
    expect_error(afs_fit_spatial_glmm(count ~ trt,d,des,family="poisson",spatial="exp"),class="AFS_E_BACKEND_MISSING")
  } else {
    m <- afs_fit_spatial_glmm(count ~ trt,d,des,family="poisson",spatial="exp",engine="glmmTMB")
    expect_s3_class(m,"afs_model")
    expect_equal(m$engine,"glmmTMB")
  }
})
