test_that("AfsDesignTarget validates decision probabilities", {
  expect_error(AfsDesignTarget(estimand="contrast",effect_size=.5,alpha=1.2,power=.8,cost=NULL,constraints=list(),uncertainty=NULL,metadata=list()))
  x <- AfsDesignTarget(estimand="contrast",effect_size=.5,alpha=.05,power=.8,cost=NULL,constraints=list(max_plots=100),uncertainty=NULL,metadata=list())
  expect_true(S7::S7_inherits(x,AfsDesignTarget))
})
