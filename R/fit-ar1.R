#' Fit one-dimensional AR1 field dependence
#'
#' @param formula Fixed-effects formula.
#' @param data Canonical `afs_data`.
#' @param axis `"row"` or `"col"`.
#' @param coordinate Optional explicit coordinate column; defaults to `axis` role.
#' @param group Optional grouping column for independent AR1 series.
#' @param rho Optional one-step correlation. A fixed rho is supported by the Tier 1 `nlme` route; the `glmmTMB` route estimates rho in version 0.5.0.
#' @param estimate_rho Estimate `rho` when `TRUE`.
#' @param engine `"auto"`, `"nlme"`, `"glmmTMB"`, or `"INLA"`.
#' @param ... Additional backend arguments.
#' @return S3 `afs_model`.
#' @examples
#' wheat <- read.csv(system.file("extdata", "afs_wheat_grid.csv", package="agriFieldSpatial"))
#' x <- afs_data(wheat,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' \dontrun{afs_fit_ar1(yield ~ genotype + factor(block), x, axis="col", group="row")}
#' \dontrun{afs_fit_ar1(yield ~ genotype + factor(block), x, axis="row", group="col", rho=.4, estimate_rho=FALSE)}
#' \dontrun{afs_fit_ar1(yield ~ genotype + factor(block), x, axis="col", group="row", engine="glmmTMB")}
#' @export
afs_fit_ar1 <- function(formula, data, axis = c("row","col"), coordinate = NULL,
                        group = NULL, rho = NULL, estimate_rho = TRUE,
                        engine = c("auto","nlme","glmmTMB","INLA"), ...) {
  dat <- afs_get_data(data); axis <- afs_match(axis,c("row","col"),"axis")
  engine <- afs_match(engine,c("auto","nlme","glmmTMB","INLA"),"engine"); afs_assert_flag(estimate_rho,"estimate_rho")
  roles <- afs_role_registry(dat); coordinate <- afs_col(dat, coordinate %||% roles[[axis]], "coordinate", TRUE)
  if (!is.numeric(dat[[coordinate]]) || any(!is.finite(dat[[coordinate]]))) afs_abort("AFS_E_AR1_GRID", "AR1 coordinate must be finite and numeric.")
  vals <- sort(unique(dat[[coordinate]])); d <- diff(vals)
  if (length(d) && (max(abs(d - stats::median(d))) > sqrt(.Machine$double.eps) * max(1,abs(stats::median(d))))) {
    afs_abort("AFS_E_AR1_GRID", "Discrete AR1 requires equally spaced ordered levels. Use a continuous correlation model for irregular metric spacing.")
  }
  if (!is.null(rho) && (!is.numeric(rho) || length(rho)!=1L || !is.finite(rho) || abs(rho)>=1)) afs_abort("AFS_E_ARGUMENT", "`rho` must be NULL or a scalar strictly between -1 and 1.")
  if (!estimate_rho && is.null(rho)) afs_abort("AFS_E_ARGUMENT", "Supply `rho` when `estimate_rho = FALSE`.")
  group <- if (is.null(group)) NULL else afs_col(dat, group, "group", TRUE)
  f <- afs_as_formula(formula)
  fvars <- all.vars(f)
  block_role <- roles$block %||% NULL
  if (!is.null(block_role) && !block_role %in% fvars && !identical(group, block_role)) afs_warn("AFS_W_DESIGN_TERM", paste0("Declared block role `", block_role, "` is absent from the AR1 mean/group specification. Confirm that randomization is represented before interpreting spatial correlation."))
  dd <- as.data.frame(dat)
  if (engine == "auto") {
    if (requireNamespace("nlme",quietly=TRUE)) engine <- "nlme"
    else if (requireNamespace("glmmTMB",quietly=TRUE)) engine <- "glmmTMB"
    else afs_abort("AFS_E_BACKEND_MISSING", "AR1 fitting requires optional `nlme` or `glmmTMB`.")
  }
  if (engine == "INLA") afs_abort("AFS_E_BACKEND_CAPABILITY", "The one-dimensional INLA AR1 adapter is validation-gated in 0.5.0; use `nlme` or `glmmTMB` for this route.")
  if (engine == "nlme") {
    if (!requireNamespace("nlme",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `nlme` is not installed.")
    form_txt <- if (is.null(group)) paste0("~", coordinate) else paste0("~",coordinate,"|",group)
    cor <- nlme::corAR1(value=rho %||% 0.2, form=stats::as.formula(form_txt), fixed=!estimate_rho)
    fit <- tryCatch(nlme::gls(f, data=dd, correlation=cor, method="REML", na.action=stats::na.exclude, ...),
                    error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("nlme AR1 fit failed: ",conditionMessage(e))))
    out <- afs_model_bundle(fit,dat,NULL,f,"nlme",role="ar1",REML=TRUE,
                            routing_log=tibble::tibble(step="fit_ar1",selected_engine="nlme",axis=axis,coordinate=coordinate),
                            backend_diagnostics=list(axis=axis,coordinate=coordinate,group=group))
    est <- tryCatch(as.numeric(coef(fit$modelStruct$corStruct, unconstrained=FALSE)), error=function(e) NA_real_)
  } else {
    if (!requireNamespace("glmmTMB",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `glmmTMB` is not installed.")
    if (!estimate_rho) afs_abort("AFS_E_BACKEND_CAPABILITY", "Release 0.5.0 does not translate a fixed AR1 `rho` into glmmTMB parameter mapping. Use `engine='nlme'` for a fixed correlation or allow glmmTMB to estimate it.")
    if (!is.null(rho)) afs_warn("AFS_W_EXPERT_TIER", "A supplied AR1 `rho` is not used as a glmmTMB starting value in release 0.5.0; the backend estimates its correlation from its own initialization.")
    level_col <- afs_unique_colname(dd, ".afs_ar1_level"); group_col <- afs_unique_colname(dd, ".afs_ar1_group")
    idx <- match(dd[[coordinate]], vals); dd[[level_col]] <- factor(idx, levels=seq_along(vals)); dd[[group_col]] <- if (is.null(group)) factor(1) else factor(dd[[group]])
    rhs <- paste(deparse(f[[3L]]), paste0("ar1(0 + ",level_col," | ",group_col,")"), sep=" + ")
    ff <- stats::as.formula(paste(deparse(f[[2L]]),"~",rhs))
    fit <- tryCatch(glmmTMB::glmmTMB(ff,data=dd,family=stats::gaussian(),REML=TRUE,...),
                    error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("glmmTMB AR1 fit failed: ",conditionMessage(e))))
    out <- afs_model_bundle(fit,dat,NULL,ff,"glmmTMB",role="ar1",REML=TRUE,
                            routing_log=tibble::tibble(step="fit_ar1",selected_engine="glmmTMB",axis=axis,coordinate=coordinate),
                            backend_diagnostics=list(axis=axis,coordinate=coordinate,group=group,experimental_covariance=FALSE))
    est <- tryCatch(as.numeric(attr(glmmTMB::VarCorr(fit)$cond[[group_col]],"correlation")[1,2]), error=function(e) NA_real_)
  }
  out$spatial_structure <- "ar1"; out$rho <- est; out$axis <- axis
  if (is.finite(est) && abs(est) >= .95) afs_warn("AFS_W_BOUNDARY_ESTIMATE","The fitted AR1 correlation is at or near a configured boundary (|rho| >= 0.95).")
  out
}
