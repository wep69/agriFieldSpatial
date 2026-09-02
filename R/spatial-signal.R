#' Summarize exploratory residual spatial signal
#'
#' Combines several diagnostics descriptively. It does not manufacture a single
#' omnibus p-value and it does not force a spatial model when evidence is weak.
#'
#' @param x `afs_data` or `afs_model`.
#' @param model Optional design-aware baseline.
#' @param variable Optional explicitly exploratory raw variable.
#' @param tests Any of `moran`, `variogram`, `trend`, and `rowcol`.
#' @param permutations Moran permutation count.
#' @param seed Optional seed.
#' @param alpha Diagnostic reference level.
#' @param ... Passed to neighborhood diagnostics.
#' @return An S3 `afs_spatial_signal` object with component results and a descriptive evidence count.
#' @examples
#' d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=1:12+rnorm(12))
#' x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
#' des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
#' m <- afs_fit_classical(y ~ block + trt, x, des)
#' afs_spatial_signal(m, permutations=99, seed=7)
#' afs_spatial_signal(x, variable="y", tests=c("moran","trend"), permutations=99, seed=7)
#' \dontrun{afs_spatial_signal(m, tests=c("moran","variogram","trend","rowcol"), permutations=999)}
#' @export
afs_spatial_signal <- function(x, model = NULL, variable = NULL,
                               tests = c("moran", "variogram", "trend", "rowcol"),
                               permutations = 999, seed = NULL, alpha = 0.05, ...) {
  allowed <- c("moran", "variogram", "trend", "rowcol")
  if (!is.character(tests) || !length(tests) || any(!tests %in% allowed)) afs_abort("AFS_E_ARGUMENT", paste0("`tests` must contain: ", paste(allowed, collapse = ", "), "."))
  if (!is.numeric(alpha) || length(alpha) != 1L || !is.finite(alpha) || alpha <= 0 || alpha >= 1) afs_abort("AFS_E_ARGUMENT", "`alpha` must be between 0 and 1.")
  if (afs_is_model(x) && is.null(model)) model <- x
  target <- afs_model_target(x, model = model, variable = variable, require_adjusted = is.null(variable))
  dat <- target$data; z <- target$values
  comp <- list(); evidence <- logical(); notes <- character()

  if ("moran" %in% tests) {
    mo <- afs_moran(dat, variable = if (is.null(model)) variable else NULL, model = model, permutations = permutations, seed = seed, ...)
    comp$moran <- mo; evidence["moran"] <- is.finite(mo$p_value) && mo$p_value < alpha
  }
  if ("trend" %in% tests) {
    tr <- afs_trend(if (is.null(model)) dat else model, model = model, response = if (is.null(model)) variable else NULL, adjust_design = !is.null(model))
    comp$trend <- tr; evidence["trend"] <- is.finite(tr$summary$p_value[[1]]) && tr$summary$p_value[[1]] < alpha
  }
  roles <- attr(dat, "afs_roles", exact = TRUE)
  if ("rowcol" %in% tests) {
    if (is.null(roles$row) || is.null(roles$col)) {
      notes <- c(notes, "rowcol skipped: row/column coordinates unavailable")
      evidence["rowcol"] <- FALSE
    } else {
      dd <- data.frame(z = z, row = factor(dat[[roles$row]]), col = factor(dat[[roles$col]]))
      dd <- dd[stats::complete.cases(dd), , drop = FALSE]
      fit_rc <- stats::lm(z ~ row + col, data = dd)
      fs <- summary(fit_rc)$fstatistic
      pv <- if (length(fs) == 3L) stats::pf(fs[1], fs[2], fs[3], lower.tail = FALSE) else NA_real_
      comp$rowcol <- tibble::tibble(n = nrow(dd), r_squared = summary(fit_rc)$r.squared, p_value = pv)
      evidence["rowcol"] <- is.finite(pv) && pv < alpha
    }
  }
  if ("variogram" %in% tests) {
    vg <- afs_variogram(if (is.null(model)) dat else model, variable = if (is.null(model)) variable else NULL, n_lags = 8)
    emp <- vg$empirical[is.finite(vg$empirical$gamma) & vg$empirical$np >= 3, , drop = FALSE]
    if (nrow(emp) < 2L) {
      notes <- c(notes, "variogram retained but pair support was insufficient for the short-vs-long lag evidence ratio")
      ratio <- NA_real_
    } else {
      short <- emp$gamma[[which.min(emp$distance)]]
      k <- max(1L, ceiling(nrow(emp) / 3L))
      long <- stats::median(tail(emp$gamma[order(emp$distance)], k), na.rm = TRUE)
      ratio <- short / long
    }
    comp$variogram <- list(empirical = vg, short_long_ratio = ratio, interpretation = "formal empirical variogram; theoretical family fitting/ranking is available through the 0.3.0 variogram API")
    evidence["variogram"] <- is.finite(ratio) && ratio < 0.80
  }
  count <- sum(evidence, na.rm = TRUE)
  material <- count >= min(2L, length(evidence)) && length(evidence) >= 2L
  summary_tbl <- tibble::tibble(diagnostic = names(evidence), evidence = as.logical(evidence))
  out <- structure(list(target = target$label, adjusted = target$adjusted, components = comp, evidence = summary_tbl, evidence_count = count, material = material, alpha = alpha, rule = "material only when at least two requested diagnostics support residual structure; no omnibus p-value", notes = notes), class = "afs_spatial_signal")
  if (!material) afs_warn("AFS_W_NO_SPATIAL_SIGNAL", "The diagnostic bundle does not show material residual spatial structure under the declared descriptive rule; retaining the non-spatial baseline remains scientifically admissible.")
  out
}
