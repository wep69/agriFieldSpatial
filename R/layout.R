#' Define field geometry and lattice semantics
#'
#' @param x An `afs_data` object or raw data frame.
#' @param row,col,x_coord,y_coord Column names when `x` is raw data.
#' @param plot_width,plot_length Optional positive plot dimensions.
#' @param orientation Optional physical orientation metadata.
#' @param serpentine Whether acquisition order alternates by row. This never changes physical neighbors.
#' @param holes Optional data frame with `row` and `col` for non-planted cells.
#' @param strict If `TRUE`, invalid geometry stops construction.
#' @return An `AfsField` S7 object containing grid metadata and a sparse rook-adjacency matrix when a lattice is available.
#' @examples
#' d <- data.frame(plot = 1:12, row = rep(1:3, each=4), col = rep(1:4, 3), y = rnorm(12))
#' x <- afs_data(d, "y", "plot", row="row", col="col")
#' f <- afs_layout(x, plot_width=1.5, plot_length=5, orientation="north-south")
#' f
#' \dontrun{afs_layout(x, plot_width=-1, plot_length=5)}
#' afs_field_map(f)
#' @export

afs_layout <- function(x, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL,
                       plot_width = NULL, plot_length = NULL, orientation = NULL,
                       serpentine = FALSE, holes = NULL, strict = TRUE) {
  afs_assert_flag(serpentine, "serpentine"); afs_assert_flag(strict, "strict")
  if (inherits(x, "afs_data")) {
    dat <- x
    roles <- attr(dat, "afs_roles", exact = TRUE)
    row <- row %||% roles$row; col <- col %||% roles$col
    x_coord <- x_coord %||% roles$x; y_coord <- y_coord %||% roles$y
    pid_col <- roles$plot_id
    units <- attr(dat, "afs_units", exact = TRUE)
    source_crs <- afs_prop(attr(dat, "afs_field", exact = TRUE), "crs")
  } else if (is.data.frame(x)) {
    dat <- tibble::as_tibble(x); pid_col <- NULL; units <- NULL; source_crs <- NULL
    row <- afs_col(dat, row, "row"); col <- afs_col(dat, col, "col")
    x_coord <- afs_col(dat, x_coord, "x_coord"); y_coord <- afs_col(dat, y_coord, "y_coord")
  } else {
    afs_abort("AFS_E_ARGUMENT", "`x` must be `afs_data` or a data.frame.")
  }
  if (xor(is.null(row), is.null(col)) || xor(is.null(x_coord), is.null(y_coord))) afs_abort("AFS_E_COORDINATE_INVALID", "Coordinates must be supplied in complete row/column or x/y pairs.")
  if (is.null(row) && is.null(x_coord)) afs_abort("AFS_E_COORDINATE_INVALID", "A valid row/column grid or finite metric x/y coordinates are required.")
  if (!is.null(plot_width) && (length(plot_width)!=1L || !is.finite(plot_width) || plot_width <= 0)) afs_abort("AFS_E_COORDINATE_INVALID", "`plot_width` must be a positive finite scalar.")
  if (!is.null(plot_length) && (length(plot_length)!=1L || !is.finite(plot_length) || plot_length <= 0)) afs_abort("AFS_E_COORDINATE_INVALID", "`plot_length` must be a positive finite scalar.")
  rr <- if (is.null(row)) NULL else dat[[row]]; cc <- if (is.null(col)) NULL else dat[[col]]
  xx <- if (is.null(x_coord)) NULL else dat[[x_coord]]; yy <- if (is.null(y_coord)) NULL else dat[[y_coord]]
  if (!is.null(rr) && (!is.numeric(rr) || !is.numeric(cc))) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column coordinates must be numeric/integer indices in release 0.4.0.")
  if (!is.null(rr) && (any(!is.finite(rr[!is.na(rr)])) || any(!is.finite(cc[!is.na(cc)])))) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column coordinates must be finite or NA.")
  if (!is.null(rr) && (any(abs(rr[!is.na(rr)] - round(rr[!is.na(rr)])) > 1e-10) || any(abs(cc[!is.na(cc)] - round(cc[!is.na(cc)])) > 1e-10))) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column coordinates must be integer-valued indices in release 0.4.0.")
  if (!is.null(xx) && (!is.numeric(xx) || !is.numeric(yy))) afs_abort("AFS_E_COORDINATE_INVALID", "Metric x/y coordinates must be numeric.")
  if (!is.null(xx) && (any(!is.finite(xx[!is.na(xx)])) || any(!is.finite(yy[!is.na(yy)])))) afs_abort("AFS_E_COORDINATE_INVALID", "Metric x/y coordinates must be finite or NA.")
  grid_valid <- !is.null(rr) && any(!is.na(rr) & !is.na(cc))
  xy_valid <- !is.null(xx) && any(is.finite(xx) & is.finite(yy))
  if (!grid_valid && !xy_valid) afs_abort("AFS_E_COORDINATE_INVALID", "At least one complete row/column or finite x/y coordinate pair is required.")
  if (!is.null(rr)) {
    ok <- !is.na(rr) & !is.na(cc); key <- paste(rr[ok], cc[ok], sep="::")
    if (anyDuplicated(key)) afs_abort("AFS_E_DUPLICATE_CELL", "Two or more observed plots map to the same field cell.")
  }
  if (!is.null(xx)) {
    ok <- !is.na(xx) & !is.na(yy); key <- paste(signif(xx[ok],14), signif(yy[ok],14), sep="::")
    if (anyDuplicated(key)) afs_abort("AFS_E_DUPLICATE_CELL", "Two or more observed plots map to the same metric coordinate.")
  }

  if (is.null(xx) && !is.null(rr) && !is.null(plot_width) && !is.null(plot_length)) {
    xx <- (as.numeric(cc) - min(as.numeric(cc), na.rm=TRUE)) * plot_width + plot_width/2
    yy <- (as.numeric(rr) - min(as.numeric(rr), na.rm=TRUE)) * plot_length + plot_length/2
  }
  h <- afs_empty_df()
  if (!is.null(holes)) {
    if (!is.data.frame(holes) || !all(c("row","col") %in% names(holes))) afs_abort("AFS_E_COORDINATE_INVALID", "`holes` must be a data frame with columns `row` and `col`.")
    if (is.null(rr)) afs_abort("AFS_E_COORDINATE_INVALID", "`holes` require row/column lattice coordinates.")
    if (!is.numeric(holes$row) || !is.numeric(holes$col) || anyNA(holes$row) || anyNA(holes$col) ||
        any(!is.finite(holes$row)) || any(!is.finite(holes$col)) ||
        any(abs(holes$row - round(holes$row)) > 1e-10) || any(abs(holes$col - round(holes$col)) > 1e-10)) {
      afs_abort("AFS_E_COORDINATE_INVALID", "Declared holes must have finite, non-missing, integer-valued `row` and `col` coordinates.")
    }
    hk <- paste(holes$row, holes$col, sep="::")
    if (anyDuplicated(hk)) afs_abort("AFS_E_COORDINATE_INVALID", "Declared holes contain duplicated row/column cells.")
    ok <- !is.na(rr) & !is.na(cc); obs <- paste(rr[ok], cc[ok], sep="::")
    if (any(hk %in% obs)) afs_abort("AFS_E_COORDINATE_INVALID", "A declared hole coincides with an observed plot.")
    h <- as.data.frame(holes[,c("row","col"),drop=FALSE])
  }

  adjacency <- NULL
  if (!is.null(rr)) {
    n <- length(rr); ii <- integer(); jj <- integer()
    observed_idx <- which(!is.na(rr) & !is.na(cc))
    key_index <- setNames(observed_idx, paste(rr[observed_idx], cc[observed_idx], sep = "::"))
    for (i in observed_idx) {
      nbr <- c(paste(rr[i]-1, cc[i], sep="::"), paste(rr[i]+1, cc[i], sep="::"),
               paste(rr[i], cc[i]-1, sep="::"), paste(rr[i], cc[i]+1, sep="::"))
      hit <- unname(key_index[nbr]); hit <- hit[!is.na(hit)]
      if (length(hit)) { ii <- c(ii, rep.int(i,length(hit))); jj <- c(jj, hit) }
    }
    adjacency <- Matrix::sparseMatrix(i=ii, j=jj, x=1, dims=c(n,n), symmetric=FALSE)
    adjacency <- (adjacency + Matrix::t(adjacency)) > 0
  }
  acquisition_order <- seq_len(nrow(dat))
  if (serpentine && !is.null(rr)) {
    o <- order(rr, cc); byrow <- split(o, rr[o]);
    acquisition_order <- unlist(Map(function(idx, k) if (k %% 2L == 0L) rev(idx) else idx, byrow, seq_along(byrow)), use.names=FALSE)
  }
  coord_units <- NULL
  if (is.list(units)) coord_units <- units$coordinate_units %||% units$coordinate %||% NULL
  plot_id <- if (!is.null(pid_col)) as.character(dat[[pid_col]]) else as.character(seq_len(nrow(dat)))
  n_grid <- nrow(dat)
  grid <- data.frame(
    plot_id = plot_id,
    row = if (is.null(rr)) rep(NA_real_, n_grid) else rr,
    col = if (is.null(cc)) rep(NA_real_, n_grid) else cc,
    x = if (is.null(xx)) rep(NA_real_, n_grid) else xx,
    y = if (is.null(yy)) rep(NA_real_, n_grid) else yy,
    stringsAsFactors = FALSE
  )
  AfsField(
    field_id = paste0("field-", substr(afs_hash(list(plot_id,rr,cc,xx,yy,h)),1,12)),
    row=rr, col=cc, x=xx, y=yy, plot_width=plot_width, plot_length=plot_length,
    coordinate_units=coord_units, orientation=orientation, crs=source_crs,
    missing_cells=h,
    metadata=list(plot_id=plot_id, grid=grid, holes=h, serpentine=serpentine,
                  acquisition_order=acquisition_order, adjacency=adjacency)
  )
}
