#' Map residuals on the preserved field geometry
#'
#' @param model An `afs_model` fitted through `agriFieldSpatial`.
#' @param type Residual type: conditional, marginal, pearson, standardized, or DHARMa.
#' @param flag Optional logical vector of plot flags or column name in the canonical data.
#' @param ... Optional `title`.
#' @return A `ggplot2` residual map with preserved plot IDs and residual metadata.
#' @examples
#' d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=1:12+rnorm(12))
#' x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
#' des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
#' m <- afs_fit_classical(y ~ block + trt, x, des)
#' afs_residual_map(m)
#' afs_residual_map(m, type="standardized")
#' \dontrun{afs_residual_map(m, type="dharma")}
#' @export
afs_residual_map <- function(model, type = c("conditional", "marginal", "pearson", "standardized", "dharma"), flag = NULL, ...) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "Residual mapping requires an `afs_model` fitted through `agriFieldSpatial` so plot IDs and geometry are preserved.")
  type <- afs_match(type, c("conditional", "marginal", "pearson", "standardized", "dharma"), "type")
  dat <- model$data; roles <- attr(dat, "afs_roles", exact = TRUE)
  rr <- roles$row; cc <- roles$col; xx <- roles$x; yy <- roles$y
  coord <- if (!is.null(rr) && !is.null(cc)) "grid" else "metric"
  vals <- afs_model_residuals(model, type)
  pid <- as.character(dat[[roles$plot_id]])
  map <- data.frame(plot_id = pid, residual = vals,
                    x = if (coord == "grid") as.numeric(dat[[cc]]) else as.numeric(dat[[xx]]),
                    y = if (coord == "grid") as.numeric(dat[[rr]]) else as.numeric(dat[[yy]]),
                    stringsAsFactors = FALSE)
  map$flag <- FALSE
  if (!is.null(flag)) {
    if (is.character(flag) && length(flag) == 1L && flag %in% names(dat)) flag <- dat[[flag]]
    if (!is.logical(flag) || length(flag) != nrow(dat) || anyNA(flag)) afs_abort("AFS_E_ARGUMENT", "`flag` must be a non-missing logical vector with one value per plot or a logical column name.")
    map$flag <- flag
  }
  if (anyDuplicated(paste(map$x, map$y, sep = "::"))) afs_abort("AFS_E_DUPLICATE_CELL", "A residual map cannot be constructed while multiple plots occupy the same declared location.")
  dots <- list(...)
  coord_unit <- afs_coord_unit(dat)
  fill_name <- paste(type, "residual")
  p <- ggplot2::ggplot(map, ggplot2::aes(x = x, y = y, fill = residual)) +
    ggplot2::geom_tile(linewidth = 0.25, colour = "grey70") +
    ggplot2::coord_equal() + theme_afs() +
    ggplot2::labs(title = afs_plot_title(dots, "Residual map"),
      subtitle = paste0("Residual type: ", type, "; engine: ", model$engine,
                        "; diverging palette centred at zero (symmetric limits)"),
      x = if (coord == "grid") "Column" else paste0("x", afs_unit_suffix(coord_unit)),
      y = if (coord == "grid") "Row" else paste0("y", afs_unit_suffix(coord_unit)),
      fill = fill_name,
      caption = paste0(if (any(map$flag)) "Circled plots are flagged. " else "",
                       if (anyNA(map$residual)) "Grey cells are missing residuals." else "")) +
    afs_div_scale(fill_name, map$residual)
  if (coord == "grid") p <- p + ggplot2::scale_y_reverse()
  if (any(map$flag)) p <- p + ggplot2::geom_point(data = map[map$flag, , drop = FALSE], shape = 21, fill = NA, size = 4, stroke = 1)
  attr(p, "afs_residual_data") <- tibble::as_tibble(map)
  attr(p, "afs_residual_type") <- type
  afs_attach_plot(p, map, paste0("Map of ", fill_name, "s; blue is negative, red is positive, white is zero."),
                  "diverging (centred at zero)")
}
