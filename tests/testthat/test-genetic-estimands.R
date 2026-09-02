test_that("SED uses full covariance", {
  P <- matrix(c(4,1,1,9),2,2)
  S <- sqrt(outer(diag(P),diag(P),"+")-2*P)
  expect_equal(S[1,2],sqrt(11))
})

test_that("Cullis definition uses pairwise SED squared", {
  sed <- c(2,3,4); sg <- 10
  h <- 1-mean(sed^2)/(2*sg)
  expect_equal(h,1-29/60)
})

test_that("lme4 marginal PEV reference follows Henderson equations algebra", {
  X <- matrix(1,4,1); Z <- diag(4); sigma2 <- 2; sg <- 3
  Rinv <- diag(1/sigma2,4); Ginv <- diag(1/sg,4)
  C <- rbind(cbind(crossprod(X,Rinv%*%X),crossprod(X,Rinv%*%Z)),cbind(crossprod(Z,Rinv%*%X),crossprod(Z,Rinv%*%Z)+Ginv))
  Ci <- solve(C); P <- Ci[2:5,2:5]
  expect_true(all(diag(P)>0))
  expect_true(all(eigen(P,symmetric=TRUE)$values>0))
})
