test_that("cokriging validates backend and aligned variables", {
  df <- data.frame(x=1:8,y=rep(1:2,4),p=1:8,s=8:1)
  if (!requireNamespace("gstat",quietly=TRUE)) {
    expect_error(afs_cokrige("p","s",df,data.frame(x=4.5,y=1.5)),class="AFS_E_BACKEND_MISSING")
  } else {
    z <- afs_cokrige("p","s",df,data.frame(x=4.5,y=1.5))
    expect_s3_class(z,"afs_kriging")
    expect_true(is.finite(z$predictions$prediction[1]))
  }
})
