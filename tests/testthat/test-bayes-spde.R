test_that("Bayesian SPDE requires explicit priors before backend dispatch", {
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),g=factor(rep(c("A","B"),3)),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y",genotype="g"); des<-afs_design(d,"custom",genotype="g",fixed="genotype")
  expect_error(afs_bayes_spde(response~g,d,des,prior_sigma=c(2,.05)),class="AFS_E_BAYES_PRIOR")
  expect_error(afs_bayes_spde(response~g,d,des,prior_range=c(2,.05)),class="AFS_E_BAYES_PRIOR")
})

test_that("Bayesian SPDE rejects malformed PC priors before INLA", {
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y")
  expect_error(afs_bayes_spde(response~1,d,prior_range=c(-1,.05),prior_sigma=c(2,.05)),class="AFS_E_BAYES_PRIOR")
})

test_that("Bayesian SPDE missing backend remains explicit", {
  skip_if(requireNamespace("INLA",quietly=TRUE))
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y")
  expect_error(afs_bayes_spde(response~1,d,prior_range=c(2,.05),prior_sigma=c(2,.05)),class="AFS_E_BACKEND_MISSING")
})
