test_that("afs_data preserves numeric response and roles", {
  d <- data.frame(plot=1:4,row=c(1,1,2,2),col=c(1,2,1,2),trt=factor(c("A","B","A","B")),y=c(1.2,2.3,1.5,2.7))
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  expect_s3_class(x,"afs_data")
  expect_identical(as.numeric(x$y),d$y)
  expect_equal(attr(x,"afs_roles")$treatment,"trt")
  expect_true(S7::S7_inherits(attr(x,"afs_field"),AfsField))
})

test_that("duplicate IDs and cells are stable errors", {
  d <- data.frame(plot=c(1,1),row=1,col=1:2,y=1:2)
  expect_error(afs_data(d,"y","plot",row="row",col="col"),class="AFS_E_DUPLICATE_PLOT_ID")
  d <- data.frame(plot=1:2,row=c(1,1),col=c(1,1),y=1:2)
  expect_error(afs_data(d,"y","plot",row="row",col="col"),class="AFS_E_DUPLICATE_CELL")
})


test_that("point sf input can supply metric coordinates", {
  skip_if_not_installed("sf")
  d <- data.frame(plot=1:3,y=c(1,2,3),lon=c(0,1,2),lat=c(0,1,1))
  z <- sf::st_as_sf(d,coords=c("lon","lat"),crs=4326)
  x <- afs_data(z,"y","plot")
  f <- attr(x,"afs_field")
  expect_true(all(is.finite(S7::prop(f,"x"))))
  expect_true(!is.null(S7::prop(f,"crs")))
})
