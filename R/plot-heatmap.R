#' Diagnostic field heatmap
#'
#' Creates a plot-level heatmap for observed values or model residuals without
#' implying a fitted spatial process.
#'
#' @param x `afs_data` or `afs_model`.
#' @param value Plot-level numeric variable for non-residual displays.
#' @param statistic `value` (plot values), `mean` (each plot coloured by the
#'   mean of its declared treatment/genotype group; an error when no grouping
#'   role is declared), or `residual` (model residuals, diverging scale
#'   centred at zero).
#' @param scale Display scaling: none, center, or z.
#' @param show_data Overlay plot centers.
#' @param ... Optional `title`.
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
    if (statistic == "mean") {
      roles0 <- attr(dat, "afs_roles", exact = TRUE) %||% list()
      group_col <- roles0$treatment %||% roles0$genotype %||% NULL
      if (is.null(group_col)) afs_abort("AFS_E_ARGUMENT",
        "`statistic = 'mean'` colours each plot by its treatment/genotype group mean, but no treatment/genotype role is declared in the data; declare one in `afs_data()` or use `statistic = 'value'`.")
      grp <- as.character(dat[[group_col]])
      gm <- tapply(vals, grp, function(z) mean(z, na.rm = TRUE))
      vals <- as.numeric(gm[grp])
      label <- paste0(value, " (", group_col, " mean)")
    }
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
  dots <- list(...)
  unit <- afs_response_unit(dat, if (statistic == "residual") NULL else value)
  coord_unit <- afs_coord_unit(dat)
  fill_name <- paste0(label, afs_unit_suffix(unit),
                      if (scale == "none") "" else paste0(" (", scale, ")"))
  diverging <- statistic == "residual" || scale %in% c("center", "z")
  p <- ggplot2::ggplot(map, ggplot2::aes(x = x, y = y, fill = value_display)) +
    ggplot2::geom_tile(linewidth = 0.25, colour = "grey70") +
    ggplot2::coord_equal() + theme_afs() +
    ggplot2::labs(title = afs_plot_title(dots, "Field heatmap"),
      subtitle = paste0("Statistic: ", statistic, "; scale: ", scale,
        if (diverging) "; diverging palette centred at zero" else "; sequential viridis palette"),
      x = if (coord == "grid") "Column" else paste0("x", afs_unit_suffix(coord_unit)),
      y = if (coord == "grid") "Row" else paste0("y", afs_unit_suffix(coord_unit)),
      fill = fill_name,
      caption = if (anyNA(map$value_display)) "Grey cells are missing values." else NULL)
  p <- p + if (diverging) afs_div_scale(fill_name, map$value_display) else afs_seq_scale(fill_name)
  if (show_data) p <- p + ggplot2::geom_point(shape = 21, fill = NA, size = 1.2, stroke = 0.3)
  if (coord == "grid") p <- p + ggplot2::scale_y_reverse()
  attr(p, "afs_heatmap_data") <- tibble::as_tibble(map)
  attr(p, "afs_heatmap_scale") <- scale
  attr(p, "afs_heatmap_statistic") <- statistic
  afs_attach_plot(p, map, paste0("Field heatmap of ", fill_name, " (", statistic, ", ", scale, " scale)."),
                  if (diverging) "diverging (centred at zero)" else "sequential (viridis)")
}
