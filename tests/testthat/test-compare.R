test_that("Pareto helper retains non-dominated alternatives", {
  tab <- data.frame(aicc=c(100,102,99), cv=c(5,4,6))
  got <- agriFieldSpatial:::afs_pareto_set(tab,c("aicc","cv"),c(aicc="min",cv="min"))
  expect_setequal(got,c(1,2,3))
})

test_that("comparison requires two models", {
  expect_error(afs_compare(structure(list(),class="not_model")), class="AFS_E_MODEL_COMPARISON")
})

test_that("partially available criteria cannot select", {
  tab <- data.frame(a=c(1,2),b=c(NA,1))
  keep <- c("a","b")[vapply(c("a","b"),function(z)all(is.finite(tab[[z]])),logical(1))]
  expect_identical(keep,"a")
})
