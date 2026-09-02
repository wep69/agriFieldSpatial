#' Compare design-aware model portfolios
#'
#' @param ... Two or more fitted `afs_model` objects, preferably named.
#' @param baseline Optional model name or fitted model used as the scientific reference.
#' @param criteria Evidence columns to request.
#' @param mode Scientific/Pareto comparison or explicit user-weighted ranking.
#' @param weights Named non-negative weights for `mode="user_weighted"`.
#' @param refit_ml Reserved explicit safeguard; automatic cross-backend refitting is not performed.
#' @param bootstrap Optional externally supplied uncertainty metadata; no bootstrap is generated in 0.6.0.
#' @return S3 `afs_comparison` with scorecard, usable criteria, equivalent/Pareto set, and routing log.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m0 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x, d)
#' m1 <- afs_fit_geostat(yield ~ factor(block) + factor(genotype), x, d, engine="native")
#' afs_compare(classical=m0, geostat=m1, criteria=c("aicc","bic","residual_variance"))
#' afs_compare(classical=m0, geostat=m1, baseline="classical", mode="pareto")
#' afs_compare(classical=m0, geostat=m1, mode="user_weighted", criteria=c("aicc","bic"), weights=c(aicc=.5,bic=.5))
#' @export
afs_compare <- function(..., baseline=NULL,
                        criteria=c("convergence","likelihood","aicc","bic","cv","residual_spatial","sed","pev","heritability","rank_stability"),
                        mode=c("scientific","pareto","user_weighted"), weights=NULL,
                        refit_ml=FALSE, bootstrap=NULL) {
  dots <- afs_model_name_list(list(...)); mode <- afs_match(mode,c("scientific","pareto","user_weighted"),"mode"); afs_assert_flag(refit_ml,"refit_ml")
  if (refit_ml) afs_abort("AFS_E_MODEL_COMPARISON", "`refit_ml=TRUE` is not automated across heterogeneous backends in 0.6.0. Refit candidates explicitly under ML and compare those fitted objects.")
  fam <- vapply(dots, afs_model_family_scale, character(1)); resp <- vapply(dots, function(z) z$response %||% "", character(1))
  if (length(unique(fam)) != 1L || length(unique(resp)) != 1L) afs_abort("AFS_E_MODEL_COMPARISON", "Candidate response/family scales are not comparable.")
  fixed_sig <- vapply(dots, afs_fixed_signature, character(1)); reml <- vapply(dots, function(z) isTRUE(z$REML), logical(1))
  likelihood_comparable <- !(any(reml) && length(unique(fixed_sig)) > 1L)
  supported <- c("convergence","likelihood","aicc","bic","cv","residual_spatial","sed","pev","heritability","rank_stability","residual_variance")
  criteria <- unique(as.character(criteria)); bad <- setdiff(criteria,supported); if(length(bad)) afs_abort("AFS_E_ARGUMENT",paste0("Unsupported comparison criterion/criteria: ",paste(bad,collapse=", "),"."))
  tab <- tibble::tibble(model=names(dots),engine=vapply(dots,`[[`,character(1),"engine"),role=vapply(dots,function(z)z$role%||%"",character(1)),convergence=vapply(dots,afs_model_converged,logical(1)))
  tab$likelihood <- vapply(dots,afs_model_loglik,numeric(1)); tab$aicc <- vapply(dots,afs_model_aicc,numeric(1)); tab$bic <- vapply(dots,afs_model_bic,numeric(1)); tab$cv <- vapply(dots,afs_model_cv_rmse,numeric(1)); tab$residual_spatial <- vapply(dots,afs_model_residual_spatial,numeric(1)); tab$residual_variance <- vapply(dots,afs_model_residual_variance,numeric(1))
  tab$sed <- vapply(dots,function(z) tryCatch(as.numeric(afs_sed(z,summary="mean"))[1L],error=function(e)NA_real_),numeric(1)); tab$pev <- vapply(dots,function(z) tryCatch(mean(afs_pev(z)$pev,na.rm=TRUE),error=function(e)NA_real_),numeric(1)); tab$heritability <- vapply(dots,function(z) tryCatch(afs_heritability(z)$estimate[1L],error=function(e)NA_real_),numeric(1)); tab$rank_stability <- NA_real_
  if (!likelihood_comparable) tab[,c("likelihood","aicc","bic")] <- NA_real_
  directions <- c(convergence="max",likelihood="max",aicc="min",bic="min",cv="min",residual_spatial="min",sed="min",pev="min",heritability="max",rank_stability="max",residual_variance="min")
  usable <- criteria[vapply(criteria,function(cc){v<-tab[[cc]]; if(is.logical(v)) v<-as.numeric(v); all(is.finite(v))},logical(1))]
  if (!length(usable)) afs_abort("AFS_E_MODEL_COMPARISON", "None of the requested criteria is available for every eligible candidate.")
  eligible <- which(tab$convergence); if(length(eligible)<1L) afs_abort("AFS_E_MODEL_COMPARISON","No converged candidate remains eligible.")
  pareto_idx <- eligible[afs_pareto_set(tab[eligible,,drop=FALSE],usable,directions)]
  selected <- tab$model[pareto_idx]
  baseline_name <- NULL
  if (!is.null(baseline)) {
    if (afs_is_model(baseline)) {
      hit <- which(vapply(dots,function(z)identical(z$model_hash,baseline$model_hash),logical(1))); if(!length(hit)) afs_abort("AFS_E_MODEL_COMPARISON","The supplied baseline model is not present among the compared candidates."); baseline_name <- names(dots)[hit[1L]]
    } else if (is.character(baseline)&&length(baseline)==1L&&baseline%in%names(dots)) baseline_name <- baseline else afs_abort("AFS_E_MODEL_COMPARISON","`baseline` must be a candidate name or candidate model.")
  }
  if (mode=="scientific" && !is.null(baseline_name) && baseline_name %in% selected) selected <- unique(c(baseline_name,selected))
  weighted <- NULL
  if (mode=="user_weighted") {
    if (is.null(weights)||is.null(names(weights))||any(weights<0)||!all(usable%in%names(weights))) afs_abort("AFS_E_ARGUMENT","`weights` must be a named non-negative vector covering every usable criterion in weighted mode.")
    W <- as.numeric(weights[usable]); if(sum(W)<=0) afs_abort("AFS_E_ARGUMENT","At least one comparison weight must be positive."); W<-W/sum(W)
    score <- rep(0,nrow(tab));
    for(j in seq_along(usable)){cc<-usable[j];v<-as.numeric(tab[[cc]]); if(directions[[cc]]=="max")v<- -v; r<-rank(v,ties.method="average"); score<-score+W[j]*r}
    weighted <- tibble::tibble(model=tab$model,score=score); selected <- tab$model[which.min(score)]
  }
  if(length(selected)>1L) afs_warn("AFS_W_MODEL_EQUIVALENCE",paste0("Multiple candidates remain non-dominated/equivalent: ",paste(selected,collapse=", "),"."))
  routing <- tibble::tibble(decision_id="model-portfolio",mode=mode,criteria_requested=paste(criteria,collapse=","),criteria_used=paste(usable,collapse=","),likelihood_comparable=likelihood_comparable,baseline=baseline_name%||%NA_character_,selected_or_equivalent_set=paste(selected,collapse=","),timestamp=as.character(Sys.time()))
  structure(list(table=tab,criteria_requested=criteria,criteria_used=usable,directions=directions[usable],selected=selected,pareto=tab$model[pareto_idx],baseline=baseline_name,weighted=weighted,routing_log=routing,models=dots,bootstrap=bootstrap),class="afs_comparison")
}
