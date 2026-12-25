\name{afs_bayes_prior_sensitivity}
\alias{afs_bayes_prior_sensitivity}
\title{Prior sensitivity across explicitly re-fitted Bayesian objects}
\usage{
afs_bayes_prior_sensitivity(objects, parameters = NULL, level = 0.95,
  threshold = NULL, rope = NULL,
  on_gate_failed = c("warn", "error", "ignore"))
}
\arguments{
\item{objects}{Named list of at least two \code{afs_bayes} fits of the same data under different explicit priors; names label the scenarios.}
\item{parameters}{Parameters to compare; default is the intersection of retained parameters.}
\item{level, threshold, rope}{Passed to \code{\link{afs_posterior_summary}}.}
\item{on_gate_failed}{\code{"warn"} (default), \code{"error"}, or \code{"ignore"}.}
}
\value{S3 \code{afs_prior_sensitivity} with a long table (scenario, parameter, posterior summary, deltas vs the first/reference scenario, declared priors, gate state).}
\description{
The package supplies no default prior, so prior sensitivity means re-fitting with declared alternative priors (for example two explicit PC priors in \code{\link{afs_bayes_spde}} or two Fisher-z priors in \code{\link{afs_bayes_ar1xar1}}) and passing the fits here. Data identity is checked by hash when available; identical declared priors warn, because then nothing is being varied. Gate failures propagate downstream per fit.
}
\examples{
set.seed(1)
mk <- function(mu) structure(list(engine = "mcmc", role = "mcmc_spatial",
  posterior = list(samples = replicate(4, matrix(rnorm(500, mu, 1), ncol = 1,
    dimnames = list(NULL, "contrast")), simplify = FALSE)),
  diagnostics = list(gate_passed = TRUE),
  priors = list(contrast = paste0("N(", mu, ", 1)")), data_hash = "same"),
  class = "afs_bayes")
afs_bayes_prior_sensitivity(list(weak = mk(1), sceptical = mk(0.6)),
                            threshold = 0)
}
