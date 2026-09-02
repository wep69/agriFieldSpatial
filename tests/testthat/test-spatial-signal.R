test_that("spatial signal uses baseline residuals by default", {
  d <- expand.grid(row=1:4,col=1:4); d$plot=seq_len(nrow(d)); d$block=rep(1:4,each=4); d$trt=rep(letters[1:4],4); d$y=10+match(d$trt,letters)+0.2*d$row+rnorm(nrow(d),sd=.05)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt")
  m <- afs_fit_classical(y ~ block + trt,x,des)
  s <- suppressWarnings(afs_spatial_signal(m,tests=c("moran","trend","rowcol"),permutations=49,seed=11))
  expect_s3_class(s,"afs_spatial_signal")
  expect_true(s$adjusted)
  expect_equal(nrow(s$evidence),3)
})

test_that("raw spatial signal must be explicitly declared", {
  d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
  x <- afs_data(d,"y","plot",row="row",col="col")
  expect_error(afs_spatial_signal(x,tests="moran",permutations=0),class="AFS_E_DESIGN_UNDEFINED")
  expect_s3_class(suppressWarnings(afs_spatial_signal(x,variable="y",tests=c("moran","trend"),permutations=9,seed=1)),"afs_spatial_signal")
})
