test_that("directional anisotropy retains isotropy as a defensible outcome", {
  g <- expand.grid(row = 1:6, col = 1:6)
  g$plot <- seq_len(nrow(g)); g$y <- sin(g$row / 2) + sin(g$col / 2)
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  dv <- suppressWarnings(afs_variogram_directional(x, variable = "y", alpha = c(0,45,90,135), cutoff = 5, width = 1))
  a <- afs_anisotropy(dv, method = "directional")
  expect_s3_class(a, "afs_anisotropy")
  expect_gte(a$selected$ratio, 1)
  expect_true(is.finite(a$selected$angle))
  expect_true(S7::S7_inherits(a$spec, AfsVariogramSpec))
})

test_that("anisotropy normalization rejects ratios below one", {
  g <- expand.grid(row = 1:4, col = 1:4)
  g$plot <- seq_len(nrow(g)); g$y <- g$row + g$col
  x <- afs_data(g, "y", "plot", row = "row", col = "col")
  v <- suppressWarnings(afs_variogram(x, variable = "y", cutoff = 4, width = 1))
  expect_error(afs_anisotropy(v, ratios = c(0.5,1,2)), class = "AFS_E_ARGUMENT")
})
