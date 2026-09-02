test_that("rook and queen adjacency are symmetric and have no self-neighbors", {
  d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
  x <- afs_data(d,"y","plot",row="row",col="col")
  r <- afs_neighbor_map(x,"rook")
  q <- afs_neighbor_map(x,"queen")
  Ar <- as.matrix(r$adjacency); Aq <- as.matrix(q$adjacency)
  expect_equal(Ar,t(Ar)); expect_true(all(diag(Ar)==0))
  expect_equal(Aq,t(Aq)); expect_true(sum(Aq) > sum(Ar))
  expect_equal(sum(Ar["5",]),4)
})

test_that("k neighbors are symmetrized and argument is validated", {
  d <- data.frame(plot=1:5,row=1,col=1:5,y=1:5)
  x <- afs_data(d,"y","plot",row="row",col="col")
  g <- afs_neighbor_map(x,"k",k=1)
  A <- as.matrix(g$adjacency)
  expect_equal(A,t(A)); expect_true(all(rowSums(A)>=1))
  expect_error(afs_neighbor_map(x,"k",k=5),class="AFS_E_ARGUMENT")
})
