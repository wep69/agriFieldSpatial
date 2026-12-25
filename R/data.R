#' Create canonical agricultural field-trial data
#'
#' Constructs the non-destructive `afs_data` object used throughout
#' `agriFieldSpatial`. Observed values are preserved exactly (including the
#' supplied row order); no imputation, smoothing, spatial correction, or
#' outlier deletion is performed. The retained SHA-256 `afs_hash` is computed
#' over rows sorted by `plot_id`, so the same plots supplied in a different
#' row order have the identical data identity.
#'
#' @param data A data frame or tibble.
#' @param response,plot_id Single column names.
#' @param row,col,x,y Optional field-position columns.
#' @param block,replicate,treatment,genotype,check,subplot Optional design-role columns.
#' @param units Measurement units as a named list or named character vector
#'   with canonical keys `response` (e.g. `"Mg ha-1"`) and
#'   `coordinate_units` (e.g. `"m"`); `coordinates`/`coordinate` are accepted
#'   aliases for `coordinate_units`. Declared units travel into figure axes
#'   and legends; undeclared units are shown as undeclared, never guessed.
#' @param metadata Named provenance metadata.
#' @param strict If `TRUE`, structural violations stop construction.
#' @return An S3 `afs_data` tibble with linked `AfsField`, role registry, and SHA-256 schema hash.
#' @examples
#' d <- data.frame(plot = paste0("P", 1:6), row = rep(1:2, each = 3),
#'   col = rep(1:3, 2), trt = rep(c("A","B","C"), 2), yield = c(5,6,7,6,7,8))
#' x <- afs_data(d, response = "yield", plot_id = "plot", row = "row", col = "col", treatment = "trt")
#' x
#' \dontrun{afs_data(transform(d, plot = "P1"), "yield", "plot", row = "row", col = "col")}
#' afs_field_map(x, fill = "trt")
#' @export

afs_data <- function(data, response, plot_id, row = NULL, col = NULL, x = NULL, y = NULL,
                     block = NULL, replicate = NULL, treatment = NULL, genotype = NULL,
                     check = NULL, subplot = NULL, units = NULL, metadata = list(),
                     strict = TRUE) {
  afs_assert_flag(strict, "strict")
  if (!is.data.frame(data)) afs_abort("AFS_E_ARGUMENT", "`data` must be a data.frame, tibble, or point `sf` object.")
  sf_crs <- NULL
  if (inherits(data, "sf") && is.null(row) && is.null(col) && is.null(x) && is.null(y)) {
    if (!requireNamespace("sf", quietly = TRUE)) afs_abort("AFS_E_BACKEND_CAPABILITY", "An `sf` object was supplied but the optional `sf` package is not available.")
    coords <- tryCatch(sf::st_coordinates(data), error = function(e) NULL)
    if (is.null(coords) || nrow(coords) != nrow(data) || ncol(coords) < 2L) afs_abort("AFS_E_COORDINATE_INVALID", "Automatic `sf` extraction in release 0.4.0 requires one POINT coordinate pair per row.")
    x_name <- afs_unique_colname(data, ".afs_x")
    data[[x_name]] <- as.numeric(coords[,1])
    y_name <- afs_unique_colname(data, ".afs_y")
    data[[y_name]] <- as.numeric(coords[,2])
    x <- x_name; y <- y_name
    sf_crs <- tryCatch(sf::st_crs(data), error = function(e) NULL)
  }
  data <- tibble::as_tibble(data)
  response <- afs_col(data, response, "response", TRUE)
  plot_id <- afs_col(data, plot_id, "plot_id", TRUE)
  row <- afs_col(data, row, "row"); col <- afs_col(data, col, "col")
  x <- afs_col(data, x, "x"); y <- afs_col(data, y, "y")
  block <- afs_col(data, block, "block"); replicate <- afs_col(data, replicate, "replicate")
  treatment <- afs_col(data, treatment, "treatment"); genotype <- afs_col(data, genotype, "genotype")
  check <- afs_col(data, check, "check"); subplot <- afs_col(data, subplot, "subplot")

  pid <- data[[plot_id]]
  invisible(vctrs::vec_size(pid))
  if (anyNA(pid) || any(!nzchar(as.character(pid)))) afs_abort("AFS_E_DUPLICATE_PLOT_ID", "`plot_id` contains missing or empty identifiers.")
  if (anyDuplicated(pid)) afs_abort("AFS_E_DUPLICATE_PLOT_ID", "`plot_id` must identify one experimental unit exactly once; duplicated IDs were found.")
  yy <- data[[response]]
  if (!is.numeric(yy)) afs_abort("AFS_E_ARGUMENT", "The response must be numeric in release 0.4.0.")
  if (any(!is.finite(yy[!is.na(yy)]))) afs_abort("AFS_E_ARGUMENT", "Observed response values must be finite or NA.")
  if (xor(is.null(row), is.null(col))) afs_abort("AFS_E_COORDINATE_INVALID", "Supply both `row` and `col`, or neither.")
  if (xor(is.null(x), is.null(y))) afs_abort("AFS_E_COORDINATE_INVALID", "Supply both `x` and `y`, or neither.")
  if (is.null(row) && is.null(x)) afs_abort("AFS_E_COORDINATE_INVALID", "A valid row/column grid or finite metric x/y coordinates are required.")
  grid_valid <- !is.null(row) && any(!is.na(data[[row]]) & !is.na(data[[col]]))
  xy_valid <- !is.null(x) && any(is.finite(data[[x]]) & is.finite(data[[y]]))
  if (!grid_valid && !xy_valid) afs_abort("AFS_E_COORDINATE_INVALID", "At least one complete row/column or finite x/y coordinate pair is required.")
  if (!is.null(row)) {
    if (!is.numeric(data[[row]]) || !is.numeric(data[[col]])) afs_abort("AFS_E_COORDINATE_INVALID", "`row` and `col` must be numeric/integer field indices in release 0.4.0.")
    if (any(!is.finite(data[[row]][!is.na(data[[row]])])) || any(!is.finite(data[[col]][!is.na(data[[col]])]))) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column indices must be finite or NA.")
    if (any(abs(data[[row]][!is.na(data[[row]])] - round(data[[row]][!is.na(data[[row]])])) > 1e-10) || any(abs(data[[col]][!is.na(data[[col]])] - round(data[[col]][!is.na(data[[col]])])) > 1e-10)) afs_abort("AFS_E_COORDINATE_INVALID", "`row` and `col` must be integer-valued field indices in release 0.4.0.")
    ok <- !is.na(data[[row]]) & !is.na(data[[col]])
    key <- paste(data[[row]][ok], data[[col]][ok], sep = "::")
    if (anyDuplicated(key)) afs_abort("AFS_E_DUPLICATE_CELL", "Two or more observed plots map to the same row/column field cell.")
  }
  if (!is.null(x)) {
    if (!is.numeric(data[[x]]) || !is.numeric(data[[y]])) afs_abort("AFS_E_COORDINATE_INVALID", "Metric `x` and `y` coordinates must be numeric.")
    xx <- data[[x]]; yy2 <- data[[y]]
    if (any(!is.finite(xx[!is.na(xx)])) || any(!is.finite(yy2[!is.na(yy2)]))) afs_abort("AFS_E_COORDINATE_INVALID", "Metric coordinates must be finite or NA.")
    ok <- !is.na(xx) & !is.na(yy2)
    key <- paste(signif(xx[ok], 14), signif(yy2[ok], 14), sep = "::")
    if (anyDuplicated(key)) afs_abort("AFS_E_DUPLICATE_CELL", "Two or more observed plots map to the same metric coordinate.")
  }
  if (!is.null(treatment) && !is.null(genotype) && identical(treatment, genotype)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "The same column cannot be declared simultaneously as treatment and genotype.")
  }

  roles <- list(response = response, plot_id = plot_id, row = row, col = col, x = x, y = y,
                block = block, replicate = replicate, treatment = treatment,
                genotype = genotype, check = check, subplot = subplot)
  # Normalise units to a named list with canonical keys so a named character
  # vector is not silently ignored and alias keys do not rely on partial
  # matching of `$`.
  if (is.character(units) && !is.null(names(units)) && any(nzchar(names(units))))
    units <- as.list(units)
  if (is.list(units)) {
    if (is.null(units[["coordinate_units"]]))
      units[["coordinate_units"]] <- units[["coordinates"]] %||% units[["coordinate"]] %||% NULL
  }
  coordinate_units <- NULL
  if (is.list(units)) coordinate_units <- units[["coordinate_units"]] %||% NULL
  field_grid <- data.frame(
    plot_id = as.character(pid),
    row = if (is.null(row)) rep(NA_real_, nrow(data)) else data[[row]],
    col = if (is.null(col)) rep(NA_real_, nrow(data)) else data[[col]],
    x = if (is.null(x)) rep(NA_real_, nrow(data)) else data[[x]],
    y = if (is.null(y)) rep(NA_real_, nrow(data)) else data[[y]],
    stringsAsFactors = FALSE
  )
  field_metadata <- c(list(plot_id = as.character(pid), grid = field_grid, source_columns = roles), metadata)
  # Identity hashes are row-order invariant: hash the same plots sorted by
  # plot_id, so permuting input rows never changes data/field identity.
  canon <- afs_canonical_order(pid)
  field <- AfsField(
    field_id = paste0("field-", substr(afs_hash(list(
      plot_id = as.character(pid)[canon],
      row = if (is.null(row)) NULL else data[[row]][canon],
      col = if (is.null(col)) NULL else data[[col]][canon],
      x = if (is.null(x)) NULL else data[[x]][canon],
      y = if (is.null(y)) NULL else data[[y]][canon])), 1L, 12L)),
    row = if (is.null(row)) NULL else data[[row]],
    col = if (is.null(col)) NULL else data[[col]],
    x = if (is.null(x)) NULL else data[[x]],
    y = if (is.null(y)) NULL else data[[y]],
    plot_width = NULL, plot_length = NULL,
    coordinate_units = coordinate_units, orientation = NULL, crs = sf_crs,
    missing_cells = afs_empty_df(), metadata = field_metadata
  )
  canon_df <- as.data.frame(data)[canon, , drop = FALSE]
  rownames(canon_df) <- NULL
  schema_hash <- afs_hash(list(data = canon_df, roles = roles, units = units, metadata = metadata))
  class(data) <- unique(c("afs_data", class(data)))
  attr(data, "afs_field") <- field
  attr(data, "afs_roles") <- roles
  attr(data, "afs_response") <- response
  attr(data, "afs_plot_id") <- plot_id
  attr(data, "afs_units") <- units
  attr(data, "afs_metadata") <- metadata
  attr(data, "afs_fixed_random_policy") <- list(fixed = NULL, random = NULL)
  attr(data, "afs_hash") <- schema_hash
  data
}
