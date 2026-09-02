test_that("Moran permutation result is reproducible with frozen seed", {
  d <- data.frame(plot=1:16,row=rep(1:4,each=4),col=rep(1:4,4),y=rep(1:4,each=4)+rep(1:4,4))
  x <- afs_data(d,"y","plot",row="row",col="col")
  a <- afs_moran(x,"y",permutations=49,seed=260831)
  b <- afs_moran(x,"y",permutations=49,seed=260831)
  expect_equal(a$statistic,b$statistic,tolerance=1e-14)
  expect_identical(a$p_value,b$p_value)
})

test_that("Moran rejects a constant target", {
  d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1)
  x <- afs_data(d,"y","plot",row="row",col="col")
  expect_error(afs_moran(x,"y",permutations=0),class="AFS_E_ARGUMENT")
})
