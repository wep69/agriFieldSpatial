#' Simulate complete agricultural field experiments
#'
#' Combines declared design/treatment truth, optional genetic truth, a spatial
#' process, and the observation family. Every latent component is retained.
#'
#' @param design An `AfsDesign`.
#' @param truth Named list of explicit treatment/genotype/intercept truth.
#' @param spatial Optional spatial specification or `afs_simulation` object.
#' @param genetic Optional named genotype effects or list with `effects`/`variance`.
#' @param response Response-generation list; native families are gaussian, poisson, and binomial.
#' @param n Number of experiments.
#' @param seed Reproducible seed.
#' @param backend `auto`, `native`, `FieldSimR`, or `gstat` orchestration preference.
#' @param return_truth Retain all latent components and truth metadata.
#' @param ... Reserved documented extensions.
#' @return S3 `afs_simulation`.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",random="genotype")
#' ge <- setNames(seq(-1,1,length.out=length(unique(afs_wheat_grid$genotype))),sort(unique(afs_wheat_grid$genotype)))
#' afs_simulate(d, truth=list(intercept=10,genotype_effects=ge), spatial=list(model="matern",variance=1,range=4,nugget=.2), response=list(family="gaussian",sd=.5), seed=401)
#' afs_simulate(d, truth=list(intercept=2), genetic=list(variance=.4,seed=3), spatial=list(model="exponential",variance=.3,range=3), n=2, seed=402)
#' afs_simulate(d, truth=list(intercept=-1,genotype_effects=ge/4), spatial=list(model="gaussian",variance=.2,range=4), response=list(family="binomial",size=1), seed=403)
#' @export
afs_simulate <- function(design, truth, spatial = NULL, genetic = NULL,
                         response = list(family = "gaussian"), n = 1,
                         seed = NULL, backend = "auto", return_truth = TRUE, ...) {
  if (!afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","`design` must be an `AfsDesign`.")
  afs_assert_flag(return_truth,"return_truth"); n <- afs_assert_positive_integer(n,"n")
  if (!is.character(backend)||length(backend)!=1L||is.na(backend)||!backend%in%c("auto","native","FieldSimR","gstat")) afs_abort("AFS_E_BACKEND_CAPABILITY","`backend` must be auto, native, FieldSimR, or gstat.")
  dat <- afs_design_support_data(design); field <- afs_design_field(design)
  seeds <- afs_sim_seed_stream(n,seed); truth_base <- afs_truth_effect(dat,design,truth,genetic)
  draws <- vector("list",n); truth_draws <- vector("list",n); failures <- list()
  for(j in seq_len(n)) {
    sj <- seeds[[j]]
    spatial_component <- rep(0,nrow(dat)); spatial_truth <- NULL
    if (!is.null(spatial)) {
      if (inherits(spatial,"afs_simulation")) {
        k <- ((j-1L) %% length(spatial$draws))+1L
        sd <- spatial$draws[[k]]
        nm <- intersect(c("spatial","field_error"),names(sd))
        if (!length(nm) || nrow(sd)!=nrow(dat)) afs_abort("AFS_E_COORDINATE_INVALID","Supplied spatial simulation is not aligned to the design plots.")
        spatial_component <- as.numeric(sd[[nm[[1L]]]]); spatial_truth <- spatial$truth
      } else if (is.list(spatial)) {
        args <- spatial
        sp_backend <- args$engine %||% if (backend %in% c("gstat","native")) backend else "native"
        args$engine <- NULL
        ss <- do.call(afs_simulate_spatial,c(list(layout=field,n=1,seed=sj+17L,engine=sp_backend),args))
        spatial_component <- as.numeric(ss$draws[[1L]]$spatial); spatial_truth <- ss$truth
      } else afs_abort("AFS_E_ARGUMENT","`spatial` must be NULL, a named spatial specification, or an `afs_simulation` object.")
    }
    eta <- truth_base$eta + spatial_component
    rr <- afs_response_draw(eta,response,seed=sj+31L)
    out <- dat; out$.afs_truth_mean <- eta; out$.afs_spatial <- spatial_component; out$.afs_response_noise <- rr$response_noise; out$.afs_response <- rr$value; out$.afs_sim_id <- j
    draws[[j]] <- out
    truth_draws[[j]] <- list(base=truth_base$components,spatial=spatial_truth,eta=eta,response=rr$metadata,family=rr$family)
  }
  truth_out <- if(return_truth) list(user=truth,genetic=genetic,response=response,draws=truth_draws) else list(return_truth=FALSE)
  routing <- tibble::tibble(step="simulate_experiment",backend=backend,n=n,seed=as.integer(seed%||%260901L),truth_retained=return_truth)
  afs_new_simulation(draws,truth_out,seeds,design=design,field=field,engine=backend,component="experiment",routing_log=routing,backend_diagnostics=list(failures=failures))
}
