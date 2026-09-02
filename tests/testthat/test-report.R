test_that("Markdown reporting does not alter source object", {
  x <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.9)),metrics="power",paired_truth=TRUE,n_sim=10,routing_log=tibble::tibble(step="demo")),class="afs_design_evaluation")
  h <- digest::digest(x,algo="sha256",serialize=TRUE); f <- tempfile(fileext=".md")
  m <- afs_report(x,file=f,format="md")
  expect_true(file.exists(f)); expect_equal(digest::digest(x,algo="sha256",serialize=TRUE),h); expect_false(m$recomputed)
})

test_that("unsupported source classes are not reported by invention", {
  expect_error(afs_report(list(a=1),file=tempfile(fileext=".md")),class="AFS_E_MODEL_COMPARISON")
})

test_that("report contains routing boundary text", {
  x <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.9)),metrics="power",paired_truth=TRUE,n_sim=10,routing_log=tibble::tibble(step="demo")),class="afs_design_evaluation")
  f <- tempfile(fileext=".md"); afs_report(x,file=f); txt <- paste(readLines(f,warn=FALSE),collapse="\n")
  expect_match(txt,"No analytical estimator was rerun")
  expect_match(txt,"Routing log")
})
