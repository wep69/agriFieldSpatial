# Internal helpers for Bayesian spatial workflows ----------------------------

afs_bayes_prior_pair <- function(x, arg, tail = c("lower", "upper")) {
  tail <- match.arg(tail)
  if (!is.numeric(x) || length(x) != 2L || any(!is.finite(x)) || x[1L] <= 0 || x[2L] <= 0 || x[2L] >= 1) {
    afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` must be c(threshold, probability), with threshold > 0 and probability in (0,1)."))
  }
  structure(as.numeric(x), names = c("threshold", "probability"), tail = tail)
}

afs_bayes_rho_prior <- function(x, arg) {
  if (is.null(x)) afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` is required; use an explicit Fisher-z Normal prior such as c(0, 0.75)."))
  if (is.numeric(x) && length(x) == 2L && all(is.finite(x)) && x[2L] > 0) return(list(type="fisher_normal", mean=as.numeric(x[1L]), sd=as.numeric(x[2L])))
  if (is.list(x) && identical(x$type %||% "fisher_normal", "fisher_normal") && is.numeric(x$mean) && length(x$mean)==1L && is.finite(x$mean) && is.numeric(x$sd) && length(x$sd)==1L && is.finite(x$sd) && x$sd>0) return(list(type="fisher_normal",mean=as.numeric(x$mean),sd=as.numeric(x$sd)))
  afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` must be c(mean_fisher_z, sd_fisher_z) or list(type='fisher_normal', mean=..., sd=...)."))
}

afs_bayes_log_rho_prior <- function(rho, prior) {
  if (any(!is.finite(rho)) || any(abs(rho) >= 1)) return(rep(-Inf, length(rho)))
  z <- atanh(rho)
  stats::dnorm(z, prior$mean, prior$sd, log=TRUE) - log1p(-rho^2)
}

afs_bayes_precision_prior <- function(x) {
  if (is.null(x)) afs_abort("AFS_E_BAYES_PRIOR", "`prior_precision` is required for Bayesian AR1xAR1; use c(sd0, probability) for a PC precision prior.")
  x <- afs_bayes_prior_pair(x, "prior_precision", "upper")
  as.numeric(x)
}

afs_bayes_logsumexp <- function(x) {
  ok <- is.finite(x); if (!any(ok)) return(-Inf)
  m <- max(x[ok]); m + log(sum(exp(x[ok]-m)))
}

afs_bayes_weighted_quantile <- function(x, w, probs=c(.025,.5,.975)) {
  ok <- is.finite(x) & is.finite(w) & w >= 0
  if (!any(ok) || sum(w[ok]) <= 0) return(rep(NA_real_,length(probs)))
  x<-x[ok]; w<-w[ok]/sum(w[ok]); o<-order(x); x<-x[o]; cw<-cumsum(w[o])
  vapply(probs, function(p) x[which(cw >= p)[1L]], numeric(1))
}

afs_bayes_bundle <- function(engine, role, fit, data, design, formula, priors, posterior=list(), diagnostics=list(), routing_log=NULL, seed=NULL, approximation=NULL, metadata=list()) {
  structure(list(engine=engine, role=role, fit=fit, data=data, design=design, formula=formula,
                 priors=priors, posterior=posterior, diagnostics=diagnostics,
                 routing_log=routing_log, seed=seed, approximation=approximation,
                 data_hash=attr(data,"afs_hash",exact=TRUE),
                 bayes_hash=afs_hash(list(engine=engine,role=role,formula=deparse(formula),priors=priors,data_hash=attr(data,"afs_hash",exact=TRUE),approximation=approximation)),
                 metadata=metadata), class=c("afs_bayes",paste0("afs_bayes_",engine)))
}

afs_bayes_inla_summary <- function(fit) {
  list(fixed=fit$summary.fixed %||% NULL,
       hyperpar=fit$summary.hyperpar %||% NULL,
       random=fit$summary.random %||% NULL,
       fitted=fit$summary.fitted.values %||% NULL,
       waic=fit$waic$waic %||% NA_real_, dic=fit$dic$dic %||% NA_real_,
       cpo=fit$cpo$cpo %||% NULL, pit=fit$cpo$pit %||% NULL,
       marginal_likelihood=fit$mlik %||% NULL)
}

afs_bayes_inla_log_mlik <- function(fit) {
  z <- fit$mlik %||% NULL
  if (is.null(z)) return(NA_real_)
  zz <- suppressWarnings(as.numeric(z))
  zz <- zz[is.finite(zz)]
  if (!length(zz)) NA_real_ else zz[1L]
}

afs_bayes_grid <- function(control) {
  grid <- control$rho_grid %||% seq(-.85,.85,length.out=13L)
  if (!is.numeric(grid) || length(grid)<3L || any(!is.finite(grid)) || any(abs(grid)>=1)) afs_abort("AFS_E_ARGUMENT", "`control$rho_grid` must contain at least three finite correlations strictly inside (-1,1).")
  sort(unique(as.numeric(grid)))
}

afs_ar1_precision_unit <- function(n, rho) {
  if (!is.numeric(n)||length(n)!=1L||n<2||n!=as.integer(n)||!is.finite(rho)||abs(rho)>=1) afs_abort("AFS_E_ARGUMENT","Invalid AR1 precision request.")
  R <- outer(seq_len(n),seq_len(n),function(i,j) rho^abs(i-j))
  solve(R)
}

afs_bayes_design_fixed_formula <- function(formula, design) afs_add_design_fixed_terms(afs_as_formula(formula), design)

afs_bayes_mcmc_diagnostics <- function(samples, chains=1L) {
  if (is.null(samples)) return(list(rhat=NA_real_,ess=NA_real_,status="samples_unavailable"))
  x <- tryCatch(as.matrix(samples),error=function(e)NULL)
  if (is.null(x) || !nrow(x) || !ncol(x)) return(list(rhat=NA_real_,ess=NA_real_,status="samples_unavailable"))
  # Backend-native coda diagnostics are retained when available; this package-level
  # summary is deliberately conservative and never fabricates multi-chain R-hat.
  ess <- if (requireNamespace("coda",quietly=TRUE)) tryCatch(as.numeric(coda::effectiveSize(coda::mcmc(x))),error=function(e) rep(NA_real_,ncol(x))) else rep(NA_real_,ncol(x))
  list(rhat=if(chains>=2L) NA_real_ else NA_real_,ess=ess,status=if(all(is.finite(ess)))"ess_available" else "diagnostics_partial")
}
