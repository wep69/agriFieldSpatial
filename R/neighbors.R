#' Inspect field-neighborhood geometry
#'
#' Builds a symmetric physical adjacency graph for exploratory diagnostics. No
#' spatial covariance parameter is estimated.
#'
#' @param x `afs_data` or `AfsField`.
#' @param neighbors Neighborhood rule: rook, queen, distance, or k-nearest.
#' @param distance Positive metric/grid radius for distance neighbors.
#' @param k Positive number of nearest neighbors.
#' @param plot_id Optional focal plot identifier.
#' @param return_graph Return an `afs_neighbor_map` bundle; if `FALSE`, return only the plot.
#' @param ... Optional `title`.
#' @return An S3 `afs_neighbor_map` with `$plot`, sparse `$adjacency`, `$edges`, and `$data`, or a ggplot.
#' @examples
#' d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),trt=rep(letters[1:3],3),y=1:9)
#' x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
#' afs_neighbor_map(x, "rook")
#' afs_neighbor_map(x, "queen", plot_id="5")
#' \dontrun{afs_neighbor_map(x, "distance", distance=2)}
#' @export
afs_neighbor_map <- function(x, neighbors = c("rook", "queen", "distance", "k"),
                             distance = NULL, k = NULL, plot_id = NULL,
                             return_graph = TRUE, ...) {
  neighbors <- afs_match(neighbors, c("rook", "queen", "distance", "k"), "neighbors")
  afs_assert_flag(return_graph, "return_graph")
  if (inherits(x, "afs_data")) {
    dat <- x; roles <- attr(dat, "afs_roles", exact = TRUE); ids <- as.character(dat[[roles$plot_id]])
    rr <- if (is.null(roles$row)) rep(NA_real_, nrow(dat)) else as.numeric(dat[[roles$row]])
    cc <- if (is.null(roles$col)) rep(NA_real_, nrow(dat)) else as.numeric(dat[[roles$col]])
    xx <- if (is.null(roles$x)) rep(NA_real_, nrow(dat)) else as.numeric(dat[[roles$x]])
    yy <- if (is.null(roles$y)) rep(NA_real_, nrow(dat)) else as.numeric(dat[[roles$y]])
  } else if (afs_is_s7(x, AfsField)) {
    md <- afs_prop(x, "metadata"); ids <- as.character(md$plot_id %||% seq_along(afs_prop(x, "row")))
    rr <- afs_prop(x, "row") %||% rep(NA_real_, length(ids)); cc <- afs_prop(x, "col") %||% rep(NA_real_, length(ids))
    xx <- afs_prop(x, "x") %||% rep(NA_real_, length(ids)); yy <- afs_prop(x, "y") %||% rep(NA_real_, length(ids))
  } else afs_abort("AFS_E_ARGUMENT", "`x` must be `afs_data` or `AfsField`.")
  n <- length(ids)
  if (n < 2L) afs_abort("AFS_E_COORDINATE_INVALID", "At least two plots are required to construct a neighborhood graph.")

  use_metric <- neighbors %in% c("distance", "k") && all(is.finite(xx)) && all(is.finite(yy))
  if (neighbors %in% c("rook", "queen") && (!all(is.finite(rr)) || !all(is.finite(cc)))) {
    afs_abort("AFS_E_COORDINATE_INVALID", "Rook/queen neighborhoods require complete row/column positions.")
  }
  px <- if (use_metric) xx else cc; py <- if (use_metric) yy else rr
  if (!all(is.finite(px)) || !all(is.finite(py))) afs_abort("AFS_E_COORDINATE_INVALID", "The selected neighborhood rule requires complete usable coordinates.")
  if (anyDuplicated(paste(signif(px, 14), signif(py, 14), sep = "::"))) afs_abort("AFS_E_DUPLICATE_CELL", "Multiple plots occupy the same declared location.")
  A <- matrix(0, n, n, dimnames = list(ids, ids))
  dx <- abs(outer(px, px, "-")); dy <- abs(outer(py, py, "-"))
  if (neighbors == "rook") A[(dx + dy) == 1] <- 1
  if (neighbors == "queen") A[pmax(dx, dy) == 1 & (dx + dy) > 0] <- 1
  if (neighbors == "distance") {
    if (is.null(distance) || !is.numeric(distance) || length(distance) != 1L || !is.finite(distance) || distance <= 0) afs_abort("AFS_E_ARGUMENT", "`distance` must be a positive finite scalar.")
    dd <- sqrt(dx^2 + dy^2); A[dd > 0 & dd <= distance] <- 1
  }
  if (neighbors == "k") {
    if (is.null(k) || !is.numeric(k) || length(k) != 1L || is.na(k) || k < 1 || k != as.integer(k) || k >= n) afs_abort("AFS_E_ARGUMENT", "`k` must be an integer from 1 to number_of_plots - 1.")
    dd <- sqrt(dx^2 + dy^2); diag(dd) <- Inf
    for (i in seq_len(n)) A[i, order(dd[i, ], na.last = NA)[seq_len(k)]] <- 1
    A <- (A + t(A) > 0) * 1
  }
  diag(A) <- 0
  A <- (A + t(A) > 0) * 1
  if (!any(A)) afs_abort("AFS_E_COORDINATE_INVALID", "The selected neighborhood rule produced no connected plot pairs.")

  ij <- which(A != 0 & upper.tri(A), arr.ind = TRUE)
  edges <- data.frame(from = ids[ij[,1]], to = ids[ij[,2]], x = px[ij[,1]], y = py[ij[,1]], xend = px[ij[,2]], yend = py[ij[,2]], stringsAsFactors = FALSE)
  nodes <- data.frame(plot_id = ids, x = px, y = py, degree = rowSums(A), focal = if (is.null(plot_id)) FALSE else ids %in% as.character(plot_id), stringsAsFactors = FALSE)
  if (!is.null(plot_id) && !as.character(plot_id) %in% ids) afs_abort("AFS_E_ARGUMENT", "`plot_id` was not found in the field.")
  dots <- list(...)
  nodes$edge <- px %in% range(px) | py %in% range(py)
  p <- ggplot2::ggplot(nodes, ggplot2::aes(x = x, y = y)) +
    ggplot2::geom_segment(data = edges, ggplot2::aes(x = x, y = y, xend = xend, yend = yend), inherit.aes = FALSE, linewidth = 0.35, colour = "grey60") +
    ggplot2::geom_point(ggplot2::aes(size = degree, shape = focal, colour = degree)) +
    ggplot2::scale_colour_gradientn(name = "Degree", colours = .afs_pal_seq) +
    ggplot2::coord_equal() + theme_afs() +
    ggplot2::labs(title = afs_plot_title(dots, paste0("Neighbourhood graph (", neighbors, ")")),
      subtitle = paste0(nrow(edges), " edges; ", sum(nodes$edge), " edge plots on the field boundary (see $data$edge)"),
      x = if (use_metric) "x" else "Column", y = if (use_metric) "y" else "Row",
      size = "Degree", shape = "Focal",
      caption = "Degree is encoded by both size and viridis colour (redundant encoding).")
  if (!use_metric) p <- p + ggplot2::scale_y_reverse()
  p <- afs_attach_plot(p, nodes,
    paste0("Neighbourhood graph with ", nrow(edges), " edges; point size/colour is plot degree."),
    "sequential (viridis)")
  sp <- Matrix::Matrix(A, sparse = TRUE)
  out <- structure(list(plot = p, adjacency = sp, edges = tibble::as_tibble(edges), data = tibble::as_tibble(nodes), rule = neighbors, distance = distance, k = k), class = "afs_neighbor_map")
  if (return_graph) out else p
}
