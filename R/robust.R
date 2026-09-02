#' Resistant spatial sensitivity analysis
#'
#' Fits a resistant geostatistical counterpart when the `georob` contract is
#' compatible, or performs a controlled delete-refit sensitivity analysis.
#' The result is always framed as sensitivity evidence, never as an automatic
#' replacement for the primary analysis.
#'
#' @param formula Optional fixed-effects formula when `model` is not supplied.
#' @param data Optional canonical `afs_data`.
#' @param model Optional fitted `afs_model`.
#' @param engine `georob` or controlled `refit` sensitivity.
#' @param compare Domains: fixed, variance, spatial, rank.
#' @param ... Optional `tuning.psi` for georob or `threshold` for refit screening.
#' @return S3 `afs_sensitivity` object with primary/sensitivity summaries and differences.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_robust_sensitivity(model=m,engine="refit",compare=c("fixed","variance"))
#' \dontrun{g <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,engine="georob"); afs_robust_sensitivity(model=g,engine="georob")}
#' \dontrun{afs_robust_sensitivity(yield ~ factor(block)+factor(genotype),x,engine="georob",tuning.psi=1)}
#' @export
afs_robust_sensitivity <- function(formula = NULL, data = NULL, model = NULL,
                                   engine = c("georob","refit"),
                                   compare = c("fixed","variance","spatial","rank"), ...) {
  engine<-afs_match(engine,c("georob","refit"),"engine"); allowed<-c("fixed","variance","spatial","rank"); compare<-unique(as.character(compare));bad<-setdiff(compare,allowed)
  if(length(bad)||!length(compare)) afs_abort("AFS_E_ARGUMENT",paste0("`compare` must contain: ",paste(allowed,collapse=", "),"."))
  if(is.null(model)){
    if(is.null(formula)||is.null(data)) afs_abort("AFS_E_DESIGN_UNDEFINED","Supply a fitted `model`, or both `formula` and canonical `data`.")
    dat<-afs_get_data(data); formula<-afs_as_formula(formula)
  } else {
    if(!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","`model` must be an `afs_model`.")
    dat<-model$data; formula<-model$formula
  }
  dots<-list(...)
  if(engine=="georob"){
    if(!requireNamespace("georob",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`engine='georob'` requires optional package `georob`.")
    design<-if(is.null(model))NULL else model$design
    if(!is.null(design)){
      pol<-afs_prop(design,"fixed_random_policy")%||%list(); if(length(pol$random_columns%||%character())) afs_abort("AFS_E_BACKEND_CAPABILITY","The robust georob sensitivity route in 0.7.0 does not reinterpret declared random genetic/design effects as fixed spatial regression terms.")
    }
    covfam<-if(!is.null(model)) model$covariance_family %||% model$backend_diagnostics$covariance %||% "exponential" else "exponential"
    if(!covfam%in%c("exponential","gaussian","spherical")) afs_abort("AFS_E_BACKEND_CAPABILITY","The validated 0.7.0 resistant georob route covers exponential, Gaussian, and spherical covariance.")
    primary<-if(!is.null(model)&&model$engine=="georob") model else afs_fit_geostat(formula,dat,design,covariance=covfam,engine="georob",method="reml")
    tuning<-dots$tuning.psi %||% 1
    if(!is.numeric(tuning)||length(tuning)!=1L||!is.finite(tuning)||tuning<=0) afs_abort("AFS_E_ARGUMENT","`tuning.psi` must be a positive finite scalar.")
    robust_fit<-tryCatch(update(primary$fit,tuning.psi=tuning),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("georob resistant refit failed: ",conditionMessage(e))))
    robust_model<-afs_model_bundle(robust_fit,dat,primary$design,formula,engine="georob",role="robust_sensitivity",REML=TRUE,
      routing_log=tibble::tibble(step="robust_sensitivity",engine="georob",tuning_psi=tuning),
      backend_diagnostics=list(tuning.psi=tuning,converged=isTRUE(robust_fit$converged),rweights=tryCatch(robust_fit$rweights,error=function(e)NULL)))
    robust_model$covariance_family<-covfam
    vo <- tryCatch(robust_fit$variogram.object, error=function(e) NULL)
    if (!is.null(vo)) robust_model$spatial_parameters <- list(
      nugget = tryCatch(as.numeric(vo$nugget), error=function(e) NA_real_),
      sill = tryCatch(as.numeric(vo$sill), error=function(e) NA_real_),
      range = tryCatch(as.numeric(vo$scale), error=function(e) NA_real_)
    )
  } else {
    if(is.null(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","`engine='refit'` requires a fitted primary model.")
    threshold<-dots$threshold %||% 3; flags<-suppressWarnings(afs_outlier(model,"standardized",threshold=threshold,adjust="none"))
    ids<-flags$plot_id[flags$flagged]
    if(!length(ids)) ids<-flags$plot_id[which.max(abs(flags$residual_score))]
    roles<-attr(dat,"afs_roles",exact=TRUE); keep<-!as.character(dat[[roles$plot_id]])%in%ids
    nd<-afs_recanonicalize_response(dat,rows=which(keep),metadata_note=paste0("robust sensitivity delete-refit; flagged=",paste(ids,collapse=",")))
    robust_model<-afs_refit_model_template(model,nd); primary<-model
  }
  rows<-list()
  if("fixed"%in%compare){a<-afs_model_fixed_coef(primary);b<-afs_model_fixed_coef(robust_model);nm<-intersect(names(a),names(b));if(length(nm))rows[[length(rows)+1L]]<-tibble::tibble(domain="fixed",estimand=nm,primary=as.numeric(a[nm]),sensitivity=as.numeric(b[nm]),difference=as.numeric(b[nm]-a[nm]))}
  if("variance"%in%compare){a<-afs_model_fit_scalar(primary)["residual_variance"];b<-afs_model_fit_scalar(robust_model)["residual_variance"];rows[[length(rows)+1L]]<-tibble::tibble(domain="variance",estimand="residual_variance",primary=as.numeric(a),sensitivity=as.numeric(b),difference=as.numeric(b-a))}
  if("spatial"%in%compare){pa<-primary$spatial_parameters%||%primary$backend_diagnostics$parameters;pb<-robust_model$spatial_parameters%||%robust_model$backend_diagnostics$parameters;if(is.list(pa)&&is.list(pb)){nm<-intersect(names(pa),names(pb));nm<-nm[vapply(nm,function(z)is.numeric(pa[[z]])&&is.numeric(pb[[z]])&&length(pa[[z]])==1L&&length(pb[[z]])==1L,logical(1))];if(length(nm))rows[[length(rows)+1L]]<-tibble::tibble(domain="spatial",estimand=nm,primary=vapply(nm,function(z)as.numeric(pa[[z]]),numeric(1)),sensitivity=vapply(nm,function(z)as.numeric(pb[[z]]),numeric(1)),difference=vapply(nm,function(z)as.numeric(pb[[z]]-pa[[z]]),numeric(1)))}}
  if("rank"%in%compare){ra<-afs_model_rank_vector(primary);rb<-afs_model_rank_vector(robust_model);nm<-intersect(names(ra),names(rb));if(length(nm)>=3L){rho<-suppressWarnings(stats::cor(ra[nm],rb[nm],method="spearman"));rows[[length(rows)+1L]]<-tibble::tibble(domain="rank",estimand="spearman",primary=1,sensitivity=rho,difference=rho-1)}}
  tab<-if(length(rows))tibble::as_tibble(do.call(rbind,lapply(rows,as.data.frame))) else tibble::tibble(domain=character(),estimand=character(),primary=numeric(),sensitivity=numeric(),difference=numeric())
  structure(list(table=tab,primary=primary,sensitivity_model=robust_model,engine=engine,compare=compare,role="sensitivity",replacement_recommended=FALSE,
                 routing_log=tibble::tibble(step="robust_sensitivity",engine=engine,rule="sensitivity comparison only; primary model is not automatically replaced")),class="afs_sensitivity")
}
