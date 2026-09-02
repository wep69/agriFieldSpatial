#' Fit non-Gaussian spatial field models
#'
#' @param formula Model formula.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`.
#' @param family Response family.
#' @param spatial Spatial structure: `exp`, `gau`, `mat`, `ar1`, or `spde`.
#' @param coordinates Coordinate columns. For `ar1`, the first column is the discrete axis.
#' @param engine `"auto"`, `"glmmTMB"`, or `"INLA"`.
#' @param control Backend control list.
#' @param ... Additional backend arguments.
#' @return S3 `afs_model`.
#' @examples
#' \dontrun{afs_fit_spatial_glmm(count ~ treatment + factor(block), pest_field, pest_design, family=poisson(), spatial="exp", coordinates=c("x","y"))}
#' \dontrun{afs_fit_spatial_glmm(cbind(emerged,total-emerged) ~ genotype + factor(block), emergence_field, emergence_design, family=binomial(), spatial="mat", coordinates=c("x","y"))}
#' \dontrun{afs_fit_spatial_glmm(count ~ treatment + factor(block), pest_field, pest_design, family=poisson(), spatial="ar1", coordinates=c("col","row"))}
#' @export
afs_fit_spatial_glmm <- function(formula, data, design = NULL, family,
                                 spatial = c("exp","gau","mat","ar1","spde"),
                                 coordinates = NULL, engine = c("auto","glmmTMB","INLA"),
                                 control = list(), ...) {
  dat <- afs_get_data(data); afs_design_guard_spatial(dat,design,formula)
  spatial <- afs_match(spatial,c("exp","gau","mat","ar1","spde"),"spatial"); engine <- afs_match(engine,c("auto","glmmTMB","INLA"),"engine")
  fam <- afs_glmm_family(family); f <- afs_add_design_fixed_terms(formula, design)
  mf0 <- stats::model.frame(f,data=as.data.frame(dat),na.action=stats::na.pass)
  y0 <- stats::model.response(mf0)
  if(identical(fam$family,"binomial") && is.numeric(y0) && is.vector(y0) && any(y0<0|y0>1,na.rm=TRUE)) afs_abort("AFS_E_ARGUMENT","Binomial responses supplied as proportions must lie in [0,1], or use a two-column successes/failures response.")
  if(fam$family %in% c("poisson","Negative Binomial(1)","Negative Binomial(2)") && any(as.numeric(y0)<0,na.rm=TRUE)) afs_abort("AFS_E_ARGUMENT","Count responses must be non-negative.")
  if(engine=="auto") engine <- if(spatial=="spde") "INLA" else "glmmTMB"
  if(spatial=="spde") {
    if(engine!="INLA") afs_abort("AFS_E_BACKEND_CAPABILITY","`spatial='spde'` requires the INLA backend.")
    inla_family <- switch(fam$family,
      gaussian = "gaussian",
      poisson = "poisson",
      binomial = "binomial",
      NULL
    )
    if (is.null(inla_family)) afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.5.0 routes SPDE spatial GLMMs to INLA only for gaussian, Poisson, and binomial responses; no family name is converted silently.")
    return(afs_fit_spde(f,dat,design,coordinates=coordinates %||% c("x","y"),family=inla_family,engine="INLA",control=control,...))
  }
  if(engine=="INLA") afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.5.0 routes non-SPDE spatial GLMMs through glmmTMB; INLA covariance-specific adapters are not silently substituted.")
  if(!requireNamespace("glmmTMB",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Spatial GLMM fitting requires optional package `glmmTMB`.")
  dd <- as.data.frame(dat); roles <- afs_role_registry(dat)
  coordinates <- coordinates %||% if(spatial=="ar1") c(roles$col,roles$row) else c(roles$x,roles$y)
  if(length(coordinates)<1L || any(vapply(coordinates,is.null,logical(1)))) {
    if(spatial!="ar1") coordinates <- c(roles$col,roles$row)
  }
  if(spatial=="ar1") {
    coord <- afs_col(dat,coordinates[[1]],"coordinates",TRUE); vals <- sort(unique(dd[[coord]])); di <- diff(vals)
    if(!is.numeric(dd[[coord]])||any(!is.finite(dd[[coord]]))||(length(di)>1L && max(abs(di-stats::median(di)))>sqrt(.Machine$double.eps)*max(1,abs(stats::median(di))))) afs_abort("AFS_E_AR1_GRID","glmmTMB AR1 requires finite equally spaced discrete levels.")
    group <- if(length(coordinates)>=2L && !is.null(coordinates[[2]])) afs_col(dat,coordinates[[2]],"group_coordinate",TRUE) else NULL
    lc <- afs_unique_colname(dd,".afs_loc"); gc <- afs_unique_colname(dd,".afs_group"); dd[[lc]] <- factor(match(dd[[coord]],vals),levels=seq_along(vals)); dd[[gc]] <- if(is.null(group)) factor(1) else factor(dd[[group]])
    spatial_term <- paste0("ar1(0 + ",lc," | ",gc,")")
  } else {
    if(length(coordinates)!=2L) afs_abort("AFS_E_COORDINATE_INVALID","Spatial exp/gau/mat GLMMs require exactly two coordinate columns.")
    cx <- afs_col(dat,coordinates[[1]],"coordinates",TRUE); cy <- afs_col(dat,coordinates[[2]],"coordinates",TRUE)
    if(!is.numeric(dd[[cx]])||!is.numeric(dd[[cy]])||any(!is.finite(dd[[cx]]))||any(!is.finite(dd[[cy]]))) afs_abort("AFS_E_COORDINATE_INVALID","Spatial GLMM coordinates must be finite numeric values.")
    lc <- afs_unique_colname(dd,".afs_coord"); gc <- afs_unique_colname(dd,".afs_group"); dd[[lc]] <- glmmTMB::numFactor(dd[[cx]],dd[[cy]]); dd[[gc]] <- factor(1)
    spatial_term <- paste0(spatial,"(0 + ",lc," | ",gc,")")
  }
  # Add declared random design terms explicitly so covariance cannot replace randomization.
  rand <- afs_random_terms_from_design(design)
  overlap_random_fixed <- intersect(rand, all.vars(f))
  if (length(overlap_random_fixed)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Role(s) declared random in `AfsDesign` also appear as fixed GLMM terms: ", paste(overlap_random_fixed, collapse=", "), "."))
  rhs <- c(deparse(f[[3L]]),if(length(rand))paste0("(1 | ",rand,")"),spatial_term)
  ff <- stats::as.formula(paste(deparse(f[[2L]]),"~",paste(rhs,collapse=" + ")))
  fit <- tryCatch(glmmTMB::glmmTMB(ff,data=dd,family=fam,REML=identical(fam$family,"gaussian"),control=do.call(glmmTMB::glmmTMBControl,control),...),
                  error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("glmmTMB spatial GLMM fit failed: ",conditionMessage(e))))
  out <- afs_model_bundle(fit,dat,design,ff,"glmmTMB",role="spatial_glmm",REML=identical(fam$family,"gaussian"),
                          routing_log=tibble::tibble(step="fit_spatial_glmm",selected_engine="glmmTMB",spatial=spatial,family=fam$family),
                          backend_diagnostics=list(spatial=spatial,family=fam$family,link=fam$link,pdHess=fit$sdr$pdHess %||% NA,validation_tier="tier2"))
  out$spatial_structure <- spatial; out$family <- fam
  afs_warn("AFS_W_EXPERT_TIER","The requested glmmTMB spatial covariance route is Tier 2 and is not eligible for default automatic selection in release 0.5.0.")
  out
}
