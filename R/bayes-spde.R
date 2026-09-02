#' Bayesian Matérn/SPDE field-trial analysis with explicit PC priors
#'
#' @param formula Fixed-effect formula.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`.
#' @param coordinates Two metric coordinate columns.
#' @param family INLA response family.
#' @param prior_range Explicit PC prior statement `c(range0, P(range < range0))`.
#' @param prior_sigma Explicit PC prior statement `c(sigma0, P(sigma > sigma0))`.
#' @param genotype Genotype role check.
#' @param mesh Optional prebuilt INLA mesh.
#' @param control INLA/mesh controls.
#' @param seed Optional reproducibility seed retained in metadata.
#' @param ... Passed to the validated INLA SPDE adapter.
#' @return S3 `afs_bayes` with posterior summaries, priors, mesh metadata and diagnostics.
#' @examples
#' \dontrun{b <- afs_bayes_spde(yield ~ genotype + factor(block), wheat_xy, d, prior_range=c(20,.05), prior_sigma=c(5,.05))}
#' \dontrun{b <- afs_bayes_spde(severity ~ treatment, soy_xy, d2, family="binomial", prior_range=c(12,.10), prior_sigma=c(1,.05))}
#' \dontrun{b1 <- afs_bayes_spde(yield ~ treatment, maize_xy, dm, prior_range=c(15,.05), prior_sigma=c(4,.05)); b2 <- afs_bayes_spde(yield ~ treatment, maize_xy, dm, prior_range=c(30,.05), prior_sigma=c(4,.05))}
#' @export
afs_bayes_spde <- function(formula, data, design = NULL, coordinates = c("x","y"),
                           family = "gaussian", prior_range, prior_sigma,
                           genotype = c("auto","fixed","random"), mesh = NULL,
                           control = list(), seed = NULL, ...) {
  dat <- afs_get_data(data); formula <- afs_as_formula(formula)
  genotype <- afs_match(genotype,c("auto","fixed","random"),"genotype")
  prior_range <- afs_bayes_prior_pair(prior_range,"prior_range","lower")
  prior_sigma <- afs_bayes_prior_pair(prior_sigma,"prior_sigma","upper")
  if (!is.null(design) && !afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","`design` must be an `AfsDesign` when supplied.")
  if (genotype != "auto" && !is.null(design)) {
    pol <- afs_prop(design,"fixed_random_policy") %||% list(); g <- afs_prop(design,"genotype")
    if (!is.null(g)) {
      role <- if (g %in% (pol$random_columns %||% character())) "random" else if (g %in% (pol$fixed_columns %||% character())) "fixed" else "unspecified"
      if (role != "unspecified" && role != genotype) afs_abort("AFS_E_DESIGN_INCONSISTENT",paste0("Requested genotype role `",genotype,"` conflicts with the preserved design role `",role,"`."))
    }
  }
  spec <- AfsBayesSpec(backend="INLA",priors=list(range=as.numeric(prior_range),sigma=as.numeric(prior_sigma)),spatial_prior=list(type="pc_matern"),control=control,seed=seed,diagnostics=c("waic","dic","cpo"),metadata=list(release="0.8.0"))
  model <- afs_fit_spde(formula,dat,design,coordinates=coordinates,mesh=mesh,prior_range=as.numeric(prior_range),prior_sigma=as.numeric(prior_sigma),family=family,engine="INLA",control=control,...)
  fit <- model$fit; post <- afs_bayes_inla_summary(fit)
  diag <- list(waic=post$waic,dic=post$dic,cpo_failures=if(is.null(post$cpo)) NA_integer_ else sum(!is.finite(post$cpo)),mesh_nodes=model$backend_diagnostics$mesh_nodes %||% NA_integer_,validation_tier="tier2")
  out <- afs_bayes_bundle("INLA","spde_matern",fit,dat,design,formula,list(range=as.numeric(prior_range),sigma=as.numeric(prior_sigma)),post,diag,
                          tibble::tibble(step="bayes_spde",selected_engine="INLA",family=family,prior_contract="explicit_pc"),seed,
                          approximation=list(type="INLA_SPDE",mesh_nodes=diag$mesh_nodes),metadata=list(spec=spec,model_hash=model$model_hash))
  out$model <- model; out$mesh <- model$mesh; out$spde <- model$spde; out$spatial_summary <- model$spatial_summary
  afs_warn("AFS_W_EXPERT_TIER","Bayesian SPDE is a Tier-2 route. Report coordinate units, mesh, explicit PC priors and posterior predictive diagnostics.")
  out
}
