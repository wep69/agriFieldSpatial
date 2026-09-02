test_that("Pareto recommendation preserves non-dominated alternatives", {
  ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B","C"),power=c(.9,.85,.8),sed=c(.5,.4,.7),failure_rate=c(.01,.01,.01)),metrics=c("power","sed","failure_rate")),class="afs_design_evaluation")
  r <- afs_design_recommend(ev,"pareto")
  expect_true(all(r$selected %in% c("A","B")))
  expect_false("C" %in% r$selected)
})

test_that("weighted rule requires explicit weights", {
  ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.9),sed=c(.4,.5)),metrics=c("power","sed")),class="afs_design_evaluation")
  expect_error(afs_design_recommend(ev,"weighted"),class="AFS_E_POWER_TARGET")
})

test_that("recommendation is invariant to row order", {
  ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B","C"),power=c(.8,.9,.85),sed=c(.4,.6,.45)),metrics=c("power","sed")),class="afs_design_evaluation")
  a <- sort(afs_design_recommend(ev,"pareto")$selected)
  ev$summary <- ev$summary[c(3,1,2),]
  b <- sort(afs_design_recommend(ev,"pareto")$selected)
  expect_equal(a,b)
})
