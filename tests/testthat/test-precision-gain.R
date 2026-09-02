test_that("lower-is-better gain has positive sign for reductions", {
  f <- function(ref,cand) 100*(ref-cand)/abs(ref)
  expect_equal(f(10,8),20)
  expect_lt(f(10,12),0)
})

test_that("higher-is-better gain has positive sign for increases", {
  f <- function(ref,cand) 100*(cand-ref)/abs(ref)
  expect_equal(f(.5,.6),20)
})
