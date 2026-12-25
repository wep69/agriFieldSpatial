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
\description{Fits separable lattice correlation while retaining declared design variance components, and provides explicit boundary/profile/conditioning diagnostics. Wald/Hessian SEs for rho under-cover on modest grids; prefer profile/bootstrap/Bayesian intervals for rho.}
\examples{
data(afs_ar1xar1_truth)
d <- afs_data(afs_ar1xar1_truth, "yield", "plot_id", row = "row", col = "col",
              block = "block", treatment = "treatment")
des <- afs_design(d, "rcbd", block = "block", treatment = "treatment",
                  fixed = "treatment", random = "block")
## Fixed-rho fit + diagnostics execute quickly and are run here.
m_fixed <- afs_fit_ar1xar1(yield ~ treatment, d, des,
                           spec = afs_ar1xar1(rho_row = .5, rho_col = .3,
                                              estimate = "none"))
afs_ar1xar1_diagnose(m_fixed, checks = c("boundary", "residual"))
## Estimating both rhos by native profile REML takes ~1 min on the wheat
## grid: declared heavy opt-in, otherwise this SKIP is printed.
if (identical(Sys.getenv("AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES"), "true")) {
  m <- afs_fit_ar1xar1(yield ~ treatment, d, des)
  afs_ar1xar1_diagnose(m)
  afs_ar1xar1_profile(m, rho_row = c(0, .4, .8), rho_col = c(0, .4, .8),
                      refine = FALSE)
} else {
  cat("SKIP (declared): estimated-rho AR1xAR1 fit/profile not run; set",
      "AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true to run it.\n")
}
}
