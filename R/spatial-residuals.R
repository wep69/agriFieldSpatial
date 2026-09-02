#' Run a consistent residual-spatial diagnostic bundle
#'
#' @param model Fitted `afs_model`.
#' @param diagnostics Any of map, Moran, variogram, and row/column diagnostics.
#' @param standardize Standardize residuals for map/table presentation.
#' @param ... Additional arguments, including `permutations` and `seed` for Moran.
#' @return S3 `afs_spatial_residuals` bundle with labelled residual semantics.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_spatial_residuals(m,diagnostics=c("map","moran"),permutations=99,seed=4)
#' afs_spatial_residuals(m,diagnostics=c("variogram","rowcol"))
#' afs_spatial_residuals(m,standardize=FALSE,diagnostics="map")
#' @export
afs_spatial_residuals <- function(model, diagnostics = c("map","moran","variogram","rowcol"),
                                  standardize = TRUE, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","Spatial residual diagnostics require a fitted `afs_model` with preserved plot IDs.")
  allowed<-c("map","moran","variogram","rowcol"); diagnostics<-unique(as.character(diagnostics)); bad<-setdiff(diagnostics,allowed)
  if(length(bad)||!length(diagnostics)) afs_abort("AFS_E_ARGUMENT",paste0("`diagnostics` must contain: ",paste(allowed,collapse=", "),"."))
  afs_assert_flag(standardize,"standardize"); dots<-list(...); perms<-dots$permutations %||% 999L; seed<-dots$seed %||% NULL
  rtype<-if(standardize)"standardized" else "conditional"; r<-afs_model_residuals(model,rtype)
  comp<-list(); evidence<-logical(); notes<-character()
  if("map"%in%diagnostics) comp$map<-afs_residual_map(model,type=rtype)
  if("moran"%in%diagnostics){mo<-afs_moran(model,permutations=perms,seed=seed);comp$moran<-mo;evidence["moran"]<-is.finite(mo$p_value)&&mo$p_value<.05}
  if("variogram"%in%diagnostics){
    vg<-afs_variogram(model,n_lags=8); comp$variogram<-vg; emp<-vg$empirical[is.finite(vg$empirical$gamma)&vg$empirical$np>=3,,drop=FALSE]
    ratio<-if(nrow(emp)>=2L){short<-emp$gamma[which.min(emp$distance)];long<-stats::median(tail(emp$gamma[order(emp$distance)],max(1L,ceiling(nrow(emp)/3))),na.rm=TRUE);short/long}else NA_real_
    evidence["variogram"]<-is.finite(ratio)&&ratio<.8; comp$variogram_short_long_ratio<-ratio
  }
  if("rowcol"%in%diagnostics){roles<-attr(model$data,"afs_roles",exact=TRUE);if(is.null(roles$row)||is.null(roles$col)){notes<-c(notes,"rowcol skipped: coordinates unavailable");evidence["rowcol"]<-FALSE}else{
    dd<-data.frame(z=r,row=factor(model$data[[roles$row]]),col=factor(model$data[[roles$col]]));dd<-dd[stats::complete.cases(dd),,drop=FALSE];fm<-stats::lm(z~row+col,data=dd);fs<-summary(fm)$fstatistic;pv<-if(length(fs)==3L)stats::pf(fs[1],fs[2],fs[3],lower.tail=FALSE)else NA_real_;comp$rowcol<-tibble::tibble(n=nrow(dd),r_squared=summary(fm)$r.squared,p_value=pv);evidence["rowcol"]<-is.finite(pv)&&pv<.05}}
  semantics<-switch(model$engine,classical="ordinary response residual",lme4="conditional mixed-model residual",nlme="conditional correlated/mixed residual",glmmTMB="conditional response/standardized residual",SpATS="SpATS residual after fitted spatial/genotype components",native_geostat="residual after GLS mean under retained spatial covariance",native_ar1xar1="residual after fixed mean under AR1xAR1 covariance",paste0(model$engine," backend residual"))
  ev<-tibble::tibble(diagnostic=names(evidence),evidence=as.logical(evidence));count<-sum(evidence,na.rm=TRUE);material<-length(evidence)>=2L&&count>=2L
  structure(list(target="model residual",adjusted=TRUE,residual_type=rtype,residual_semantics=semantics,residuals=tibble::tibble(plot_id=model$plot_id,residual=r),components=comp,evidence=ev,evidence_count=count,material=material,notes=notes,model_hash=model$model_hash),class=c("afs_spatial_residuals","afs_spatial_signal"))
}
