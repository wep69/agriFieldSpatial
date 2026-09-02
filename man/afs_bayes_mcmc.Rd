\name{afs_bayes_mcmc}
\alias{afs_bayes_mcmc}
\title{Expert Bayesian spatial MCMC and NNGP sensitivity route}
\usage{
afs_bayes_mcmc(formula, data, design = NULL, covariance = "matern", coordinates = c("x", "y"), engine = c("spBayes", "spNNGP", "pymc"), priors, chains = 4, iter = 4000, warmup = 1000, seed = NULL, ...)
}
\arguments{
\item{formula}{Mean-model formula.}\item{data}{Canonical \code{afs_data}.}\item{design}{Optional design.}\item{covariance}{Spatial covariance family.}\item{coordinates}{Two unique metric coordinates.}\item{engine}{Expert backend.}\item{priors}{Explicit backend-native prior list.}\item{chains}{Requested independent fits/chains.}\item{iter}{Iterations per requested chain.}\item{warmup}{Burn-in/warmup excluded from interpretation.}\item{seed}{Reproducibility seed.}\item{...}{Backend controls such as starting, tuning, n.neighbors, or a validated PyMC fit function.}
}
\value{S3 \code{afs_bayes} retaining backend objects, posterior samples when exposed, failures and sampler metadata.}
\description{Provides optional point-referenced Bayesian sensitivity routes without making Python or MCMC packages mandatory.}
\examples{
\dontrun{afs_bayes_mcmc(yield ~ genotype, wheat_xy, d, engine="spBayes", priors=my_spbayes_priors, starting=my_spbayes_starting, tuning=my_spbayes_tuning, iter=5000, warmup=1000, seed=71)}
\dontrun{afs_bayes_mcmc(yield ~ treatment, large_field, d, engine="spNNGP", priors=my_nngp_priors, starting=my_nngp_starting, tuning=my_nngp_tuning, iter=4000, warmup=1000, seed=72, n.neighbors=15)}
\dontrun{afs_bayes_mcmc(yield ~ treatment, small_field, d, engine="pymc", priors=my_priors, seed=73, fit_function=my_validated_pymc_bridge)}
}
