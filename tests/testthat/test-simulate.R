test_that("master simulation retains latent truth", {
  d <- afs_simulate_design("rcbd",c("A","B"),reps=3,seed=40)
  s <- afs_simulate(d,list(intercept=5,treatment_effects=c(A=0,B=1)),spatial=list(model="exponential",variance=.3,range=2),response=list(family="gaussian",sd=.1),n=2,seed=41)
  expect_length(s$draws,2)
  expect_true(all(c(".afs_truth_mean",".afs_spatial",".afs_response") %in% names(s$draws[[1]])))
  expect_equal(s$draws,afs_simulate(d,list(intercept=5,treatment_effects=c(A=0,B=1)),spatial=list(model="exponential",variance=.3,range=2),response=list(family="gaussian",sd=.1),n=2,seed=41)$draws)
})

test_that("binomial and poisson response families are supported", {
  d <- afs_simulate_design("rcbd",c("A","B"),reps=3,seed=42)
  b <- afs_simulate(d,list(intercept=0,treatment_effects=c(A=0,B=.2)),response=list(family="binomial",size=1),seed=43)
  p <- afs_simulate(d,list(intercept=1,treatment_effects=c(A=0,B=.2)),response=list(family="poisson"),seed=44)
  expect_true(all(b$draws[[1]]$.afs_response %in% 0:1))
  expect_true(all(p$draws[[1]]$.afs_response >= 0))
})

test_that("missing named treatment truth is rejected", {
  d <- afs_simulate_design("rcbd",c("A","B"),reps=2,seed=45)
  expect_error(afs_simulate(d,list(treatment_effects=c(A=0)),seed=46),class="AFS_E_ARGUMENT")
})
