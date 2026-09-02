#' Detect local anomalies without confusing them with spatial patches
#'
#' @param x Canonical `afs_data` or fitted `afs_model`.
#' @param model Optional fitted model; model residuals are preferred for formal diagnosis.
#' @param neighbors Rook, queen, distance, or k-nearest neighborhood rule.
#' @param statistic Neighbor-z, local Moran, or conditional-residual statistic.
#' @param permutations Number of permutation draws for local Moran inference.
#' @param seed Reproducibility seed.
#' @param ... Passed to `afs_neighbor_map()`.
#' @return S3 `afs_local_anomaly` tibble with neighborhood support and edge status.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' afs_local_anomaly(x,statistic="neighbor_z")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_local_anomaly(m,statistic="conditional_residual")
#' afs_local_anomaly(m,statistic="local_moran",permutations=99,seed=12)
#' @export
afs_local_anomaly <- function(x, model = NULL, neighbors = "rook",
                              statistic = c("neighbor_z","local_moran","conditional_residual"),
                              permutations = 999, seed = NULL, ...) {
  statistic<-afs_match(statistic,c("neighbor_z","local_moran","conditional_residual"),"statistic")
  if(afs_is_model(x)&&is.null(model)) model<-x
  if(!is.null(model)&&!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","`model` must be an `afs_model`.")
  dat<-if(!is.null(model)) model$data else afs_get_data(x)
  z<-if(!is.null(model)) afs_model_residuals(model,"standardized") else as.numeric(dat[[attr(dat,"afs_response",exact=TRUE)]])
  if(statistic=="conditional_residual"&&is.null(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","`conditional_residual` requires a fitted model so design/spatial adjustment is explicit.")
  graph<-afs_neighbor_map(dat,neighbors=neighbors,return_graph=TRUE,...); W<-as.matrix(graph$adjacency); deg<-rowSums(W); n<-length(z)
  if(nrow(W)!=n) afs_abort("AFS_E_COORDINATE_INVALID","Neighborhood graph is not aligned to the target values.")
  local_mean<-local_sd<-score<-p<-rep(NA_real_,n)
  for(i in seq_len(n)){
    jj<-which(W[i,]>0 & is.finite(z)); if(!length(jj)||!is.finite(z[i]))next
    local_mean[i]<-mean(z[jj]); local_sd[i]<-if(length(jj)>1L)stats::sd(z[jj]) else NA_real_
    den<-local_sd[i]; if(!is.finite(den)||den<=sqrt(.Machine$double.eps)) den<-stats::sd(z,na.rm=TRUE)
    score[i]<-(z[i]-local_mean[i])/den
    if(statistic!="local_moran") p[i]<-2*stats::pnorm(-abs(score[i]))
  }
  if(statistic=="local_moran"){
    if(!is.numeric(permutations)||length(permutations)!=1L||is.na(permutations)||permutations<0||permutations!=as.integer(permutations)) afs_abort("AFS_E_ARGUMENT","`permutations` must be a non-negative integer.")
    zz<-(z-mean(z,na.rm=TRUE)); m2<-mean(zz[is.finite(zz)]^2); if(!is.finite(m2)||m2<=0) afs_abort("AFS_E_ARGUMENT","Local Moran is undefined for a constant target.")
    valid <- is.finite(zz)
    Wv <- W[valid, valid, drop = FALSE]
    Wvrs <- Wv / pmax(rowSums(Wv), 1)
    sv <- (zz[valid] / m2) * as.numeric(Wvrs %*% zz[valid])
    score[] <- NA_real_; score[valid] <- sv
    if(permutations>0L){
      nullv<-afs_with_seed(seed,replicate(permutations,{zp<-sample(zz[valid],replace=FALSE);(zp/m2)*as.numeric(Wvrs%*%zp)}))
      if (permutations == 1L) nullv <- matrix(nullv, ncol = 1L)
      vi <- which(valid)
      for(k in seq_along(vi)) p[vi[k]]<-(1+sum(abs(nullv[k,])>=abs(score[vi[k]]),na.rm=TRUE))/(permutations+1)
    }
  }
  roles<-attr(dat,"afs_roles",exact=TRUE); edge<-deg<max(deg); flagged<-is.finite(p)&p<.05
  out<-tibble::tibble(plot_id=as.character(dat[[roles$plot_id]]),value=z,neighbor_n=deg,edge=edge,local_mean=local_mean,local_sd=local_sd,statistic=score,p_value=p,flagged=flagged,method=statistic,neighbors=neighbors)
  class(out)<-c("afs_local_anomaly","tbl_df","tbl","data.frame")
  if(any(deg<2L)) afs_warn("AFS_W_NEIGHBOR_SUPPORT","One or more plots have fewer than two local neighbors; local anomaly statistics at field edges should be interpreted cautiously.")
  if(any(flagged,na.rm=TRUE)) afs_warn("AFS_W_SPATIAL_CONFOUNDING","A local flag may represent a legitimate spatial patch. Compare local anomalies with residual maps and variograms before any data-quality decision.")
  out
}
