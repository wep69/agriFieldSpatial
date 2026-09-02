test_that("native spatial simulation is reproducible and retains truth", {
  f <- AfsField(field_id="t",row=rep(1:3,each=3),col=rep(1:3,3),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  a <- afs_simulate_spatial(f,"exponential",variance=1,range=2,n=2,seed=10,engine="native")
  b <- afs_simulate_spatial(f,"exponential",variance=1,range=2,n=2,seed=10,engine="native")
  expect_equal(a$draws,b$draws)
  expect_equal(a$truth$variance,1)
  expect_length(a$seeds,2)
})

test_that("invalid covariance parameters are rejected", {
  f <- AfsField(field_id="t",row=1:4,col=rep(1,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  expect_error(afs_simulate_spatial(f,variance=-1,range=2,engine="native"),class="AFS_E_VARIOGRAM_INVALID")
  expect_error(afs_simulate_spatial(f,variance=1,range=0,engine="native"),class="AFS_E_VARIOGRAM_INVALID")
})

test_that("conditional simulation preserves observed values", {
  f <- AfsField(field_id="t",row=rep(1:3,each=3),col=rep(1:3,3),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  z <- rep(NA_real_,9); z[c(1,5)] <- c(.25,-.4)
  a <- afs_simulate_spatial(f,"gaussian",variance=1,range=2,conditional=TRUE,data=z,seed=11,engine="native")
  expect_equal(a$draws[[1]]$spatial[c(1,5)],z[c(1,5)])
})
