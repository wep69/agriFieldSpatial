#' Diagnostic field heatmap
#'
#' Creates a plot-level heatmap for observed values or model residuals without
#' implying a fitted spatial process.
#'
#' @param x `afs_data` or `afs_model`.
#' @param value Plot-level numeric variable for non-residual displays.
#' @param statistic `value`, `mean`, or `residual`.
#' @param scale Display scaling: none, center, or z.
#' @param show_data Overlay plot centers.
#' @param ... Reserved.
#' @return A ggplot with unscaled display data attached as attributes.
#' @examples
#' d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),trt=rep(letters[1:3],3),y=1:9)
#' x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
#' afs_heatmap(x,"y")
#' afs_heatmap(x,"y",scale="z")
#' \dontrun{m <- afs_fit_classical(y ~ trt, x); afs_heatmap(m, statistic="residual")}
#' @export
afs_heatmap <- function(x, value = NULL, statistic = c("value", "mean", "residual"),
                        scale = c("none", "center", "z"), show_data = TRUE, ...) {
  statistic <- afs_match(statistic, c("value", "mean", "residual"), "statistic")
  scale <- afs_match(scale, c("none", "center", "z"), "scale")
  afs_assert_flag(show_data, "show_data")
  if (statistic == "residual") {
    if (!afs_is_model(x)) afs_abort("AFS_E_DESIGN_UNDEFINED", "`statistic = 'residual'` requires an `afs_model` baseline.")
    dat <- x$data; vals <- afs_model_residuals(x, "conditional"); label <- "Residual"
  } else {
    dat <- afs_get_data(x)
    if (is.null(value)) value <- attr(dat, "afs_response", exact = TRUE)
    value <- afs_col(dat, value, "value", TRUE)
    if (!is.numeric(dat[[value]])) afs_abort("AFS_E_ARGUMENT", "Heatmap values must be numeric.")
    vals <- as.numeric(dat[[value]]); label <- value
  }
  raw <- vals
  if (scale == "center") vals <- vals - mean(vals, na.rm = TRUE)
  if (scale == "z") {
    s <- stats::sd(vals, na.rm = TRUE)
    if (!is.finite(s) || s <= sqrt(.Machine$double.eps)) afs_abort("AFS_E_ARGUMENT", "Z scaling is undefined because the displayed values have zero or undefined standard deviation.")
    vals <- (vals - mean(vals, na.rm = TRUE)) / s
  }
  roles <- attr(dat, "afs_roles", exact = TRUE); rr <- roles$row; cc <- roles$col; xx <- roles$x; yy <- roles$y
  coord <- if (!is.null(rr) && !is.null(cc)) "grid" else "metric"
  map <- data.frame(plot_id = as.character(dat[[roles$plot_id]]), value_raw = raw, value_display = vals,
                    x = if (coord == "grid") as.numeric(dat[[cc]]) else as.numeric(dat[[xx]]),
                    y = if (coord == "grid") as.numeric(dat[[rr]]) else as.numeric(dat[[yy]]), stringsAsFactors = FALSE)
  if (anyDuplicated(paste(map$x, map$y, sep = "::"))) afs_abort("AFS_E_DUPLICATE_CELL", "A field heatmap cannot be constructed while multiple plots occupy the same declared location.")
  p <- ggplot2::ggplot(map, ggplot2::aes(x = x, y = y, fill = value_display)) + ggplot2::geom_tile(linewidth = 0.25, colour = "grey70") + ggplot2::coord_equal() + ggplot2::theme_minimal() + ggplot2::labs(x = if (coord == "grid") "Column" else "x", y = if (coord == "grid") "Row" else "y", fill = paste0(label, if (scale == "none") "" else paste0(" (", scale, ")")))
  if (show_data) p <- p + ggplot2::geom_point(shape = 21, fill = NA, size = 1.2, stroke = 0.3)
  if (coord == "grid") p <- p + ggplot2::scale_y_reverse()
  attr(p, "afs_heatmap_data") <- tibble::as_tibble(map)
  attr(p, "afs_heatmap_scale") <- scale
  attr(p, "afs_heatmap_statistic") <- statistic
  p
}
