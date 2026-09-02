test_that("power ledger retains attempted and failed replicates", {
  d <- afs_simulate_design("rcbd",c("A","B"),reps=4,seed=50)
  tr <- list(intercept=10,treatment_effects=c(A=0,B=.8),response=list(family="gaussian",sd=1))
  z <- afs_power(d,tr,effect=c("A","B"),n_sim=20,target="test",seed=51)
  expect_equal(nrow(z$replicates),20)
  expect_equal(z$n_success+nrow(z$failures),20)
  expect_true(all(z$summary$mcse >= 0 | is.na(z$summary$mcse)))
})

test_that("selection requires explicit truth labels", {
  d <- afs_simulate_design("rcbd",c("A","B","C"),reps=3,seed=52)
  tr <- list(intercept=5,treatment_effects=c(A=0,B=.3,C=.8),response=list(family="gaussian",sd=.5))
  z <- afs_power(d,tr,effect=list(top_k=1),n_sim=10,target="selection",seed=53)
  expect_true(all(z$replicates$rank_accuracy >= 0 & z$replicates$rank_accuracy <= 1,na.rm=TRUE))
})

test_that("test target requires an effect declaration", {
  d <- afs_simulate_design("rcbd",c("A","B"),reps=3,seed=54)
  expect_error(afs_power(d,list(intercept=1,treatment_effects=c(A=0,B=0)),n_sim=5,target="test",seed=55),class="AFS_E_POWER_TARGET")
})
