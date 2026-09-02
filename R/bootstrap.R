#' Design-aware and spatial bootstrap engine
#'
#' Resampling is explicit about the dependence unit. Independent plot bootstrap
#' is intentionally not offered as a default method for field experiments.
#'
#' @param model Optional fitted `afs_model` used for simulation/refitting.
#' @param data Optional canonical data when a model is not required by the route.
#' @param design Optional `AfsDesign`.
#' @param method Parametric, conditional-spatial, spatial-block, or design-cluster bootstrap.
#' @param B Number of bootstrap replicates.
#' @param block Spatial-block definition; a column name or vector aligned to plots.
#' @param cluster Experimental cluster definition; defaults to declared block when available.
#' @param refit Refit the model on every resampled response.
#' @param seed Reproducibility seed.
#' @param parallel Use optional `future.apply`.
#' @param spec Optional `AfsBootstrapSpec`.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_bootstrap` retaining per-replicate seeds, failures, recipes, and optional refits.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_bootstrap(m,method="parametric",B=5,seed=7,refit=FALSE)
#' afs_bootstrap(m,method="design_cluster",B=5,cluster="block",seed=7,refit=FALSE)
#' \dontrun{afs_bootstrap(m,method="spatial_block",B=199,seed=7,refit=TRUE)}
#' @export
afs_bootstrap <- function(model = NULL, data = NULL, design = NULL,
                          method = c("parametric","conditional_spatial","spatial_block","design_cluster"),
                          B = 999, block = NULL, cluster = NULL, refit = TRUE,
                          seed = NULL, parallel = FALSE, spec = NULL, ...) {
  method_missing<-missing(method);B_missing<-missing(B);seed_missing<-missing(seed);parallel_missing<-missing(parallel)
  if(!is.null(spec)){
    if(!afs_is_s7(spec,AfsBootstrapSpec)) afs_abort("AFS_E_ARGUMENT","`spec` must be an `AfsBootstrapSpec`.")
    if(method_missing&&!is.null(afs_prop(spec,"method")))method<-afs_prop(spec,"method")
    if(B_missing&&!is.null(afs_prop(spec,"B")))B<-afs_prop(spec,"B")
    if(seed_missing&&!is.null(afs_prop(spec,"seed")))seed<-afs_prop(spec,"seed")
    if(parallel_missing&&!is.null(afs_prop(spec,"parallel")))parallel<-afs_prop(spec,"parallel")
    ru<-afs_prop(spec,"resampling_unit"); if(is.null(block)&&identical(method,"spatial_block"))block<-ru; if(is.null(cluster)&&identical(method,"design_cluster"))cluster<-ru
  }
  method<-afs_match(method,c("parametric","conditional_spatial","spatial_block","design_cluster"),"method");afs_assert_flag(refit,"refit");afs_assert_flag(parallel,"parallel")
  if(is.null(model)||!afs_is_model(model)) afs_abort("AFS_E_BACKEND_CAPABILITY","The general 0.7.0 bootstrap engine requires a fitted `afs_model` so the response-generating process and refit recipe are explicit.")
  if(!is.null(data) && !identical(attr(afs_get_data(data),"afs_hash",exact=TRUE),model$data_hash)) afs_abort("AFS_E_DESIGN_INCONSISTENT","Explicit `data` must match the fitted model data state in 0.7.0.")
  if(!is.null(design)&&!identical(afs_prop(design,"metadata")$data_hash,model$data_hash)) afs_abort("AFS_E_DESIGN_INCONSISTENT","Explicit `design` does not match the fitted model data state.")
  seeds<-afs_seed_stream(B,seed); one<-function(s){
    tryCatch(afs_with_seed(s,{
      yy<-afs_simulate_model_response(model,method,block=block,cluster=cluster)
      bd<-afs_recanonicalize_response(model$data,yy,metadata_note=paste0("bootstrap method=",method," seed=",s))
      rf<-if(refit)afs_refit_model_template(model,bd) else NULL
      list(status="ok",seed=as.integer(s),data_hash=attr(bd,"afs_hash",exact=TRUE),response=yy,refit=rf,message=NA_character_)
    }),error=function(e)list(status="failed",seed=as.integer(s),data_hash=NA_character_,response=NULL,refit=NULL,message=conditionMessage(e)))
  }
  reps<-if(parallel){if(!requireNamespace("future.apply",quietly=TRUE))afs_abort("AFS_E_BACKEND_MISSING","`parallel=TRUE` requires optional package `future.apply`.");future.apply::future_lapply(seeds,one,future.seed=TRUE)}else lapply(seeds,one)
  stat<-tibble::tibble(replicate=seq_along(reps),seed=vapply(reps,`[[`,integer(1),"seed"),status=vapply(reps,`[[`,character(1),"status"),message=vapply(reps,function(z)z$message%||%NA_character_,character(1)))
  fail<-stat[stat$status!="ok",,drop=FALSE];if(nrow(fail))afs_warn("AFS_W_BOOTSTRAP_FAILURES",paste0(nrow(fail)," of ",B," bootstrap replicates failed and remain recorded."))
  structure(list(method=method,B=as.integer(B),seed=seed,seeds=seeds,replicates=reps,status=stat,failures=fail,n_success=sum(stat$status=="ok"),refit=refit,model_hash=model$model_hash,data_hash=model$data_hash,spec=spec,
                 routing_log=tibble::tibble(step="bootstrap",method=method,B=as.integer(B),success=sum(stat$status=="ok"),failed=nrow(fail),rule="dependence-aware resampling; no iid plot bootstrap")),class="afs_bootstrap")
}
