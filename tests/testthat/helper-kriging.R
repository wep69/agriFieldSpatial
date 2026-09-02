make_kriging_fixture <- function(experimental = FALSE) {
  z <- data.frame(
    plot_id = paste0("P", 1:9),
    row = rep(1:3, each = 3), col = rep(1:3, 3),
    value = c(1,2,3,2,3,4,3,4,5),
    trt = rep(c("A","B","C"),3), stringsAsFactors = FALSE
  )
  d <- afs_data(z, "value", "plot_id", row="row", col="col",
                treatment = if (experimental) "trt" else NULL)
  v <- suppressWarnings(afs_variogram(d, variable="value", n_lags=3))
  spec <- afs_variogram_candidates(v, target="kriging", families="exponential", backend="native")[[1]]
  fit <- structure(list(
    family="exponential", spec=spec, method="wls", backend="native", status="ok", convergence=TRUE,
    parameters=list(nugget=0.1, psill=2, range=2, shape=NA_real_), variogram=v, anisotropy=NULL,
    object_hash="fixture-vgm"
  ), class="afs_vgm_fit")
  list(data=d, fit=fit)
}
