#' Recommend future designs without hiding value judgments
#'
#' Feasibility constraints are applied first. The default returns a Pareto set;
#' minimax and weighted utility require explicit metric semantics. Near-equivalent
#' candidates remain visible rather than being forced into a single winner.
#'
#' @param x `afs_design_evaluation`.
#' @param rule `pareto`, `minimax`, or `weighted`.
#' @param weights Named non-negative weights required for weighted utility.
#' @param constraints Named metric constraints. A scalar is interpreted as a maximum for lower-is-better metrics and a minimum for higher-is-better metrics; length-two values are explicit ranges.
#' @param practical_tolerance Optional named tolerance vector used to retain practically equivalent alternatives.
#' @param ... Optional `directions` and `targets` lists for nonstandard metrics.
#' @return S3 `afs_design_recommendation` with selected set, alternatives, rationale, and routing log.
#' @examples
#' ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B","C"),power=c(.82,.86,.84),sed=c(.42,.47,.39),failure_rate=c(.01,.02,.01)),metrics=c("power","sed","failure_rate")),class="afs_design_evaluation")
#' afs_design_recommend(ev,"pareto")
#' afs_design_recommend(ev,"minimax")
#' afs_design_recommend(ev,"weighted",weights=c(power=.5,sed=.4,failure_rate=.1),practical_tolerance=c(power=.02,sed=.03))
#' @export
afs_design_recommend <- function(x, rule = c("pareto","minimax","weighted"), weights = NULL,
                                 constraints = list(), practical_tolerance = NULL, ...) {
  if(!inherits(x,"afs_design_evaluation")) afs_abort("AFS_E_DESIGN_CAPACITY","`x` must be an `afs_design_evaluation` object.")
  rule<-afs_match(rule,c("pareto","minimax","weighted"),"rule"); tab<-as.data.frame(x$summary); if(!nrow(tab)) afs_abort("AFS_E_DESIGN_CAPACITY","The design evaluation contains no candidates.")
  metrics<-intersect(x$metrics %||% character(),names(tab)); metrics<-setdiff(metrics,c("failure_rate_mcse")); if("failure_rate"%in%names(tab))metrics<-unique(c(metrics,"failure_rate"))
  dots<-list(...); custom_dirs<-dots$directions%||%list(); targets<-dots$targets%||%list()
  dirs<-setNames(vapply(metrics,function(m){z<-custom_dirs[[m]]%||%afs_metric_direction(m); if(is.na(z)||!length(z))"min"else z},character(1)),metrics)
  finite_all<-metrics[vapply(metrics,function(m)all(is.finite(tab[[m]])),logical(1))]; if(!length(finite_all)) afs_abort("AFS_E_POWER_TARGET","No evaluated metric is finite for every candidate; recommendation cannot hide missing metric support.")
  metrics<-finite_all; dirs<-dirs[metrics]
  feasible<-rep(TRUE,nrow(tab)); reasons<-rep("",nrow(tab))
  if(length(constraints)) {
    if(is.null(names(constraints))) afs_abort("AFS_E_DESIGN_CAPACITY","`constraints` must be a named list keyed by evaluated metric.")
    for(m in names(constraints)) {
      if(!m%in%names(tab)) afs_abort("AFS_E_DESIGN_CAPACITY",paste0("Constraint metric `",m,"` is not present in the design evaluation."))
      c0<-constraints[[m]]
      if(!is.numeric(c0)||!length(c0)||length(c0)>2L||any(!is.finite(c0))) afs_abort("AFS_E_DESIGN_CAPACITY",paste0("Constraint `",m,"` must be one finite scalar or c(min,max)."))
      if(length(c0)==2L) ok<-tab[[m]]>=min(c0)&tab[[m]]<=max(c0) else {d<-dirs[[m]]%||%afs_metric_direction(m); ok<-if(d%in%c("max","target"))tab[[m]]>=c0 else tab[[m]]<=c0}
      reasons[!ok]<-paste0(reasons[!ok],ifelse(nzchar(reasons[!ok]),"; ",""),m," constraint"); feasible<-feasible&ok
    }
  }
  if(!any(feasible)) afs_abort("AFS_E_DESIGN_CAPACITY","No candidate remains feasible after applying the declared constraints.")
  tf<-tab[feasible,,drop=FALSE]; regrets<-matrix(NA_real_,nrow(tf),length(metrics),dimnames=list(NULL,metrics))
  for(m in metrics) regrets[,m]<-afs_normalized_regret(tf[[m]],dirs[[m]],target=targets[[m]]%||%if(m=="coverage")0.95 else NULL)
  selected_idx<-integer(); score<-NULL
  if(rule=="pareto") {
    pareto_dirs<-setNames(ifelse(dirs[metrics]%in%c("max"),"max","min"),metrics)
    # target/minabs criteria are Pareto-screened on regret, max/min directly on raw metric.
    ptab<-tf
    for(m in metrics) if(dirs[[m]]%in%c("target","minabs")) ptab[[m]]<-regrets[,m]
    for(m in metrics) if(dirs[[m]]%in%c("target","minabs")) pareto_dirs[[m]]<-"min"
    selected_idx<-afs_pareto_set(ptab,metrics,pareto_dirs)
  } else if(rule=="minimax") {
    worst<-apply(regrets,1,max,na.rm=TRUE); selected_idx<-which(worst==min(worst)); score<-tibble::tibble(candidate_id=tf$candidate_id,max_regret=worst)
  } else {
    if(is.null(weights)||is.null(names(weights))||any(!is.finite(weights))||any(weights<0)||!all(metrics%in%names(weights))) afs_abort("AFS_E_POWER_TARGET","Weighted recommendation requires explicit named non-negative weights covering every decision metric.")
    w<-as.numeric(weights[metrics]); if(sum(w)<=0) afs_abort("AFS_E_POWER_TARGET","At least one decision weight must be positive."); w<-w/sum(w)
    utility<-as.numeric(regrets%*%w); selected_idx<-which(utility==min(utility)); score<-tibble::tibble(candidate_id=tf$candidate_id,weighted_regret=utility)
  }
  selected<-as.character(tf$candidate_id[selected_idx]); alternatives<-selected
  if(!is.null(practical_tolerance)) {
    if(is.null(names(practical_tolerance))||any(!is.finite(practical_tolerance))||any(practical_tolerance<0)) afs_abort("AFS_E_POWER_TARGET","`practical_tolerance` must be a named non-negative finite vector.")
    tol_metrics<-intersect(names(practical_tolerance),metrics)
    if(length(tol_metrics)) {
      for(i in seq_len(nrow(tf))) for(s in selected_idx) {
        ok<-all(vapply(tol_metrics,function(m)abs(tf[[m]][i]-tf[[m]][s])<=practical_tolerance[[m]],logical(1)))
        if(ok) alternatives<-unique(c(alternatives,as.character(tf$candidate_id[i])))
      }
    }
  }
  if(length(alternatives)>1L) afs_warn("AFS_W_MODEL_EQUIVALENCE",paste0("Several future designs remain Pareto/practically equivalent: ",paste(alternatives,collapse=", "),"."))
  audit<-tab; audit$feasible<-feasible; audit$constraint_reason<-reasons
  structure(list(rule=rule,selected=selected,selected_or_equivalent=alternatives,feasible=as.character(tf$candidate_id),table=tibble::as_tibble(audit),metrics=metrics,directions=dirs,weights=if(rule=="weighted")weights else NULL,constraints=constraints,practical_tolerance=practical_tolerance,regret=tibble::as_tibble(data.frame(candidate_id=tf$candidate_id,as.data.frame(regrets),check.names=FALSE)),score=score,rationale=paste0("Feasibility applied first; decision rule=",rule,"; unavailable metrics cannot participate."),routing_log=tibble::tibble(step="design_recommend",rule=rule,selected=paste(selected,collapse=","),equivalent=paste(alternatives,collapse=","),n_feasible=nrow(tf))),class="afs_design_recommendation")
}
