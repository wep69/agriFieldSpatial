\name{afs_bayes_ar1xar1}
\alias{afs_bayes_ar1xar1}
\title{Bayesian separable AR1 by AR1 lattice analysis}
\usage{
afs_bayes_ar1xar1(formula, data, design = NULL, row = "row", col = "col", prior_rho_row = NULL, prior_rho_col = NULL, prior_precision = NULL, family = "gaussian", engine = "INLA", ...)
}
\arguments{
\item{formula}{Fixed-effect formula.}\item{data}{Canonical \code{afs_data}.}\item{design}{Optional design.}\item{row,col}{Ordered lattice columns.}\item{prior_rho_row,prior_rho_col}{Fisher-z Normal priors as mean and SD.}\item{prior_precision}{PC prior statement for spatial SD/precision.}\item{family}{Gaussian in the validated 0.8.0 route.}\item{engine}{Must be \code{INLA}.}\item{...}{INLA arguments; optional \code{control} carries the rho grid.}
}
\value{S3 \code{afs_bayes} containing the finite-grid posterior over row and column correlations, failures and diagnostics.}
\description{Uses a separable AR1 by AR1 precision at each correlation-grid cell and combines INLA marginal likelihoods with explicit priors.}
\examples{
\dontrun{afs_bayes_ar1xar1(yield ~ genotype + factor(block), wheat, d, prior_rho_row=c(0,.75), prior_rho_col=c(0,.75), prior_precision=c(5,.05))}
\dontrun{afs_bayes_ar1xar1(yield ~ genotype, wheat, d, prior_rho_row=c(.4,.5), prior_rho_col=c(0,.8), prior_precision=c(5,.05), control=list(rho_grid=seq(-.7,.9,.2)))}
\dontrun{afs_bayes_ar1xar1(yield ~ genotype, wheat, d, prior_rho_row=c(0,.4), prior_rho_col=c(0,.4), prior_precision=c(3,.05))}
}
