test_that("RCBD design is encoded and auto-detected", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  z <- afs_design(x,type="auto",block="block",treatment="trt")
  expect_true(S7::S7_inherits(z,AfsDesign))
  expect_equal(S7::prop(z,"type"),"rcbd")
})

test_that("roles reject treatment-genotype ambiguity", {
  d <- data.frame(plot=1:4,row=1,col=1:4,trt=letters[1:4],y=1:4)
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  expect_error(afs_roles(x,genotype="trt"),class="AFS_E_DESIGN_INCONSISTENT")
})

test_that("role updates rebuild canonical response metadata", {
  d <- data.frame(plot=1:4,row=1,col=1:4,trt=letters[1:4],y=1:4,z=11:14)
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  u <- afs_roles(x,response="z",overwrite=TRUE)$object
  expect_equal(attr(u,"afs_response"),"z")
  expect_equal(attr(u,"afs_roles")$response,"z")
})

test_that("fixed/random declarations persist from afs_data into design", {
  d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
  x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
  x <- afs_roles(x,fixed="treatment",random="block")$object
  des <- afs_design(x,"rcbd")
  pol <- S7::prop(des,"fixed_random_policy")
  expect_equal(pol$fixed,"treatment")
  expect_equal(pol$random,"block")
  expect_equal(pol$fixed_columns,"trt")
  expect_equal(pol$random_columns,"block")
})

test_that("fixed/random aliases cannot declare the same column twice", {
  d <- data.frame(plot=1:4,row=1,col=1:4,trt=letters[1:4],y=1:4)
  x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
  expect_error(afs_roles(x,fixed="treatment",random="trt"),class="AFS_E_DESIGN_INCONSISTENT")
})
