test_that("one-dimensional AR1 rejects irregular spacing", {
  z <- data.frame(plot_id=paste0("p",1:8),row=c(1,2,4,5,1,2,4,5),col=rep(1:2,each=4),trt=rep(c("A","B"),4),y=1:8)
  d <- afs_data(z,"y","plot_id",row="row",col="col",treatment="trt")
  expect_error(afs_fit_ar1(y ~ trt,d,axis="row",engine="nlme"),class="AFS_E_AR1_GRID")
})

test_that("nlme AR1 estimates a valid correlation", {
  skip_if_not_installed("nlme")
  z <- expand.grid(row=1:8,col=1:3); z$plot_id <- paste0("p",seq_len(nrow(z))); z$trt <- factor(rep(letters[1:3],each=8)); z$y <- 10 + as.numeric(z$trt) + sin(z$row/2)
  d <- afs_data(z,"y","plot_id",row="row",col="col",treatment="trt")
  m <- afs_fit_ar1(y ~ trt,d,axis="row",group="col",engine="nlme")
  expect_s3_class(m,"afs_model")
  expect_true(is.finite(m$rho) && abs(m$rho) < 1)
})

test_that("glmmTMB AR1 does not pretend to honor a fixed rho", {
  skip_if_not_installed("glmmTMB")
  z <- expand.grid(row=1:5,col=1:2); z$plot_id <- paste0("p",seq_len(nrow(z))); z$trt <- factor(rep(c("A","B"),5)); z$y <- rnorm(nrow(z))
  d <- afs_data(z,"y","plot_id",row="row",col="col",treatment="trt")
  expect_error(afs_fit_ar1(y ~ trt,d,axis="row",group="col",rho=.4,estimate_rho=FALSE,engine="glmmTMB"), class="AFS_E_BACKEND_CAPABILITY")
})
