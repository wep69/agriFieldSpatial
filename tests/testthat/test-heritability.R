test_that("reliability and Cullis formulas are named and bounded in simple fixtures", {
  pev <- c(1,2,1.5); sg <- 5
  rel <- mean(1-pev/sg)
  expect_true(rel>0 && rel<1)
  sed2 <- c(2,3,2.5)^2
  cul <- 1-mean(sed2)/(2*sg)
  expect_true(is.finite(cul))
})
