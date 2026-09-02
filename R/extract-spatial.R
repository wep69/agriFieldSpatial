#' Extract fitted spatial trend components
#'
#' @param model Supported `afs_model`.
#' @param grid Grid size for surface extraction.
#' @param component `"total"`, `"smooth"`, `"row"`, or `"col"`.
#' @param se Request standard errors when the backend exposes them defensibly.
#' @param ... Additional backend arguments.
#' @return S3 `afs_spatial_trend` object.
#' @examples
#' \dontrun{tr <- afs_spatial_trend(spats_model, grid=c(40,60)); tr$data}
#' \dontrun{afs_spatial_trend(spats_psanova, component="smooth")}
#' \dontrun{afs_spatial_trend(spde_model, component="total", se=TRUE)}
#' @export
afs_spatial_trend <- function(model, grid = NULL, component = c("total","smooth","row","col"), se = FALSE, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`.")
  component <- afs_match(component,c("total","smooth","row","col"),"component"); afs_assert_flag(se,"se")
  if(model$engine=="SpATS") {
    if(!requireNamespace("SpATS",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`SpATS` is required to extract this fitted trend.")
    if(isTRUE(se)) afs_warn("AFS_W_EXPERT_TIER","`obtain.spatialtrend()` does not provide a generic standard-error surface; `se` is ignored for SpATS trend extraction.")
    g <- grid %||% c(100,100); if(!is.numeric(g)|| !(length(g) %in% c(1L,2L))||any(g<2)) afs_abort("AFS_E_ARGUMENT","`grid` must contain one or two integers >= 2.")
    g <- rep(as.integer(g),length.out=2L)
    st <- tryCatch(SpATS::obtain.spatialtrend(model$fit,grid=g),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("SpATS spatial-trend extraction failed: ",conditionMessage(e))))
    mat <- st$fit
    if(component %in% c("smooth","row","col") && !is.null(st$pfit)) {
      # Preserve the upstream PS-ANOVA decomposition. SpATS names the six
      # components bc, fv, fu, uhv, vhu and fuv; the first spatial covariate
      # supplied by afs_fit_spats() is column (v/x), the second is row (u/y).
      pf <- st$pfit
      if (component == "smooth") {
        nonparam <- intersect(c("fv","fu","uhv","vhu","fuv"), names(pf))
        mat <- if (length(nonparam)) Reduce(`+`, pf[nonparam]) else Reduce(`+`, pf[-1L])
      }
      if (component == "col") mat <- if (!is.null(pf$fv)) pf$fv else pf[[2L]]
      if (component == "row") mat <- if (!is.null(pf$fu)) pf$fu else pf[[3L]]
    } else if(component != "total" && is.null(st$pfit)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Component `",component,"` is not exposed by this SpATS spatial specification."))
    }
    df <- expand.grid(col=st$col.p,row=st$row.p,KEEP.OUT.ATTRS=FALSE); df$trend <- as.vector(t(mat))
    out <- structure(list(data=tibble::as_tibble(df),component=component,engine="SpATS",grid=g,se_available=FALSE,backend_object=st),class="afs_spatial_trend")
    return(out)
  }
  if(model$engine=="INLA_spde") {
    vals <- model$spatial_summary
    if(is.null(vals)) afs_abort("AFS_E_BACKEND_CAPABILITY","SPDE field summaries were not retained by this fit.")
    out <- structure(list(data=tibble::as_tibble(vals),component="total",engine="INLA",grid=NULL,se_available=TRUE),class="afs_spatial_trend")
    return(out)
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY","Spatial-trend extraction is available in 0.5.0 for SpATS and retained INLA-SPDE fits only.")
}

#' Extract effective-dimension diagnostics from spline models
#'
#' @param model Supported fitted `afs_model`.
#' @param component Optional component filter.
#' @param standardized Return effective/nominal ratio when available.
#' @return Data frame of upstream effective-dimension quantities.
#' @examples
#' \dontrun{afs_effective_dimension(spats_model)}
#' \dontrun{afs_effective_dimension(spats_model,component="genotype")}
#' \dontrun{afs_effective_dimension(spats_psanova,standardized=FALSE)}
#' @export
afs_effective_dimension <- function(model, component = NULL, standardized = TRUE) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`."); afs_assert_flag(standardized,"standardized")
  if(model$engine!="SpATS") afs_abort("AFS_E_BACKEND_CAPABILITY","Effective dimension is not defined generically; release 0.5.0 exposes the upstream SpATS quantity only.")
  fit <- model$fit; ed <- fit$eff.dim; dm <- fit$dim; dn <- fit$dim.nom
  nm <- names(ed); dmv <- unname(dm[match(nm,names(dm))]); dnv <- unname(dn[match(nm,names(dn))])
  out <- data.frame(component=nm,effective=as.numeric(ed),model_dimension=as.numeric(dmv),nominal=as.numeric(dnv),stringsAsFactors=FALSE)
  out$ratio <- ifelse(is.finite(out$nominal)&out$nominal>0,out$effective/out$nominal,NA_real_)
  if(!is.null(component)) out <- out[grepl(component,out$component,ignore.case=TRUE),,drop=FALSE]
  if(!standardized) out$ratio <- NULL
  tibble::as_tibble(out)
}
