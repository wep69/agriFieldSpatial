test_that("field map retains physical coordinates", {
  d <- data.frame(plot=1:6,row=rep(1:2,each=3),col=rep(1:3,2),trt=rep(letters[1:3],2),y=1:6)
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  m <- afs_field_map(x,fill="trt",return_data=TRUE)
  expect_s3_class(m,"afs_map")
  expect_equal(nrow(m$data),6)
  expect_equal(sort(unique(m$data$.afs_row)),1:2)
})

test_that("metric map requires metric coordinates", {
  d <- data.frame(plot=1:4,row=1,col=1:4,y=1:4)
  x <- afs_data(d,"y","plot",row="row",col="col")
  expect_error(afs_field_map(x,coord="metric"),class="AFS_E_COORDINATE_INVALID")
})

test_that("heatmap scaling does not mutate stored values", {
  d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
  x <- afs_data(d,"y","plot",row="row",col="col")
  before <- x$y
  p <- afs_heatmap(x,"y",scale="z")
  hd <- attr(p,"afs_heatmap_data")
  expect_identical(x$y,before)
  expect_equal(mean(hd$value_display),0,tolerance=1e-12)
  expect_equal(sd(hd$value_display),1,tolerance=1e-12)
})
