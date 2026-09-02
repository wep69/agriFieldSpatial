#' Evaluate future designs across spatial uncertainty
#'
#' Uses common truth-state identifiers across all candidates when `paired_truth`
#' is `TRUE`, preventing a candidate from receiving a more favorable simulation
#' distribution merely because of independent random draws.
#'
#' @param candidates `afs_design_candidates`.
#' @param spatial_uncertainty Explicit list/distribution of plausible truth states.
#' @param analysis Analysis rule passed to the operating-characteristic engine.
#' @param metrics Metrics to summarize.
#' @param n_sim Number of paired truth states.
#' @param seed Reproducible seed.
#' @param paired_truth Use identical truth IDs/seeds across candidate designs.
#' @param parallel Optional future-based parallelization at the candidate level.
#' @param ... Passed to `afs_power()`, including `target` and `effect`.
#' @return S3 `afs_design_evaluation` with replicate and candidate summaries.
#' @examples
#' f <- AfsField(field_id="f",row=rep(1:8,each=8),col=rep(1:8,8),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
#' cs <- afs_design_candidates(f,c("A","B","C","D"),designs=c("rcbd","row_column"),constraints=list(reps=4),n_candidates=4,seed=801)
#' truth <- list(list(intercept=10,treatment_effects=c(A=0,B=.2,C=.5,D=.8),response=list(family="gaussian",sd=1)))
#' afs_design_evaluate(cs,truth,metrics=c("power","failure_rate"),n_sim=20,seed=802,target="test",effect=c("A","D"))
#' afs_design_evaluate(cs,truth,metrics=c("rank_accuracy","failure_rate"),n_sim=20,seed=803,target="selection",effect=list(top_k=2))
#' afs_design_evaluate(cs,truth,metrics=c("coverage","rmse","failure_rate"),n_sim=20,seed=804,target="prediction")
#' @export
afs_design_evaluate <- function(candidates, spatial_uncertainty,
                                analysis = "recommended",
                                metrics = c("power","pev","sed","coverage","rank_accuracy"),
                                n_sim = 1000, seed = NULL,
                                paired_truth = TRUE, parallel = FALSE, ...) {
  if(!inherits(candidates,"afs_design_candidates")) afs_abort("AFS_E_DESIGN_CAPACITY","`candidates` must be an `afs_design_candidates` object.")
  if(length(candidates$candidates)<2L) afs_abort("AFS_E_DESIGN_CAPACITY","At least two feasible candidate designs are required for comparative evaluation.")
  n_sim<-afs_assert_positive_integer(n_sim,"n_sim"); afs_assert_flag(paired_truth,"paired_truth"); afs_assert_flag(parallel,"parallel")
  metrics<-unique(as.character(metrics)); allowed<-c("power","type1_error","bias","rmse","pev","sed","coverage","rank_accuracy","selection_accuracy","failure_rate")
  bad<-setdiff(metrics,allowed); if(length(bad)) afs_abort("AFS_E_POWER_TARGET",paste0("Unsupported design-evaluation metric(s): ",paste(bad,collapse=", "),"."))
  dots<-list(...); target<-as.character(dots$target%||%"test")[1L]; effect<-dots$effect%||%NULL; alpha<-as.numeric(dots$alpha%||%.05)
  states<-afs_truth_state_list(spatial_uncertainty,n_sim); truth_ids<-seq_len(n_sim); common_seeds<-afs_sim_seed_stream(n_sim,seed)
  eval_one<-function(nm) {
    des<-candidates$candidates[[nm]]; rr<-vector("list",n_sim)
    for(i in seq_len(n_sim)) {
      si<-if(paired_truth) common_seeds[[i]] else afs_sim_seed_stream(1,common_seeds[[i]]+match(nm,names(candidates$candidates))*10007L)[[1L]]
      rr[[i]]<-tryCatch(afs_power_one(des,states[[i]],analysis,effect,alpha,target,si),error=function(e)list(success=FALSE,error=conditionMessage(e),seed=si))
    }
    ok<-vapply(rr,function(z)isTRUE(z$success),logical(1)); df<-tibble::tibble(candidate_id=nm,truth_id=truth_ids,seed=vapply(rr,function(z)as.integer(z$seed%||%NA_integer_),integer(1)),success=ok)
    pull<-function(x)vapply(rr,function(z)as.numeric(z[[x]]%||%NA_real_)[1L],numeric(1))
    df$power<-pull("reject"); df$type1_error<-df$power; df$bias<-pull("bias"); df$rmse<-pull("rmse"); df$pev<-pull("pev"); df$sed<-pull("sed"); df$coverage<-pull("coverage"); df$rank_accuracy<-pull("rank_accuracy"); df$selection_accuracy<-pull("selection_accuracy"); df$failure_rate<-as.numeric(!ok)
    attr(df,"messages")<-vapply(rr,function(z)z$error%||%NA_character_,character(1)); df
  }
  ids<-names(candidates$candidates)
  tabs<-if(parallel){if(!requireNamespace("future.apply",quietly=TRUE))afs_abort("AFS_E_BACKEND_MISSING","`parallel=TRUE` requires future.apply.");future.apply::future_lapply(ids,eval_one,future.seed=TRUE)}else lapply(ids,eval_one)
  reps<-tibble::as_tibble(do.call(rbind,tabs)); summaries<-list()
  for(nm in ids){dd<-reps[reps$candidate_id==nm,,drop=FALSE]; row<-data.frame(candidate_id=nm,n_attempted=nrow(dd),n_success=sum(dd$success),stringsAsFactors=FALSE); for(m in metrics){v<-dd[[m]]; good<-dd$success&is.finite(v); row[[m]]<-if(any(good))mean(v[good])else NA_real_; row[[paste0(m,"_mcse")]]<-if(sum(good)>1L)stats::sd(v[good])/sqrt(sum(good))else NA_real_}; row$failure_rate<-mean(!dd$success); summaries[[length(summaries)+1L]]<-row}
  summary<-tibble::as_tibble(do.call(rbind,summaries)); failures<-reps[!reps$success,c("candidate_id","truth_id","seed"),drop=FALSE]
  if(nrow(failures)) afs_warn("AFS_W_BOOTSTRAP_FAILURES","One or more future-design simulation/fitting attempts failed. Failures remain candidate-specific and are not discarded from reporting.")
  structure(list(summary=summary,replicates=reps,failures=failures,candidates=candidates,spatial_uncertainty=spatial_uncertainty,metrics=metrics,target=target,effect=effect,n_sim=n_sim,paired_truth=paired_truth,truth_ids=truth_ids,seeds=common_seeds,routing_log=tibble::tibble(step="design_evaluation",paired_truth=paired_truth,n_candidates=length(ids),n_truth=n_sim,target=target)),class="afs_design_evaluation")
}
