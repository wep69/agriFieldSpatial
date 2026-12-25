\name{afs_posterior_summary}
\alias{afs_posterior_summary}
\title{Posterior HDI, probability-of-direction and ROPE summary}
\usage{
afs_posterior_summary(object, parameters = NULL, level = 0.95,
  threshold = NULL, rope = NULL,
  on_gate_failed = c("warn", "error", "ignore"))
}
\arguments{
\item{object}{An \code{afs_bayes} object retaining MCMC draws, a weighted INLA rho grid, grid-weighted Normal-mixture marginals, or INLA marginal densities.}
\item{parameters}{Parameter names to summarise; default is every retained one-parameter posterior (hyperparameters on request).}
\item{level}{Credible/HDI level.}
\item{threshold}{Declared null/threshold value for the probability of direction (\code{pd}) and \code{prob_gt_threshold}, or \code{NULL} (then those columns are \code{NA}; no threshold is defaulted silently).}
\item{rope}{\code{NULL}, a positive half-width delta around \code{threshold} (ROPE = [threshold - delta, threshold + delta]), or \code{c(lower, upper)}.}
\item{on_gate_failed}{\code{"warn"} (default), \code{"error"}, or \code{"ignore"} for a failed convergence gate and downstream diagnostics (grid boundary mass, concentrated grid failures, CPO failures).}
}
\value{S3 \code{afs_posterior_summary} with a declared \code{table} (one row per parameter: source, mean/sd/median, MCSE and ESS when draws, equal-tail credible interval, shortest-connected-interval HDI with its mass, threshold, \code{prob_gt_threshold}, \code{pd}, ROPE interval, \code{pct_in_rope}, HDI/ROPE relation, gate state), level/threshold/ROPE, gate state and the source object's priors.}
\description{
Summarises one-parameter posterior distributions only. A bootstrap frequency is a sampling frequency under a plug-in DGP, not a posterior probability, so bootstrap objects and unlabelled numeric vectors are refused with \code{AFS_E_POSTERIOR_SOURCE}: HDI/ROPE must never be applied to a bootstrap frequency. For MCMC draws, bulk ESS, R-hat and MCSE travel with every row; for deterministic grid/mixture/marginal computations MCSE is \code{NA} by declaration (quadrature has no Monte Carlo error) and grid ESS is labelled effective support, not MCMC ESS. A failed convergence gate warns downstream (\code{AFS_W_BAYES_GATE_FAILED}) or errors on request. No new Bayesian engine is introduced and no prior is defaulted here.
}
\examples{
set.seed(1)
b <- structure(list(engine = "mcmc", role = "mcmc_spatial",
  posterior = list(samples = replicate(4, matrix(rnorm(1000, 1, 1), ncol = 1,
    dimnames = list(NULL, "contrast")), simplify = FALSE)),
  diagnostics = list(gate_passed = TRUE), priors = list(contrast = "N(0, 10^2)")),
  class = "afs_bayes")
afs_posterior_summary(b, threshold = 0, rope = 0.1)
}
