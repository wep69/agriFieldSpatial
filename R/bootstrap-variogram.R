#' Bootstrap variogram parameters and family-selection stability
#'
#' @param vgm_or_fit Empirical `afs_variogram`, one `afs_vgm_fit`, or an `afs_vgm_fit_list`.
#' @param data Optional original canonical data; normally recovered from the variogram.
#' @param method Parametric covariance simulation or regular-grid spatial-block shift.
#' @param B Number of replicates.
#' @param refit_candidates Refit the supplied candidate family/families.
#' @param seed Reproducibility seed.
#' @param ... Reserved.
#' @return S3 `afs_bootstrap` with parameter draws and attempted/successful selection frequencies.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' v <- afs_variogram(m,n_lags=8); f <- afs_variogram_fit(v,family="exponential")
#' afs_variogram_boot(f,B=5,seed=9)
#' afs_variogram_boot(f,method="spatial_block",B=5,seed=9)
#' \dontrun{afs_variogram_boot(f,B=999,seed=260901)}
#' @export
afs_variogram_boot <- function(vgm_or_fit, data = NULL, method = c("parametric","spatial_block"),
                               B = 999, refit_candidates = TRUE, seed = NULL, ...) {
  method <- afs_match(method,c("parametric","spatial_block"),"method")
  afs_assert_flag(refit_candidates,"refit_candidates")
  seeds <- afs_seed_stream(B,seed)
  fits <- NULL
  if(inherits(vgm_or_fit,"afs_vgm_fit")) { fits<-list(vgm_or_fit); vgm<-vgm_or_fit$variogram }
  else if(inherits(vgm_or_fit,"afs_vgm_fit_list")) { fits<-unclass(vgm_or_fit); vgm<-fits[[1L]]$variogram }
  else if(inherits(vgm_or_fit,"afs_variogram")) vgm<-vgm_or_fit
  else afs_abort("AFS_E_VARIOGRAM_INVALID","`vgm_or_fit` must be an empirical/fitted agriFieldSpatial variogram object.")
  dat <- if(!is.null(data)) afs_get_data(data) else vgm$source_data
  if(is.null(dat)) afs_abort("AFS_E_VARIOGRAM_INVALID","Original canonical data are required for variogram bootstrap.")
  if(is.null(fits) && refit_candidates) afs_abort("AFS_E_VARIOGRAM_INVALID","`refit_candidates=TRUE` requires one or more fitted variogram candidates so family/parameter recipes are frozen.")
  if(method=="parametric" && is.null(fits)) afs_abort("AFS_E_VARIOGRAM_INVALID","Parametric variogram bootstrap requires fitted covariance parameters.")
  roles <- attr(dat,"afs_roles",exact=TRUE); pid_col <- attr(dat,"afs_plot_id",exact=TRUE); resp <- attr(dat,"afs_response",exact=TRUE)
  target_idx <- match(vgm$plot_id, as.character(dat[[pid_col]]))
  if(anyNA(target_idx)) afs_abort("AFS_E_VARIOGRAM_INVALID","Variogram plot IDs cannot be aligned to the canonical data state.")
  shift_values <- function(values) {
    if(is.null(roles$row)||is.null(roles$col)) afs_abort("AFS_E_REPLICATION","Spatial-block variogram bootstrap requires row/column geometry.")
    rr<-sort(unique(dat[[roles$row]][target_idx])); cc<-sort(unique(dat[[roles$col]][target_idx]))
    if(length(rr)*length(cc)!=length(target_idx)) afs_abort("AFS_E_REPLICATION","Automatic spatial-block variogram bootstrap requires the variogram target itself to form a complete rectangular grid.")
    rix<-match(dat[[roles$row]][target_idx],rr); cix<-match(dat[[roles$col]][target_idx],cc)
    M<-matrix(NA_real_,nrow=length(rr),ncol=length(cc)); M[cbind(rix,cix)]<-values
    if(anyNA(M)) afs_abort("AFS_E_REPLICATION","Variogram target does not fill a complete rectangular grid.")
    sr<-sample.int(length(rr),1L)-1L; sc<-sample.int(length(cc),1L)-1L
    M2<-M[((seq_along(rr)-1L+sr)%%length(rr))+1L,((seq_along(cc)-1L+sc)%%length(cc))+1L,drop=FALSE]
    M2[cbind(rix,cix)]
  }
  refit_one <- function(vb, template) {
    eng <- template$backend %||% "native"
    tryCatch(afs_variogram_fit(vb,family=template$family,method=template$method,
                               anisotropy=template$anisotropy,bounds=template$bounds %||% NULL,
                               backend=eng),
             error=function(e) structure(list(family=template$family,status="failed",parameters=list(),method=template$method,backend=eng,message=conditionMessage(e),variogram=vb),class="afs_vgm_fit"))
  }
  sim_one <- function(s) tryCatch(afs_with_seed(s,{
    vals <- vgm$values
    if(method=="parametric") {
      base<-fits[[1L]]; p<-base$parameters
      C<-afs_vgm_covariance(vgm$coords,base$family,p$nugget,p$psill,p$range,p$shape,base$anisotropy,jitter=1e-10)
      vals<-afs_chol_sim(rep(0,length(vals)),C)
    } else vals <- shift_values(vals)
    yy<-as.numeric(dat[[resp]]); yy[target_idx]<-vals
    tmp<-afs_recanonicalize_response(dat,response_values=yy,metadata_note=paste0("variogram bootstrap method=",method," seed=",s))
    vb<-suppressWarnings(afs_variogram(tmp,variable=resp,coordinates=vgm$coordinate_system,estimator=vgm$estimator,
                                       cutoff=vgm$cutoff,width=vgm$width,n_lags=vgm$n_lags,backend="native"))
    vb$adjusted<-vgm$adjusted; vb$target<-vgm$target
    if(!refit_candidates) return(list(status="ok",seed=s,vgm=vb,fits=NULL,selected=NA_character_,message=NA_character_))
    fl<-lapply(fits,function(template) refit_one(vb,template)); ok<-vapply(fl,function(z)identical(z$status,"ok"),logical(1))
    sel<-NA_character_
    if(sum(ok)==1L) sel<-fl[[which(ok)[1L]]]$family
    else if(sum(ok)>1L) sel<-paste(afs_variogram_rank(fl[ok])$selected,collapse=";")
    list(status="ok",seed=s,vgm=vb,fits=fl,selected=sel,message=NA_character_)
  }),error=function(e)list(status="failed",seed=s,vgm=NULL,fits=NULL,selected=NA_character_,message=conditionMessage(e)))
  reps<-lapply(seeds,sim_one); rows<-list()
  for(i in seq_along(reps)) { z<-reps[[i]]; if(!is.null(z$fits)) for(f in z$fits) {
    p<-f$parameters %||% list(); rows[[length(rows)+1L]]<-data.frame(replicate=i,seed=z$seed,family=f$family,status=f$status,
      nugget=p$nugget%||%NA_real_,psill=p$psill%||%NA_real_,range=p$range%||%NA_real_,shape=p$shape%||%NA_real_,
      selected=grepl(paste0("(^|;)",f$family,"(;|$)"),z$selected%||%""),message=f$message%||%z$message%||%NA_character_,stringsAsFactors=FALSE)
  }}
  draws<-if(length(rows))tibble::as_tibble(do.call(rbind,rows)) else tibble::tibble()
  status<-tibble::tibble(replicate=seq_along(reps),seed=seeds,status=vapply(reps,`[[`,character(1),"status"),selected=vapply(reps,function(z)z$selected%||%NA_character_,character(1)),message=vapply(reps,function(z)z$message%||%NA_character_,character(1)))
  fail<-status[status$status!="ok",,drop=FALSE]
  if(nrow(fail)) afs_warn("AFS_W_BOOTSTRAP_FAILURES",paste0(nrow(fail)," variogram bootstrap replicates failed and remain in the attempted denominator."))
  sf<-if(nrow(draws)) {
    fams<-unique(draws$family); tibble::tibble(family=fams,
      attempted=vapply(fams,function(f)sum(draws$family==f),integer(1)),
      successful=vapply(fams,function(f)sum(draws$family==f & draws$status=="ok"),integer(1)),
      selected=vapply(fams,function(f)sum(draws$family==f & draws$selected,na.rm=TRUE),integer(1)),
      selection_frequency_attempted=vapply(fams,function(f)sum(draws$family==f & draws$selected,na.rm=TRUE)/sum(draws$family==f),numeric(1)),
      selection_frequency_successful=vapply(fams,function(f){den<-sum(draws$family==f & draws$status=="ok");if(den)sum(draws$family==f & draws$selected,na.rm=TRUE)/den else NA_real_},numeric(1)))
  } else tibble::tibble()
  structure(list(method=method,B=as.integer(B),seeds=seeds,replicates=reps,status=status,draws=draws,
                 selection_frequency=sf,failures=fail,n_success=sum(status$status=="ok"),source_hash=vgm$object_hash,
                 routing_log=tibble::tibble(step="variogram_bootstrap",method=method,B=as.integer(B),rule="attempted and successful denominators retained")),
            class="afs_bootstrap")
}
