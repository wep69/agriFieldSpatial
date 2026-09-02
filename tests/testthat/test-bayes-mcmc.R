test_that("MCMC layer requires explicit non-empty priors", {
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y")
  expect_error(afs_bayes_mcmc(response~1,d,engine="spBayes",priors=list()),class="AFS_E_BAYES_PRIOR")
})

test_that("MCMC sampler counts are validated before backend calls", {
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y")
  expect_error(afs_bayes_mcmc(response~1,d,engine="spBayes",priors=list(a=1),iter=100,warmup=100),class="AFS_E_ARGUMENT")
})

test_that("PyMC route cannot guess a cross-language model", {
  skip_if_not(requireNamespace("reticulate",quietly=TRUE))
  z<-data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),response=1:6)
  d<-afs_data(z,"response","plot_id",x="x",y="y")
  expect_error(afs_bayes_mcmc(response~1,d,engine="pymc",priors=list(beta="normal"),chains=1,iter=100,warmup=20),class="AFS_E_BACKEND_CAPABILITY")
})
