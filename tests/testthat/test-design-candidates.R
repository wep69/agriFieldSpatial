test_that("candidate generation records accepted and rejected layouts", {
  f <- AfsField(field_id="f",row=rep(1:6,each=6),col=rep(1:6,6),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  x <- afs_design_candidates(f,c("A","B","C"),designs=c("rcbd","row_column"),constraints=list(reps=3),n_candidates=6,seed=60)
  expect_equal(x$n_requested,6)
  expect_equal(x$n_accepted+nrow(x$rejected),6)
  expect_true(all(names(x$candidates) %in% x$accepted$candidate_id))
})

test_that("candidate seeds are deterministic", {
  f <- AfsField(field_id="f",row=rep(1:5,each=5),col=rep(1:5,5),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  a <- afs_design_candidates(f,c("A","B"),designs="rcbd",constraints=list(reps=3),n_candidates=3,seed=61)
  b <- afs_design_candidates(f,c("A","B"),designs="rcbd",constraints=list(reps=3),n_candidates=3,seed=61)
  expect_equal(a$accepted,b$accepted)
})

test_that("impossible field capacity fails if no candidates remain", {
  f <- AfsField(field_id="f",row=1:4,col=rep(1,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
  expect_error(afs_design_candidates(f,c("A","B","C"),designs="rcbd",constraints=list(reps=3),n_candidates=2,seed=62),class="AFS_E_DESIGN_CAPACITY")
})
