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
\description{Provides optional point-referenced Bayesian sensitivity routes without making Python or MCMC packages mandatory. Chains are aligned by parameter name; unequal lengths, non-finite draws, constant chains or a single chain invalidate R-hat/ESS and cannot pass the convergence gate.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
## Backend-native priors/starting/tuning are mandatory and never defaulted:
## this contract error is the executed part of the example.
tryCatch(
  afs_bayes_mcmc(yield ~ genotype, d, engine = "spBayes", priors = list()),
  error = function(e) conditionMessage(e))
## Reference call shape (declared, not run): the user must supply
## backend-native priors, starting and tuning lists, e.g.
##   afs_bayes_mcmc(yield ~ genotype, wheat_xy, des, engine = "spBayes",
##                  priors = my_spbayes_priors, starting = my_spbayes_starting,
##                  tuning = my_spbayes_tuning, iter = 5000, warmup = 1000,
##                  seed = 71)
## The "spNNGP" route is analogous (plus n.neighbors); the Tier-3 "pymc"
## route additionally requires a validated user fit_function bridge.
cat("SKIP (declared): MCMC/NNGP/PyMC fits need user-supplied backend-native",
    "priors/starting/tuning (and a validated bridge for PyMC); no default",
    "prior is fabricated for an example.\n")
}
