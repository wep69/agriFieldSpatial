test_that("linear trend recovers a deterministic coordinate surface", {
  d <- expand.grid(row=1:5,col=1:5)
  d$plot <- seq_len(nrow(d)); d$y <- 2 + 3*d$col - 1.5*d$row
  x <- afs_data(d,"y","plot",row="row",col="col")
  tr <- afs_trend(x,response="y",degree=1,adjust_design=FALSE)
  expect_s3_class(tr,"afs_trend")
  expect_gt(tr$summary$r_squared,0.999999)
})

test_that("design adjustment requires a baseline", {
  d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
  x <- afs_data(d,"y","plot",row="row",col="col")
  expect_error(afs_trend(x,response="y",adjust_design=TRUE),class="AFS_E_DESIGN_UNDEFINED")
})
