test_that("plan hash changes with scientific settings", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt")
  p1 <- afs_plan(x,des,spatial="none",seed=1,strict=FALSE)
  p2 <- afs_plan(x,des,spatial="screen",seed=1,strict=FALSE)
  expect_true(S7::S7_inherits(p1,AfsSpatialPlan))
  expect_false(identical(S7::prop(p1,"metadata")$plan_hash,S7::prop(p2,"metadata")$plan_hash))
})

test_that("unknown candidate is a stable capability error", {
  d <- data.frame(plot=1:4,row=1,col=1:4,trt=letters[1:4],y=1:4)
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  des <- afs_design(x,"crd",treatment="trt")
  expect_error(afs_plan(x,des,candidates="unknown",strict=FALSE),class="AFS_E_BACKEND_CAPABILITY")
})

test_that("doctor distinguishes implemented baselines from future plan features", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"rcbd",block="block",treatment="trt")
  p <- afs_plan(x,des,spatial="none",strict=FALSE)
  doc <- afs_doctor(p,verbose=FALSE)
  classical <- doc$results[doc$results$feature == "baseline_classical",]
  expect_true(classical$feature_implemented)
  expect_true(classical$ready)
  mixed <- doc$results[doc$results$feature == "mixed_baseline",]
  expect_true(mixed$feature_implemented)
  expect_true(mixed$status %in% c("READY","BACKEND_MISSING"))
})
