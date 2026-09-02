\name{afs_bayes_spde}
\alias{afs_bayes_spde}
\title{Bayesian Matern SPDE field-trial analysis with explicit priors}
\usage{
afs_bayes_spde(formula, data, design = NULL, coordinates = c("x", "y"), family = "gaussian", prior_range, prior_sigma, genotype = c("auto", "fixed", "random"), mesh = NULL, control = list(), seed = NULL, ...)
}
\arguments{
\item{formula}{Fixed-effect formula.}\item{data}{Canonical \code{afs_data}.}\item{design}{Optional \code{AfsDesign}.}\item{coordinates}{Two metric coordinate columns.}\item{family}{Validated INLA family.}\item{prior_range}{Explicit PC range-prior statement.}\item{prior_sigma}{Explicit PC marginal-SD prior statement.}\item{genotype}{Genotype role check.}\item{mesh}{Optional INLA mesh.}\item{control}{Mesh/INLA controls.}\item{seed}{Seed retained in audit metadata.}\item{...}{Additional validated INLA arguments.}
}
\value{S3 \code{afs_bayes} retaining the INLA result, posterior summaries, priors, mesh and diagnostics.}
\description{Adds an explicit-prior Bayesian contract around the validated INLA/SPDE field-trial route.}
\examples{
\dontrun{afs_bayes_spde(yield ~ genotype + factor(block), wheat_xy, d, prior_range=c(20,.05), prior_sigma=c(5,.05))}
\dontrun{afs_bayes_spde(severity ~ treatment, soy_xy, d2, family="binomial", prior_range=c(12,.10), prior_sigma=c(1,.05))}
\dontrun{afs_bayes_spde(yield ~ treatment, maize_xy, dm, prior_range=c(30,.05), prior_sigma=c(4,.05))}
}
