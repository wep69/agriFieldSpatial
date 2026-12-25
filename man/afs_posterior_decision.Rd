\name{afs_posterior_decision}
\alias{afs_posterior_decision}
\title{Posterior exceedance probability and expected-loss decision}
\usage{
afs_posterior_decision(object, parameter, threshold,
  direction = c("greater", "less"), loss = NULL,
  on_gate_failed = c("error", "warn", "ignore"))
}
\arguments{
\item{object}{An \code{afs_bayes} object (see \code{\link{afs_posterior_summary}} for accepted posterior sources).}
\item{parameter}{Single retained parameter name.}
\item{threshold}{Declared threshold (required; never defaulted).}
\item{direction}{\code{"greater"}: claim is parameter > threshold; \code{"less"}: claim is parameter < threshold.}
\item{loss}{\code{NULL}, or named positive costs \code{c(false_positive = , false_negative = )} of acting when the claim is false / not acting when it is true.}
\item{on_gate_failed}{\code{"error"} (default), \code{"warn"}, or \code{"ignore"} for a failed convergence gate.}
}
\value{S3 \code{afs_posterior_decision} with claim probability and MCSE/ESS when draws, expected exceedance/shortfall magnitudes, expected losses, the probability needed to act, and the recommendation (\code{NA} without a declared loss plan).}
\description{
A decision is only made under a declared plan: with \code{loss} supplied, the recommendation compares expected losses \code{L_fp * (1 - p)} (act) vs \code{L_fn * p} (do not act). Without \code{loss} only the posterior probability is reported and \code{decision_status = "no_decision_without_declared_loss_plan"}. Bootstrap frequencies are refused (\code{AFS_E_POSTERIOR_SOURCE}); a failed convergence gate errors by default.
}
\examples{
set.seed(1)
b <- structure(list(engine = "mcmc", role = "mcmc_spatial",
  posterior = list(samples = replicate(4, matrix(rnorm(1000, 1, 1), ncol = 1,
    dimnames = list(NULL, "contrast")), simplify = FALSE)),
  diagnostics = list(gate_passed = TRUE), priors = list()),
  class = "afs_bayes")
afs_posterior_decision(b, "contrast", threshold = 0)
afs_posterior_decision(b, "contrast", threshold = 0,
                       loss = c(false_positive = 4, false_negative = 1))
}
