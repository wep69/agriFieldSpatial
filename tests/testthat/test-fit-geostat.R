test_that("native joint geostatistical likelihood returns stable model metadata", {
  set.seed(260831)
  z <- expand.grid(row = 1:6, col = 1:6)
  z$plot_id <- sprintf("P%02d", seq_len(nrow(z)))
  z$block <- factor(rep(1:6, each = 6))
  z$genotype <- factor(rep(LETTERS[1:6], times = 6))
  z$yield <- 40 + as.numeric(z$genotype) * 0.7 + 0.2 * z$row - 0.1 * z$col + rnorm(nrow(z), 0, 0.35)
  d <- afs_data(z,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  fit <- afs_fit_geostat(yield ~ block + genotype,d,covariance="exponential",method="reml",engine="native",control=list(maxit=60))
  expect_s3_class(fit,"afs_model")
  expect_equal(fit$engine,"native_geostat")
  expect_true(all(is.finite(unlist(fit$spatial_parameters[c("nugget","psill","range")]))) )
  expect_true(is.finite(fit$logLik))
})

test_that("random design roles are not silently fitted as fixed geostatistical residual model", {
  data(afs_wheat_grid)
  d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  des <- afs_design(d,"rcbd",block="block",genotype="genotype",random="genotype")
  expect_error(afs_fit_geostat(yield ~ block + genotype,d,des,engine="native"),class="AFS_E_BACKEND_CAPABILITY")
})

test_that("georob likelihood adapter is explicitly optional and family-gated", {
  z <- expand.grid(row = 1:4, col = 1:4)
  z$plot_id <- paste0("G", seq_len(nrow(z)))
  z$yield <- 20 + 0.3*z$row - 0.2*z$col + sin(z$row + z$col)/5
  d <- afs_data(z,"yield","plot_id",row="row",col="col")
  if (!requireNamespace("georob", quietly=TRUE)) {
    expect_error(afs_fit_geostat(yield ~ 1,d,covariance="exponential",engine="georob"), class="AFS_E_BACKEND_MISSING")
  } else {
    fit <- afs_fit_geostat(yield ~ 1,d,covariance="exponential",engine="georob")
    expect_s3_class(fit,"afs_model")
    expect_equal(fit$engine,"georob")
    expect_true(is.finite(fit$logLik))
    expect_error(afs_fit_geostat(yield ~ 1,d,covariance="matern",engine="georob"), class="AFS_E_BACKEND_CAPABILITY")
  }
})
