test_that("Bayesian AR1xAR1 prior contract is explicit", {
  data(afs_wheat_grid); d<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  # Prior validation precedes the backend check (Fase 1, B9): a missing
  # prior is AFS_E_BAYES_PRIOR even where INLA is absent.
  expect_error(afs_bayes_ar1xar1(yield~genotype,d,prior_rho_col=c(0,.7),prior_precision=c(5,.05)),class="AFS_E_BAYES_PRIOR")
  # Prior helper itself is backend independent.
  expect_error(agriFieldSpatial:::afs_bayes_rho_prior(NULL,"prior_rho_row"),class="AFS_E_BAYES_PRIOR")
  expect_equal(agriFieldSpatial:::afs_bayes_rho_prior(c(0,.5),"p")$sd,.5)
})

test_that("AR1 precision and posterior grid helpers are numerically coherent", {
  Q<-agriFieldSpatial:::afs_ar1_precision_unit(4,.4); expect_equal(Q,t(Q),tolerance=1e-12)
  ev<-eigen(Q,symmetric=TRUE,only.values=TRUE)$values; expect_true(all(ev>0))
  lp<-c(-2,-1,-3); z<-agriFieldSpatial:::afs_bayes_logsumexp(lp); w<-exp(lp-z); expect_equal(sum(w),1,tolerance=1e-12)
})

test_that("Bayesian AR1xAR1 is Gaussian-only in 0.8.0", {
  skip_if_not(requireNamespace("INLA",quietly=TRUE))
  data(afs_wheat_grid); d<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
  expect_error(afs_bayes_ar1xar1(yield~genotype,d,prior_rho_row=c(0,.7),prior_rho_col=c(0,.7),prior_precision=c(5,.05),family="poisson"),class="AFS_E_BACKEND_CAPABILITY")
})
