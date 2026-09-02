#' Compare treatment/genotype rank stability
#'
#' @param ... Fitted models or `afs_genetic` objects.
#' @param term Genotype/treatment role.
#' @param reference Optional reference name/object; defaults to first candidate.
#' @param metrics Spearman, Kendall, top-k overlap, and/or mean rank change.
#' @param k Top-k set size.
#' @param uncertainty Optional externally generated uncertainty metadata.
#' @return S3 `afs_rank_stability` with pairwise metrics and aligned ranks.
#' @examples
#' g1 <- structure(list(estimates=tibble::tibble(level=letters[1:4],estimate=c(4,3,2,1))),class="afs_genetic")
#' g2 <- structure(list(estimates=tibble::tibble(level=letters[1:4],estimate=c(4,2,3,1))),class="afs_genetic")
#' afs_rank_stability(a=g1,b=g2,k=2)
#' afs_rank_stability(a=g1,b=g2,metrics=c("spearman","rank_change"))
#' afs_rank_stability(a=g1,b=g2,reference="a",k=3)
#' @export
afs_rank_stability <- function(..., term="genotype", reference=NULL, metrics=c("spearman","kendall","top_k_overlap","rank_change"), k=10, uncertainty=NULL) {
  dots<-list(...); if(length(dots)<2L)afs_abort("AFS_E_MODEL_COMPARISON","At least two rank sources are required.");nm<-names(dots);if(is.null(nm))nm<-rep("",length(dots));nm[!nzchar(nm)]<-paste0("candidate_",which(!nzchar(nm)));names(dots)<-make.unique(nm)
  metrics<-unique(as.character(metrics));allowed<-c("spearman","kendall","top_k_overlap","rank_change");bad<-setdiff(metrics,allowed);if(length(bad))afs_abort("AFS_E_ARGUMENT",paste0("Unsupported rank metric(s): ",paste(bad,collapse=", "),"."));if(!is.numeric(k)||length(k)!=1L||!is.finite(k)||k<1)afs_abort("AFS_E_ARGUMENT","`k` must be a positive integer.");k<-as.integer(k)
  extract<-function(z){if(inherits(z,"afs_genetic"))g<-z else if(afs_is_model(z)){role<-afs_genetic_term_role(z,term);g<-if(role=="fixed")afs_blue(z,term,interval=FALSE,vcov=FALSE)else afs_blup(z,term,reliability=FALSE)}else afs_abort("AFS_E_ARGUMENT","Rank sources must be `afs_model` or `afs_genetic` objects.");dd<-g$estimates;if(!all(c("level","estimate")%in%names(dd)))afs_abort("AFS_E_BACKEND_CAPABILITY","Genetic table must contain `level` and `estimate`.");dd[,c("level","estimate"),drop=FALSE]}
  tabs<-lapply(dots,extract);common<-Reduce(intersect,lapply(tabs,function(z)as.character(z$level)));if(length(common)<2L)afs_abort("AFS_E_MODEL_COMPARISON","Rank sources have fewer than two common levels.")
  ranks<-lapply(tabs,function(z){v<-z$estimate[match(common,z$level)];setNames(rank(-v,ties.method="average"),common)})
  refname<-if(is.null(reference))names(dots)[1L] else if(is.character(reference)&&length(reference)==1L&&reference%in%names(dots))reference else afs_abort("AFS_E_ARGUMENT","`reference` must be NULL or a candidate name.");rr<-ranks[[refname]]
  rows<-lapply(setdiff(names(ranks),refname),function(n){r<-ranks[[n]];sp<-suppressWarnings(stats::cor(rr,r,method="spearman"));ke<-suppressWarnings(stats::cor(rr,r,method="kendall"));kk<-min(k,length(common));topr<-names(sort(rr))[seq_len(kk)];topc<-names(sort(r))[seq_len(kk)];ov<-length(intersect(topr,topc))/kk;md<-mean(abs(rr-r));data.frame(reference=refname,candidate=n,spearman=sp,kendall=ke,top_k_overlap=ov,rank_change=md,n_common=length(common),k=kk,stringsAsFactors=FALSE)})
  tab<-tibble::as_tibble(do.call(rbind,rows));structure(list(table=tab,ranks=ranks,common_levels=common,metrics=metrics,reference=refname,uncertainty=uncertainty),class="afs_rank_stability")
}
