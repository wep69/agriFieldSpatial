#' Fit explicit row and column field effects
#'
#' Adds declared row/column effects while retaining the experimental baseline.
#' This is a structured extraneous-variation model, not a smooth spatial model.
#'
#' @param formula Fixed-effects formula.
#' @param data Canonical `afs_data`.
#' @param design `AfsDesign` created from `data`.
#' @param row,col Row and column field names.
#' @param row_effect,col_effect One of `"random"`, `"fixed"`, or `"none"`.
#' @param engine `"auto"`, `"lme4"`, or `"sommer"`.
#' @param ... Additional backend arguments.
#' @return S3 `afs_model`.
#' @examples
#' wheat <- read.csv(system.file("extdata", "afs_wheat_grid.csv", package="agriFieldSpatial"))
#' x <- afs_data(wheat, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' d <- afs_design(x, "rcbd", block="block", genotype="genotype", fixed="genotype", random="block")
#' \dontrun{m <- afs_fit_rowcol(yield ~ genotype, x, d); afs_residual_map(m)}
#' maize <- read.csv(system.file("extdata", "afs_maize_rcbd.csv", package="agriFieldSpatial"))
#' mx <- afs_data(maize, "yield", "plot_id", row="row", col="col", block="block", treatment="nitrogen")
#' md <- afs_design(mx, "rcbd", block="block", treatment="nitrogen", fixed="treatment", random="block")
#' \dontrun{afs_fit_rowcol(yield ~ factor(nitrogen), mx, md, row_effect="fixed", col_effect="random")}
#' \dontrun{afs_fit_rowcol(yield ~ genotype, x, d, row_effect="random", col_effect="none", engine="sommer")}
#' @export
afs_fit_rowcol <- function(formula, data, design = NULL,
                           row = "row", col = "col",
                           row_effect = c("random","fixed","none"),
                           col_effect = c("random","fixed","none"),
                           engine = c("auto","lme4","sommer"), ...) {
  dat <- afs_get_data(data); afs_design_guard_spatial(dat, design, formula)
  row_effect <- afs_match(row_effect, c("random","fixed","none"), "row_effect")
  col_effect <- afs_match(col_effect, c("random","fixed","none"), "col_effect")
  engine <- afs_match(engine, c("auto","lme4","sommer"), "engine")
  row <- afs_col(dat, row %||% afs_role_registry(dat)$row, "row", TRUE)
  col <- afs_col(dat, col %||% afs_role_registry(dat)$col, "col", TRUE)
  if (identical(row, col)) afs_abort("AFS_E_DESIGN_INCONSISTENT", "Row and column effects cannot use the same field.")
  if (length(unique(dat[[row]])) < 2L && row_effect != "none") afs_abort("AFS_E_DESIGN_INCONSISTENT", "The declared row effect has fewer than two supported levels.")
  if (length(unique(dat[[col]])) < 2L && col_effect != "none") afs_abort("AFS_E_DESIGN_INCONSISTENT", "The declared column effect has fewer than two supported levels.")
  f <- afs_add_design_fixed_terms(formula, design)
  fixed_terms <- character()
  if (row_effect == "fixed") fixed_terms <- c(fixed_terms, paste0("factor(", row, ")"))
  if (col_effect == "fixed") fixed_terms <- c(fixed_terms, paste0("factor(", col, ")"))
  f <- afs_add_formula_terms(f, fixed_terms)
  random_terms <- afs_random_terms_from_design(design, exclude = c(row, col))
  if (row_effect == "random") random_terms <- c(random_terms, row)
  if (col_effect == "random") random_terms <- c(random_terms, col)
  random_terms <- unique(random_terms)
  overlap_random_fixed <- intersect(random_terms, all.vars(f))
  if (length(overlap_random_fixed)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Random row/column or design role(s) also appear as fixed model terms: ", paste(overlap_random_fixed, collapse=", "), "."))
  if (engine == "auto") {
    if (requireNamespace("lme4", quietly = TRUE)) engine <- "lme4"
    else if (requireNamespace("sommer", quietly = TRUE)) engine <- "sommer"
    else afs_abort("AFS_E_BACKEND_MISSING", "`afs_fit_rowcol()` requires optional backend `lme4` or `sommer`.")
  }
  dd <- as.data.frame(dat)
  if (engine == "lme4") {
    if (!requireNamespace("lme4", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `lme4` is not installed.")
    ff <- f
    if (length(random_terms)) ff <- afs_add_formula_terms(ff, paste0("(1 | ", random_terms, ")"))
    fit <- tryCatch(lme4::lmer(ff, data = dd, REML = TRUE, ...),
                    error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("lme4 row/column fit failed: ", conditionMessage(e))))
    out <- afs_model_bundle(fit, dat, design, ff, "lme4", role="row_column", REML=TRUE,
                            routing_log=tibble::tibble(step="fit_rowcol", selected_engine="lme4", row_effect=row_effect, col_effect=col_effect),
                            backend_diagnostics=list(row=row,col=col,row_effect=row_effect,col_effect=col_effect))
  } else {
    if (!requireNamespace("sommer", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `sommer` is not installed.")
    rand <- if (length(random_terms)) stats::as.formula(paste("~", paste(random_terms, collapse=" + "))) else NULL
    args <- c(list(fixed=f, random=rand, rcov=~units, data=dd, verbose=FALSE), list(...))
    fit <- tryCatch(do.call(sommer::mmer, args),
                    error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("sommer row/column fit failed: ", conditionMessage(e))))
    out <- afs_model_bundle(fit, dat, design, f, "sommer", role="row_column", REML=TRUE,
                            routing_log=tibble::tibble(step="fit_rowcol", selected_engine="sommer", row_effect=row_effect, col_effect=col_effect),
                            backend_diagnostics=list(row=row,col=col,row_effect=row_effect,col_effect=col_effect,random_terms=random_terms))
  }
  out$spatial_structure <- "row_column"
  out$row_effect <- row_effect; out$col_effect <- col_effect
  out
}
