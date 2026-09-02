test_that("workflow can retain non-spatial baseline", {
  data(afs_maize_rcbd)
  w <- afs_workflow(afs_maize_rcbd,"yield",spatial="none",compare=FALSE,plot_id="plot_id",row="row",col="col",block="block",treatment="nitrogen",seed=80)
  expect_s3_class(w,"afs_workflow")
  expect_equal(w$selected_or_equivalent,"baseline")
  expect_true(nrow(w$routing_log)>=2)
})

test_that("workflow never invents Bayesian priors", {
  data(afs_maize_rcbd)
  expect_error(afs_workflow(afs_maize_rcbd,"yield",spatial="none",uncertainty="bayes",compare=FALSE,plot_id="plot_id",row="row",col="col",block="block",treatment="nitrogen",seed=81),class="AFS_E_BAYES_PRIOR")
})

test_that("workflow hash is reproducible for same source/settings", {
  data(afs_maize_rcbd)
  a <- afs_workflow(afs_maize_rcbd,"yield",spatial="none",compare=FALSE,plot_id="plot_id",row="row",col="col",block="block",treatment="nitrogen",seed=82)
  b <- afs_workflow(afs_maize_rcbd,"yield",spatial="none",compare=FALSE,plot_id="plot_id",row="row",col="col",block="block",treatment="nitrogen",seed=82)
  expect_equal(a$workflow_hash,b$workflow_hash)
})
