#' Bayesian Matern/SPDE field-trial analysis with explicit PC priors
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
#'   The Matern smoothness is fixed at alpha = 2 (nu = 1) by the SPDE adapter.
#'   Fixed-effect, iid random-group and Gaussian observation-precision priors
#'   are INLA defaults unless supplied through `control$inla`
#'   (`control.fixed`/`control.family`); whichever applies is declared in
#'   `$priors$implicit` and warned about, never left silent. A default mesh
#'   is data-dependent (extent-based) and likewise declared.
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
  if (missing(prior_range) || is.null(prior_range)) afs_abort("AFS_E_BAYES_PRIOR","`prior_range` is required; use an explicit PC prior c(range0, P(range < range0)). Data-dependent default priors are not supplied by the Bayesian route.")
  if (missing(prior_sigma) || is.null(prior_sigma)) afs_abort("AFS_E_BAYES_PRIOR","`prior_sigma` is required; use an explicit PC prior c(sigma0, P(sigma > sigma0)). Data-dependent default priors are not supplied by the Bayesian route.")
  prior_range <- afs_bayes_prior_pair(prior_range,"prior_range","lower")
  prior_sigma <- afs_bayes_prior_pair(prior_sigma,"prior_sigma","upper")
  if (!is.null(design) && !afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","`design` must be an `AfsDesign` when supplied.")
  if (!requireNamespace("INLA",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The INLA backend is not installed/configured for Bayesian SPDE.")
  if (genotype != "auto" && !is.null(design)) {
    pol <- afs_prop(design,"fixed_random_policy") %||% list(); g <- afs_prop(design,"genotype")
    if (!is.null(g)) {
      role <- if (g %in% (pol$random_columns %||% character())) "random" else if (g %in% (pol$fixed_columns %||% character())) "fixed" else "unspecified"
      if (role != "unspecified" && role != genotype) afs_abort("AFS_E_DESIGN_INCONSISTENT",paste0("Requested genotype role `",genotype,"` conflicts with the preserved design role `",role,"`."))
    }
  }
  # Declare every prior the SPDE route does not take explicitly: INLA
  # defaults for fixed effects / iid groups / observation precision, the
  # fixed alpha = 2 (nu = 1) smoothness, and a data-dependent default mesh.
  inla_control <- control$inla %||% list()
  implicit_priors <- list(
    alpha=2, nu=1,
    fixed=if (!is.null(inla_control$control.fixed)) "user_supplied_control_fixed" else "INLA_default",
    observation_precision=if (!is.null(inla_control$control.family)) "user_supplied_control_family" else "INLA_default",
    random_iid="INLA_default_pc_or_loggamma_per_backend_version",
    mesh=if (!is.null(mesh)) "user_supplied" else "data_dependent_default_extent_based"
  )
  priors <- list(range=as.numeric(prior_range),sigma=as.numeric(prior_sigma),implicit=implicit_priors)
  spec <- AfsBayesSpec(backend="INLA",priors=priors,spatial_prior=list(type="pc_matern",alpha=2,nu=1),control=control,seed=seed,diagnostics=c("waic","dic","cpo"),metadata=list(release="0.8.0"))
  model <- afs_fit_spde(formula,dat,design,coordinates=coordinates,mesh=mesh,prior_range=as.numeric(prior_range),prior_sigma=as.numeric(prior_sigma),family=family,engine="INLA",control=control,...)
  fit <- model$fit; post <- afs_bayes_inla_summary(fit)
  diag <- list(waic=post$waic,dic=post$dic,cpo_failures=if(is.null(post$cpo)) NA_integer_ else sum(!is.finite(post$cpo)),
               pit_available=!is.null(post$pit),mesh_nodes=model$backend_diagnostics$mesh_nodes %||% NA_integer_,
               alpha=2,nu=1,implicit_priors=implicit_priors,validation_tier="tier2")
  out <- afs_bayes_bundle("INLA","spde_matern",fit,dat,design,formula,priors,post,diag,
                          tibble::tibble(step="bayes_spde",selected_engine="INLA",family=family,prior_contract="explicit_pc_plus_declared_implicit"),seed,
                          approximation=list(type="INLA_SPDE",mesh_nodes=diag$mesh_nodes,alpha=2,nu=1,mesh_source=implicit_priors$mesh),metadata=list(spec=spec,model_hash=model$model_hash))
  out$model <- model; out$mesh <- model$mesh; out$spde <- model$spde; out$spatial_summary <- model$spatial_summary
  if (is.finite(diag$cpo_failures) && diag$cpo_failures>0) afs_warn("AFS_W_BAYES_CPO",paste0(diag$cpo_failures," CPO value(s) failed (non-finite); CPO/PIT diagnostics are incomplete for those observations."))
  afs_warn("AFS_W_BAYES_IMPLICIT_PRIOR",paste0("Bayesian SPDE: range/sigma PC priors are explicit, but alpha = 2 (nu = 1) is fixed and fixed-effect (",implicit_priors$fixed,"), iid random-group and observation-precision (",implicit_priors$observation_precision,") priors ",if (implicit_priors$fixed=="INLA_default" || implicit_priors$observation_precision=="INLA_default") "include INLA defaults" else "were user-supplied","; mesh is ",gsub("_"," ",implicit_priors$mesh),". All are declared in `$priors$implicit`; supply `control$inla$control.fixed`/`control.family` to make them explicit."))
  afs_warn("AFS_W_EXPERT_TIER","Bayesian SPDE is a Tier-2 route. Report coordinate units, mesh, explicit PC priors and posterior predictive diagnostics.")
  out
}
