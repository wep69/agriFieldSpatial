test_that("layout creates metric centers and rook adjacency", {
  d <- data.frame(plot=1:12,row=rep(1:3,each=4),col=rep(1:4,3),y=1:12)
  x <- afs_data(d,"y","plot",row="row",col="col")
  f <- afs_layout(x,plot_width=2,plot_length=5)
  expect_true(S7::S7_inherits(f,AfsField))
  expect_equal(S7::prop(f,"x")[1:4],c(1,3,5,7))
  expect_equal(S7::prop(f,"y")[1],2.5)
  A <- S7::prop(f,"metadata")$adjacency
  expect_equal(sum(A[1,]),2)
  expect_equal(sum(A[6,]),4)
})

test_that("holes cannot overlap observations", {
  d <- data.frame(plot=1:4,row=1,col=1:4,y=1:4)
  x <- afs_data(d,"y","plot",row="row",col="col")
  expect_error(afs_layout(x,holes=data.frame(row=1,col=2)),class="AFS_E_COORDINATE_INVALID")
})

test_that("partial missing grid coordinates do not create artificial neighbors", {
  d <- data.frame(plot=1:5,row=c(1,1,2,2,NA),col=c(1,2,1,2,NA),x=c(1,2,1,2,10),ycoord=c(1,1,2,2,10),y=1:5)
  x <- afs_data(d,"y","plot",row="row",col="col",x="x",y="ycoord")
  f <- afs_layout(x)
  A <- S7::prop(f,"metadata")$adjacency
  expect_equal(sum(A[5,]),0)
  expect_equal(sum(A[1,]),2)
})
