#' Diagnose large-scale directional field trend
#'
#' @param x `afs_data` or `afs_model`.
#' @param model Optional design-aware baseline. Its residuals become the target.
#' @param response Optional raw response/variable name when working without a baseline.
#' @param coordinates `"rowcol"` or `"xy"`.
#' @param degree Polynomial degree 1 or 2.
#' @param smooth Use an optional `mgcv::gam` diagnostic smoother.
#' @param adjust_design Require residual/design adjustment rather than raw-response trend.
#' @param ... Additional arguments passed to `mgcv::gam` when `smooth=TRUE`.
#' @return An S3 `afs_trend` object containing the fitted diagnostic model, surface data, and summary.
#' @examples
#' d <- data.frame(plot=1:12,row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=1:12)
#' x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
#' afs_trend(x, response="y", adjust_design=FALSE)
#' afs_trend(x, response="y", degree=2, adjust_design=FALSE)
#' \dontrun{afs_trend(x, response="y", smooth=TRUE, adjust_design=FALSE)}
#' @export
afs_trend <- function(x, model = NULL, response = NULL, coordinates = c("rowcol", "xy"),
                      degree = c(1, 2), smooth = FALSE, adjust_design = TRUE, ...) {
  coordinates <- afs_match(coordinates, c("rowcol", "xy"), "coordinates")
  degree <- as.integer(afs_match(as.character(degree), c("1", "2"), "degree"))
  afs_assert_flag(smooth, "smooth"); afs_assert_flag(adjust_design, "adjust_design")
  if (afs_is_model(x) && is.null(model)) model <- x
  if (adjust_design && is.null(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "`adjust_design = TRUE` requires a design-aware `afs_model`; set it to FALSE only for explicitly exploratory raw-data trend screening.")
  target <- afs_model_target(x, model = model, variable = response, require_adjusted = adjust_design)
  dat <- target$data; co <- afs_coord_data(dat, coordinates)
  dd <- data.frame(.afs_target = target$values, .afs_x = co$.afs_x, .afs_y = co$.afs_y)
  dd <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd) < 6L) afs_abort("AFS_E_COORDINATE_INVALID", "At least six complete observations are required for directional trend diagnosis.")
  if (smooth) {
    if (!requireNamespace("mgcv", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "`smooth = TRUE` requires the optional package `mgcv`.")
    fit <- mgcv::gam(.afs_target ~ s(.afs_x, .afs_y), data = dd, ...)
    pv <- tryCatch(summary(fit)$s.table[1, "p-value"], error = function(e) NA_real_)
    method <- "mgcv::gam 2D diagnostic smoother"
  } else {
    if (degree == 1L) form <- .afs_target ~ .afs_x + .afs_y
    else form <- .afs_target ~ .afs_x + .afs_y + I(.afs_x^2) + I(.afs_y^2) + I(.afs_x * .afs_y)
    fit <- stats::lm(form, data = dd)
    a <- stats::anova(fit)
    pv <- tryCatch(stats::pf(summary(fit)$fstatistic[1], summary(fit)$fstatistic[2], summary(fit)$fstatistic[3], lower.tail = FALSE), error = function(e) NA_real_)
    method <- paste0("polynomial degree ", degree)
  }
  dd$.afs_fitted <- as.numeric(stats::fitted(fit))
  out <- structure(list(fit = fit, data = tibble::as_tibble(dd), target = target$label, adjusted = target$adjusted, coordinates = coordinates, degree = degree, smooth = smooth, summary = tibble::tibble(method = method, n = nrow(dd), r_squared = tryCatch(summary(fit)$r.squared, error = function(e) NA_real_), p_value = pv)), class = "afs_trend")
  out
}
