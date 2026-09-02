test_that("validation is deterministic and non-destructive", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  h <- attr(x,"afs_hash")
  des <- afs_design(x,"rcbd",block="block",treatment="trt")
  a <- afs_validate(x,des); b <- afs_validate(x,des)
  expect_s3_class(a,"afs_validation")
  expect_identical(a$results,b$results)
  expect_identical(attr(x,"afs_hash"),h)
})

test_that("foundational estimability screen detects target confounded with blocks", {
  d <- data.frame(plot=1:6,block=rep(1:2,each=3),row=rep(1:2,each=3),col=rep(1:3,2),trt=rep(c("A","B"),each=3),y=1:6)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  des <- afs_design(x,"custom",block="block",treatment="trt")
  v <- afs_validate(x,des,checks="estimability")
  expect_equal(v$results$status,"FAIL")
  expect_match(v$results$details,"rank=")
})
