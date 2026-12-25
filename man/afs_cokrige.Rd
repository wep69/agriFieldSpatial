\name{afs_cokrige}
\alias{afs_cokrige}
\title{Cokriging with a linear model of coregionalization}
\usage{
afs_cokrige(primary, secondary, coordinates, newdata, models = NULL,
  cross_variogram = "auto", fit_lmc = TRUE, backend = "gstat", ...)
}
\arguments{
\item{primary,secondary}{Numeric vectors or column names.}
\item{coordinates}{Data frame containing paired coordinates and variables when names are used.}
\item{newdata}{Prediction coordinates.}
\item{models}{Optional initial gstat variogram model.}
\item{cross_variogram}{Cross-variogram policy.}
\item{fit_lmc}{Fit a positive-semidefinite linear model of coregionalization.}
\item{backend}{Tier-2 \code{gstat} backend.}
\item{...}{Arguments forwarded to LMC fitting.}
}
\value{An \code{afs_kriging} object retaining primary predictions, cross-variogram and fitted LMC diagnostics.}
\description{Supports multivariable cokriging when a scientifically meaningful secondary variable and cross-covariance structure are available. A boundary-singular (non-positive-definite) fitted LMC is projected to the nearest positive-definite model with a warning and retained before/after psills.}
\examples{
set.seed(20261225)
g <- expand.grid(x = 1:5, y = 1:4)
df <- data.frame(x = g$x, y = g$y,
                 p = 10 + 2 * g$x + g$y + stats::rnorm(nrow(g), 0, 0.4),
                 s = 5 + g$x + 0.5 * g$y + stats::rnorm(nrow(g), 0, 0.4))
## gstat is an optional Suggests backend: run when installed, else SKIP.
if (requireNamespace("gstat", quietly = TRUE)) {
  afs_cokrige("p", "s", df, data.frame(x = 3.5, y = 2.5))
} else {
  cat("SKIP (declared): optional backend 'gstat' is not installed.\n")
}
}
