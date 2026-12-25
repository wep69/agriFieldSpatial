#' Expert Bayesian spatial MCMC or NNGP sensitivity route
#'
#' @param formula Mean-model formula.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`; complex design random effects are capability-gated.
#' @param covariance Spatial covariance family.
#' @param coordinates Two metric coordinate columns.
#' @param engine `"spBayes"`, `"spNNGP"`, or Tier-3 `"pymc"`.
#' @param priors Explicit backend-native prior list. No implicit prior translation is performed.
#' @param chains Requested chain count. Backends that expose one chain per fit are run repeatedly with deterministic seeds.
#' @param iter Total retained+warmup iterations per chain request.
#' @param warmup Burn-in/warmup count used when summarizing returned samples.
#' @param seed Reproducibility seed.
#' @param ... Backend controls. `starting`, `tuning`, `n.neighbors`, `method`, and a Tier-3 `fit_function` may be supplied.
#'   Unless `starting` is already a per-chain list, starting values are
#'   overdispersed across chains (log/logit-scale jitter, default
#'   `starting_jitter = 0.7`; set 0 only to declare identical starts, which
#'   makes R-hat uninformative). `warmup_removed = TRUE` declares that the
#'   backend already discarded warmup, so no further rows are cut.
#' @return S3 `afs_bayes` retaining raw backend objects, sampler metadata,
#'   posterior summary (mean/sd/quantiles/MCSE) and rank-normalised
#'   split-R-hat / bulk-ESS diagnostics with a convergence gate
#'   (R-hat <= 1.01 and ESS >= 400 by default). Chains are aligned by
#'   parameter name; unequal chain lengths, non-finite draws, constant
#'   (stuck-sampler) chains, or a single chain invalidate R-hat/ESS for the
#'   affected parameters and the gate cannot pass -- such draws are never
#'   recycled into a passing diagnostic. ESS is capped at the retained draw
#'   count.
#' @examples
#' \dontrun{b <- afs_bayes_mcmc(yield ~ genotype, wheat_xy, d, engine="spBayes", priors=my_spbayes_priors, starting=my_spbayes_starting, tuning=my_spbayes_tuning, iter=5000, warmup=1000, seed=71)}
#' \dontrun{b <- afs_bayes_mcmc(yield ~ treatment, large_field, d, engine="spNNGP", priors=my_nngp_priors, starting=my_nngp_starting, tuning=my_nngp_tuning, iter=4000, warmup=1000, seed=72, n.neighbors=15)}
#' \dontrun{b <- afs_bayes_mcmc(yield ~ treatment, small_field, d, engine="pymc", priors=my_priors, seed=73, fit_function=my_validated_pymc_bridge)}
#' @export
afs_bayes_mcmc <- function(formula, data, design = NULL,
                           covariance = "matern", coordinates = c("x","y"),
                           engine = c("spBayes","spNNGP","pymc"),
                           priors, chains = 4, iter = 4000, warmup = 1000,
                           seed = NULL, ...) {
  dat<-afs_get_data(data); formula<-afs_as_formula(formula); engine<-afs_match(engine,c("spBayes","spNNGP","pymc"),"engine")
  if(missing(priors)||is.null(priors)||!is.list(priors)||!length(priors)) afs_abort("AFS_E_BAYES_PRIOR","`priors` must be an explicit non-empty backend-native list; implicit MCMC priors are not supplied by agriFieldSpatial.")
  for(z in list(chains=chains,iter=iter,warmup=warmup)) if(!is.numeric(z)||length(z)!=1L||!is.finite(z)||z!=as.integer(z)||z<1) afs_abort("AFS_E_ARGUMENT","`chains`, `iter`, and `warmup` must be positive integers.")
  if(warmup>=iter) afs_abort("AFS_E_ARGUMENT","`warmup` must be smaller than `iter`.")
  if(!is.null(seed) && (!is.numeric(seed)||length(seed)!=1L||!is.finite(seed)||seed<0||seed!=as.integer(seed))) afs_abort("AFS_E_ARGUMENT","`seed` must be NULL or a non-negative integer.")
  if(!is.character(coordinates)||length(coordinates)!=2L) afs_abort("AFS_E_COORDINATE_INVALID","`coordinates` must contain exactly two columns.")
  coordinates<-vapply(coordinates,function(z)afs_col(dat,z,"coordinates",TRUE),character(1)); coords<-as.matrix(dat[,coordinates,drop=FALSE]);storage.mode(coords)<-"double"
  if(any(!is.finite(coords))||anyDuplicated(data.frame(x=signif(coords[,1],14),y=signif(coords[,2],14)))) afs_abort("AFS_E_COORDINATE_INVALID","MCMC/NNGP coordinates must be finite and unique.")
  if(!is.null(design)) {
    rnd<-afs_random_terms_from_design(design)
    if(length(rnd)) afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.8.0 MCMC/NNGP adapters do not silently translate arbitrary design random effects. Fit a compatible fixed mean or use INLA/SPDE when design random effects are required.")
  }
  covariance<-afs_match(covariance,c("exponential","matern","spherical","gaussian"),"covariance")
  dots<-list(...); f<-afs_bayes_design_fixed_formula(formula,design); dd<-as.data.frame(dat)
  if(engine=="spBayes" && !requireNamespace("spBayes",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Optional backend `spBayes` is not installed.")
  if(engine=="spNNGP" && !requireNamespace("spNNGP",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Optional backend `spNNGP` is not installed.")
  if(engine=="pymc" && !is.function(dots$fit_function) && !requireNamespace("reticulate",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Tier-3 PyMC route requires optional `reticulate` and a validated Python environment, or a validated `fit_function` bridge.")
  seeds <- if(is.null(seed)) rep(NA_integer_,chains) else as.integer(seed)+seq_len(chains)-1L
  # Seeded backend runs must not leak RNG state into the user's session.
  restore_rng <- afs_bayes_rng_guard(); on.exit(restore_rng(), add=TRUE)
  starting_prep <- afs_bayes_overdispersed_starting(dots$starting %||% NULL, chains,
                                                    jitter=dots$starting_jitter %||% 0.7, seed=seed)
  fits<-vector("list",chains); failures<-tibble::tibble(chain=integer(),message=character())
  run_chain <- function(ch) {
    if(!is.na(seeds[ch])) set.seed(seeds[ch])
    if(engine=="spBayes") {
      starting<-starting_prep$starting[[ch]];tuning<-dots$tuning %||% NULL
      if(is.null(starting)||is.null(tuning)) afs_abort("AFS_E_ARGUMENT","`spBayes` route requires explicit backend-native `starting` and `tuning` lists in `...`.")
      amcmc<-dots$amcmc %||% NULL;nreport<-dots$n.report %||% max(100L,as.integer(iter/10L))
      args<-list(formula=f,data=dd,coords=coords,starting=starting,tuning=tuning,priors=priors,cov.model=covariance,verbose=FALSE,n.report=nreport)
      if(is.null(amcmc))args$n.samples<-as.integer(iter) else args$amcmc<-amcmc
      return(do.call(spBayes::spLM,args))
    }
    if(engine=="spNNGP") {
      starting<-starting_prep$starting[[ch]];tuning<-dots$tuning %||% NULL
      if(is.null(starting)||is.null(tuning)) afs_abort("AFS_E_ARGUMENT","`spNNGP` route requires explicit backend-native `starting` and `tuning` lists in `...`.")
      args<-list(formula=f,data=dd,coords=coords,method=dots$method %||% "response",family="gaussian",n.neighbors=as.integer(dots$n.neighbors %||% 15L),starting=starting,tuning=tuning,priors=priors,cov.model=covariance,n.samples=as.integer(iter),n.omp.threads=as.integer(dots$n.omp.threads %||% 1L),verbose=FALSE,n.report=dots$n.report %||% max(100L,as.integer(iter/10L)))
      return(do.call(spNNGP::spNNGP,args))
    }
    ff<-dots$fit_function %||% NULL
    if(!is.function(ff)) afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.8.0 does not guess a PyMC model. Supply a validated `fit_function` bridge that accepts formula, data, coordinates, priors, iter, warmup, seed and covariance.")
    ff(formula=f,data=dd,coordinates=coords,priors=priors,iter=as.integer(iter),warmup=as.integer(warmup),seed=if(is.na(seeds[ch]))NULL else seeds[ch],covariance=covariance,starting=starting_prep$starting[[ch]])
  }
  for(ch in seq_len(chains)) {
    z<-tryCatch(run_chain(ch),error=function(e)e)
    if(inherits(z,"error")) failures<-rbind(failures,tibble::tibble(chain=ch,message=conditionMessage(z))) else fits[[ch]]<-z
  }
  ok<-which(!vapply(fits,is.null,logical(1))); if(!length(ok)) afs_abort("AFS_E_BACKEND_CAPABILITY","All requested Bayesian MCMC/NNGP chains failed. Inspect backend installation, starting values and priors.")
  extract <- function(z) {
    if(engine=="spBayes") return(z$p.beta.theta.samples %||% z$p.samples %||% NULL)
    if(engine=="spNNGP") return(z$p.beta.theta.samples %||% z$p.theta.samples %||% NULL)
    z$samples %||% z$draws %||% NULL
  }
  samples<-lapply(fits[ok],extract)
  warmup_removed <- isTRUE(dots$warmup_removed %||% FALSE)
  samples<-lapply(samples,function(z){
    if(is.null(z)) return(NULL); x<-tryCatch(as.matrix(z),error=function(e)NULL); if(is.null(x)) return(z)
    if(warmup_removed) return(x)
    if(nrow(x)<=warmup) return(x[0,,drop=FALSE]); x[(warmup+1L):nrow(x),,drop=FALSE]
  })
  usable <- Filter(function(z) is.matrix(z) && nrow(z)>0L, samples)
  if (!length(usable)) afs_warn("AFS_W_BAYES_DIAGNOSTICS","No usable posterior samples were extracted (or warmup consumed every returned draw); R-hat/ESS and the posterior summary are unavailable. If the backend already discarded warmup, declare `warmup_removed=TRUE`.")
  diag<-afs_bayes_mcmc_diagnostics(usable,
                                   rhat_threshold=dots$rhat_threshold %||% 1.01,
                                   ess_threshold=dots$ess_threshold %||% 400)
  post<-list(samples=samples,summary=if (is.null(diag$summary)) NULL else tibble::as_tibble(diag$summary),
             diagnostics=diag,n_success=length(ok),n_failed=nrow(failures),failures=failures,
             starting_mode=starting_prep$mode,starting_used=starting_prep$starting,
             warmup_removed_declared=warmup_removed)
  spec<-AfsBayesSpec(backend=engine,priors=priors,spatial_prior=list(covariance=covariance),control=dots,seed=seed,diagnostics=c("rank_normalised_split_rhat","bulk_ess","mcse"),metadata=list(release="0.8.0",chains=chains,iter=iter,warmup=warmup))
  out<-afs_bayes_bundle(engine,"mcmc_spatial",fits,dat,design,f,priors,post,list(n_success=length(ok),n_failed=nrow(failures),max_rhat=diag$max_rhat,min_ess=diag$min_ess,gate_passed=diag$gate_passed,diagnostics_status=diag$status,starting_mode=starting_prep$mode,validation_tier=if(engine=="pymc")"tier3" else "tier2_3"),tibble::tibble(step="bayes_mcmc",selected_engine=engine,covariance=covariance),seed,list(type=if(engine=="spNNGP")"NNGP" else "MCMC",chains=chains,iter=iter,warmup=warmup),metadata=list(spec=spec,seeds=seeds,coordinates=coordinates))
  if(nrow(failures)) afs_warn("AFS_W_BAYES_FAILURES",paste0(nrow(failures)," Bayesian chain(s) failed and remain recorded in `$posterior$failures`."))
  if(chains<2L || length(ok)<2L) afs_warn("AFS_W_BAYES_CONVERGENCE","Fewer than two chains are available; between-chain R-hat cannot support a convergence claim and the gate cannot pass.")
  if(length(usable) && !isTRUE(diag$gate_passed)) afs_warn("AFS_W_BAYES_CONVERGENCE",paste0("MCMC convergence gate failed (status = ",diag$status,", max R-hat = ",if (is.finite(diag$max_rhat)) round(diag$max_rhat,3) else "NA",", min bulk ESS = ",if (is.finite(diag$min_ess)) round(diag$min_ess) else "NA","; thresholds R-hat <= ",diag$rhat_threshold,", ESS >= ",diag$ess_threshold,")",if (length(diag$issues)) paste0(". Issues: ",paste(diag$issues,collapse="; ")) else "",". Do not report posterior summaries as converged; run longer chains or reparameterise."))
  if(identical(starting_prep$mode,"identical_declared")) afs_warn("AFS_W_BAYES_CONVERGENCE","Chains were started identically (`starting_jitter = 0`); R-hat cannot detect failure to explore from dispersed starts.")
  afs_warn("AFS_W_EXPERT_TIER",paste0("Bayesian backend `",engine,"` is an expert route. Report priors, sampler settings, chain failures and backend-native convergence diagnostics."))
  out
}
