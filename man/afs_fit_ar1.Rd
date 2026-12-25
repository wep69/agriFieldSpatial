\name{afs_fit_ar1}
\alias{afs_fit_ar1}
\title{Fit a one-dimensional AR1 residual field model}
\usage{
afs_fit_ar1(formula, data, axis = c("row", "col"), coordinate = NULL,
  group = NULL, rho = NULL, estimate_rho = TRUE,
  engine = c("auto", "nlme", "glmmTMB", "INLA"), ...)
}
\arguments{
\item{formula}{Mean-model formula.}
\item{data}{Canonical \code{afs_data}.}
\item{axis}{Lattice direction receiving AR1 residual correlation.}
\item{coordinate}{Optional coordinate-column override.}
\item{group}{Independent series grouping variable, usually the opposite field axis.}
\item{rho}{Optional starting/fixed one-step correlation. Fixed \code{rho} is supported by the Tier-1 \code{nlme} route.}
\item{estimate_rho}{Estimate the AR1 correlation when \code{TRUE}.}
\item{engine}{AR1 backend. \code{nlme} is Tier 1; advanced routes are capability-gated.}
\item{...}{Compatible backend arguments.}
}
\value{An S3 \code{afs_model} retaining the estimated AR1 correlation and ordered-series contract.}
\description{Fits correlation that decays geometrically with ordered lattice lag. Irregular spacing is rejected; continuous-space covariance should be used instead. Release 0.5.0 refuses fixed-rho translation to glmmTMB because it is not mapped silently.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
afs_fit_ar1(yield ~ block + genotype, d, axis = "row", group = "col",
            engine = "nlme")
afs_fit_ar1(yield ~ block + genotype, d, axis = "col", group = "row",
            rho = .4, estimate_rho = FALSE, engine = "nlme")
afs_moran(afs_fit_ar1(yield ~ block + genotype, d, axis = "row",
                      group = "col"))
}
