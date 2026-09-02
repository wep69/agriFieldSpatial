test_that("field-error components remain separable", {
  f <- AfsField(field_id="t",row=rep(1:4,each=4),col=rep(1:4,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  s <- afs_simulate_field(f,spatial_trend=list(type="linear",x=1,y=.2),extraneous=list(type="row_strip",sd=1),ratio=c(spatial=.4,noise=.4,extraneous=.2),seed=20)
  d <- s$draws[[1]]
  expect_equal(d$field_error,d$spatial+d$noise+d$extraneous,tolerance=1e-12)
  expect_equal(sum(s$truth$ratio_normalized),1,tolerance=1e-12)
})

test_that("field simulation seed is reproducible", {
  f <- AfsField(field_id="t",row=rep(1:4,each=4),col=rep(1:4,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  a <- afs_simulate_field(f,n=2,seed=21); b <- afs_simulate_field(f,n=2,seed=21)
  expect_equal(a$draws,b$draws)
})

test_that("invalid component ratios are blocked", {
  f <- AfsField(field_id="t",row=1:4,col=rep(1,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  expect_error(afs_simulate_field(f,ratio=c(spatial=-1,noise=2)),class="AFS_E_ARGUMENT")
})
