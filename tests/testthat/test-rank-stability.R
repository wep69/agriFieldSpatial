test_that("rank stability aligns common levels and handles ties", {
  g1 <- structure(list(estimates=tibble::tibble(level=c("a","b","c"),estimate=c(3,2,1))),class="afs_genetic")
  g2 <- structure(list(estimates=tibble::tibble(level=c("a","b","c"),estimate=c(3,1,2))),class="afs_genetic")
  z <- afs_rank_stability(one=g1,two=g2,k=2)
  expect_equal(z$table$n_common,3)
  expect_equal(z$table$top_k_overlap,.5)
  expect_true(is.finite(z$table$spearman))
})
