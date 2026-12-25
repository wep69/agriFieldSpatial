#' Quantify design-aware gain in precision
#'
#' @param model Candidate fitted model.
#' @param reference Reference fitted model.
#' @param metrics Precision metrics to compare.
#' @param by Reserved; must be `NULL` in this release (grouped gains are not silently ignored).
#' @param uncertainty Optional externally generated uncertainty metadata.
#' @param ... Reserved.
#' @return S3 `afs_precision` with reference, candidate, direction, and percent gain for each available metric.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
#' m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,d,engine="native")
#' afs_precision_gain(m1,m0,metrics="residual_variance")
#' afs_precision_gain(m1,m0,metrics=c("residual_variance","cv_rmse"))
#' afs_precision_gain(m1,m0,metrics="residual_variance",uncertainty=list(source="external"))
#' @export
afs_precision_gain <- function(model, reference, metrics=c("sed","pev","cv_rmse","interval_width","heritability","residual_variance"), by=NULL, uncertainty=NULL, ...) {
  if(!afs_is_model(model)||!afs_is_model(reference))afs_abort("AFS_E_MODEL_COMPARISON","`model` and `reference` must be fitted `afs_model` objects.")
  if(!identical(afs_model_family_scale(model),afs_model_family_scale(reference))||!identical(model$response,reference$response))afs_abort("AFS_E_MODEL_COMPARISON","Precision gain requires models on a common response/family scale.")
  if(!is.null(by))afs_abort("AFS_E_ARGUMENT","Grouped precision gain (`by`) is not implemented in this release; it is refused rather than silently ignored.")
  if(!identical(model$data_hash %||% "",reference$data_hash %||% "")||!nzchar(model$data_hash %||% ""))afs_abort("AFS_E_MODEL_COMPARISON","Precision gain requires candidate and reference fitted on identical canonical data (data_hash differs).")
  allowed<-c("sed","pev","cv_rmse","interval_width","heritability","residual_variance");metrics<-unique(as.character(metrics));bad<-setdiff(metrics,allowed);if(length(bad))afs_abort("AFS_E_ARGUMENT",paste0("Unsupported precision metric(s): ",paste(bad,collapse=", "),"."))
  one<-function(z,m){switch(m,sed=tryCatch(as.numeric(afs_sed(z,summary="mean")),error=function(e)NA_real_),pev=tryCatch(mean(afs_pev(z)$pev,na.rm=TRUE),error=function(e)NA_real_),cv_rmse=afs_model_cv_rmse(z),interval_width={g<-tryCatch(if(afs_genetic_term_role(z,"genotype")=="random")afs_blup(z,"genotype",interval=TRUE)else afs_blue(z,"genotype",interval=TRUE),error=function(e)NULL);if(is.null(g)||!all(c("lower","upper")%in%names(g$estimates)))NA_real_ else mean(g$estimates$upper-g$estimates$lower,na.rm=TRUE)},heritability=tryCatch(as.numeric(afs_heritability(z)$estimate),error=function(e)NA_real_),residual_variance=afs_model_residual_variance(z))}
  lower_better<-c("sed","pev","cv_rmse","interval_width","residual_variance")
  rows<-lapply(metrics,function(m){r<-one(reference,m);c<-one(model,m);direction<-if(m%in%lower_better)"lower_is_better" else "higher_is_better";gain<-if(!all(is.finite(c(r,c)))||r==0)NA_real_ else if(m%in%lower_better)100*(r-c)/abs(r) else 100*(c-r)/abs(r);data.frame(metric=m,reference=r,candidate=c,direction=direction,gain_percent=gain,definition=switch(m,
      sed="mean SED of genotype/treatment estimands, same estimand for both models",
      pev="mean marginal PEV of random genotype/treatment effects (undefined for fixed terms)",
      cv_rmse="cross-validation RMSE retained by the fitted model (undefined when no CV was run)",
      interval_width="mean genotype/treatment interval width at the default level",
      heritability="named heritability/reliability estimate (undefined for fixed terms)",
      residual_variance="conditional (nugget/within-plot) variance, same definition for both models",
      NA_character_),stringsAsFactors=FALSE)})
  tab<-tibble::as_tibble(do.call(rbind,rows));structure(list(table=tab,model_hash=model$model_hash,reference_hash=reference$model_hash,by=by,uncertainty=uncertainty),class="afs_precision")
}
