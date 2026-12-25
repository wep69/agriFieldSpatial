test_that("native RCBD is balanced and reproducible", {
  a <- afs_simulate_design("rcbd",c("A","B","C"),reps=4,seed=30)
  b <- afs_simulate_design("rcbd",c("A","B","C"),reps=4,seed=30)
  da <- S7::prop(a,"metadata")$support_data; db <- S7::prop(b,"metadata")$support_data
  expect_equal(da,db)
  expect_true(all(table(da$block,da$treatment)==1))
  expect_identical(anyDuplicated(da$plot_id), 0L)
})

test_that("field capacity is enforced", {
  f <- AfsField(field_id="t",row=1:6,col=rep(1,6),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  expect_error(afs_simulate_design("rcbd",c("A","B","C"),field=f,reps=3,seed=31),class="AFS_E_DESIGN_CAPACITY")
})

test_that("candidate design never contains response values", {
  a <- afs_simulate_design("rcbd",c("A","B"),reps=3,seed=32)
  d <- S7::prop(a,"metadata")$support_data
  expect_false(any(c("response","yield","y") %in% names(d)))
})
