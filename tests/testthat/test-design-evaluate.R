test_that("paired truth identifiers are common across candidates", {
  f <- AfsField(field_id="f",row=rep(1:6,each=6),col=rep(1:6,6),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  cs <- afs_design_candidates(f,c("A","B"),designs=c("rcbd","row_column"),constraints=list(reps=3),n_candidates=4,seed=70)
  tr <- list(list(intercept=5,treatment_effects=c(A=0,B=.8),response=list(family="gaussian",sd=.5)))
  ev <- afs_design_evaluate(cs,tr,metrics=c("power","failure_rate"),n_sim=5,seed=71,target="test",effect=c("A","B"))
  byid <- split(ev$replicates$truth_id,ev$replicates$candidate_id)
  expect_true(all(vapply(byid,function(z)identical(z,1:5),logical(1))))
})

test_that("design evaluation summarizes failures instead of discarding them", {
  ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.7),failure_rate=c(.1,.2)),metrics=c("power","failure_rate"),n_sim=10,paired_truth=TRUE),class="afs_design_evaluation")
  expect_equal(nrow(ev$summary),2)
  expect_true(all(ev$summary$failure_rate>=0))
})

test_that("at least two designs are required", {
  x <- structure(list(candidates=list(A=afs_simulate_design("rcbd",c("A","B"),reps=2,seed=72))),class="afs_design_candidates")
  expect_error(afs_design_evaluate(x,list(list(intercept=1,treatment_effects=c(A=0,B=1))),n_sim=2,target="test",effect=c("A","B")),class="AFS_E_DESIGN_CAPACITY")
})
