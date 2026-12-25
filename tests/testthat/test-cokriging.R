test_that("cokriging validates backend and aligned variables", {
  set.seed(20261225)
  g <- expand.grid(x=1:5,y=1:4)
  df <- data.frame(x=g$x,y=g$y,
                   p=10+2*g$x+g$y+stats::rnorm(nrow(g),0,0.4),
                   s=5+g$x+0.5*g$y+stats::rnorm(nrow(g),0,0.4))
  if (!requireNamespace("gstat",quietly=TRUE)) {
    expect_error(afs_cokrige("p","s",df,data.frame(x=3.5,y=2.5)),class="AFS_E_BACKEND_MISSING")
  } else {
    z <- afs_cokrige("p","s",df,data.frame(x=3.5,y=2.5))
    expect_s3_class(z,"afs_kriging")
    expect_true(is.finite(z$predictions$prediction[1]))
  }
})
