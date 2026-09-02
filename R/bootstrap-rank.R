#' Bootstrap genotype/treatment rank uncertainty
#'
#' @param model Fitted model with a fixed or random genotype/treatment estimand.
#' @param term Genetic/treatment term.
#' @param B Number of bootstrap replicates.
#' @param method Parametric bootstrap in 0.7.0.
#' @param top_k One or more top-k set sizes.
#' @param seed Reproducibility seed.
#' @param ... Reserved.
#' @return S3 `afs_rank_bootstrap` with rank draws, rank intervals and top-k probabilities.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_rank_boot(m,B=5,top_k=5,seed=31)
#' afs_rank_boot(m,B=5,top_k=c(3,5),seed=31)
#' \dontrun{afs_rank_boot(m,B=999,top_k=c(5,10),seed=260901)}
#' @export
afs_rank_boot <- function(model, term = "genotype", B = 999, method = "parametric",
                          top_k = c(5,10), seed = NULL, ...) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "`model` must be an `afs_model`.")
  if (!identical(method,"parametric")) afs_abort("AFS_E_ARGUMENT", "`afs_rank_boot()` validates `method='parametric'` in 0.7.0.")
  if(!is.numeric(top_k)||!length(top_k)||any(!is.finite(top_k))||any(top_k<1)) afs_abort("AFS_E_ARGUMENT","`top_k` must contain positive integers.")
  top_k <- unique(as.integer(top_k)); seeds <- afs_seed_stream(B,seed)
  base_role <- afs_genetic_term_role(model,term)
  one <- function(i) tryCatch(afs_with_seed(seeds[[i]],{
    yy<-afs_simulate_model_response(model,"parametric");bd<-afs_recanonicalize_response(model$data,yy,metadata_note=paste0("rank bootstrap seed=",seeds[[i]]));rf<-afs_refit_model_template(model,bd)
    g<-if(base_role=="fixed")afs_blue(rf,term,vcov=FALSE,interval=FALSE) else afs_blup(rf,term,interval=FALSE,reliability=FALSE)
    d<-g$estimates[,c("level","estimate"),drop=FALSE];d$rank<-rank(-d$estimate,ties.method="average");d$replicate<-i;d$seed<-seeds[[i]];d$status<-"ok";d
  }),error=function(e)structure(list(replicate=i,seed=seeds[[i]],message=conditionMessage(e)),class="afs_rank_boot_failure"))
  reps<-lapply(seq_along(seeds),one);ok<-!vapply(reps,inherits,logical(1),what="afs_rank_boot_failure")
  draws<-if(any(ok))tibble::as_tibble(do.call(rbind,reps[ok])) else tibble::tibble()
  fail<-if(any(!ok))tibble::as_tibble(do.call(rbind,lapply(reps[!ok],function(z)data.frame(replicate=z$replicate,seed=z$seed,status="failed",message=z$message,stringsAsFactors=FALSE)))) else tibble::tibble()
  lev<-if(nrow(draws))sort(unique(as.character(draws$level)))else character()
  summ<-if(length(lev))do.call(rbind,lapply(lev,function(L){d<-draws[draws$level==L,,drop=FALSE];data.frame(level=L,n=nrow(d),mean_rank=mean(d$rank),median_rank=median(d$rank),rank_lower=unname(stats::quantile(d$rank,.025)),rank_upper=unname(stats::quantile(d$rank,.975)),mean_estimate=mean(d$estimate),stringsAsFactors=FALSE)}))else data.frame()
  top_rows<-list(); if(nrow(draws)) for(k in top_k){kk<-min(k,length(lev));for(L in lev){d<-draws[draws$level==L,,drop=FALSE];top_rows[[length(top_rows)+1L]]<-data.frame(level=L,k=kk,probability_top_k=mean(d$rank<=kk),n=nrow(d),stringsAsFactors=FALSE)}}
  top<-if(length(top_rows))tibble::as_tibble(do.call(rbind,top_rows))else tibble::tibble()
  if(nrow(fail))afs_warn("AFS_W_BOOTSTRAP_FAILURES",paste0(nrow(fail)," rank-bootstrap replicates failed and remain documented."))
  structure(list(method=method,B=as.integer(B),term=term,role=base_role,seeds=seeds,draws=draws,summary=tibble::as_tibble(summ),top_k=top,failures=fail,n_success=sum(ok),model_hash=model$model_hash),class="afs_rank_bootstrap")
}
