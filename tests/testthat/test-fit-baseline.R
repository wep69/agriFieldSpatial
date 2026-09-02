test_that("classical baseline preserves data and matches lm coefficients", {
  d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=c(4,5,6,7,5,6,7,8,4.5,5.5,6.5,7.5))
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
  m <- afs_fit_classical(y ~ block + trt, x, des)
  direct <- lm(y ~ block + trt, data=d, na.action=na.exclude)
  expect_s3_class(m,"afs_model")
  expect_equal(unname(coef(m$fit)), unname(coef(direct)), tolerance=1e-12)
  expect_identical(m$plot_id, as.character(d$plot))
  expect_identical(m$role,"baseline")
})

test_that("baseline auto constructs a defensible classical formula for fixed RCBD target", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
  m <- afs_fit_baseline(x,des)
  expect_s3_class(m,"afs_model")
  expect_identical(m$engine,"classical")
  expect_true(all(c("block","trt") %in% all.vars(m$formula)))
})

test_that("mixed baseline routes only to installed optional engines", {
  d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=rnorm(12))
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment",random="block")
  if (requireNamespace("lme4",quietly=TRUE) || requireNamespace("nlme",quietly=TRUE) || requireNamespace("sommer",quietly=TRUE)) {
    m <- afs_fit_mixed(y ~ trt, ~ 1 | block, x, des, engine="auto")
    expect_s3_class(m,"afs_model")
    expect_true(m$engine %in% c("lme4","nlme","sommer"))
  } else {
    expect_error(afs_fit_mixed(y ~ trt, ~ 1 | block, x, des, engine="auto"), class="AFS_E_BACKEND_MISSING")
  }
})
