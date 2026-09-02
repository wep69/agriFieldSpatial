\name{afs_fit_ar1xar1}
\alias{afs_fit_ar1xar1}
\alias{afs_ar1xar1_profile}
\alias{afs_ar1xar1_diagnose}
\title{Fit, profile, and diagnose separable AR1 by AR1 models}
\usage{
afs_fit_ar1xar1(formula, data, design = NULL, spec = afs_ar1xar1(),
  engine = NULL, method = c("reml", "bayes"), control = list(), ...)
afs_ar1xar1_profile(model_or_spec, data = NULL,
  rho_row = seq(-0.9,0.9,0.1), rho_col = seq(-0.9,0.9,0.1),
  refine = TRUE, parallel = FALSE, ...)
afs_ar1xar1_diagnose(model, profile = NULL,
  checks = c("boundary","profile","residual","conditioning","prediction"))
}
\arguments{
\item{formula}{Fixed-effect formula. Random roles declared in \code{AfsDesign} are retained as variance components by the native solver.}
\item{data}{Canonical \code{afs_data}; for an unfitted specification, a list containing data/formula/design.}
\item{design}{Design object.}
\item{spec}{Specification from \code{afs_ar1xar1()}.}
\item{engine}{Optional backend override.}
\item{method}{REML or validation-gated Bayesian route.}
\item{control,...}{Solver controls and extensions.}
\item{model_or_spec}{Fitted AR1xAR1 model or specification.}
\item{rho_row,rho_col}{Profile grids.}
\item{refine}{Refine around the best grid cell.}
\item{parallel}{Reserved flag; no implicit parallelism occurs.}
\item{model}{Fitted AR1xAR1 model.}
\item{profile}{Optional precomputed profile.}
\item{checks}{Diagnostics to calculate.}
}
\value{A fitted \code{afs_model}, an \code{afs_ar1xar1_profile}, or an \code{afs_ar1xar1_diagnostic}.}
\description{Fits separable lattice correlation while retaining declared design variance components, and provides explicit boundary/profile/conditioning diagnostics.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
des <- afs_design(d,"rcbd",block="block",genotype="genotype",fixed="genotype",random="block")
\dontrun{m <- afs_fit_ar1xar1(yield ~ genotype,d,des); afs_ar1xar1_diagnose(m)}
\dontrun{afs_ar1xar1_profile(m,rho_row=seq(0,.8,.1),rho_col=seq(0,.8,.1))}
\dontrun{afs_fit_ar1xar1(yield ~ genotype,d,des,spec=afs_ar1xar1(rho_col=.3,estimate="row"))}
}
