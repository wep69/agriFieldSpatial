\name{afs_variogram}
\alias{afs_variogram}
\title{Empirical variography}
\usage{
afs_variogram(x, variable = NULL, model = NULL,
  coordinates = c("auto", "xy", "rowcol"),
  estimator = c("matheron", "cressie", "modulus", "backend"),
  cutoff = NULL, width = NULL, n_lags = NULL, cloud = FALSE,
  directional = FALSE, alpha = c(0, 45, 90, 135), tol.hor = 22.5,
  backend = c("auto", "gstat", "geoR", "scikit-gstat", "native"), ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{afs_model} object.}
\item{variable}{Optional explicitly exploratory raw numeric variable.}
\item{model}{Optional design-aware baseline model.}
\item{coordinates}{Coordinate semantics.}
\item{estimator}{Empirical semivariance estimator.}
\item{cutoff,width,n_lags}{Lag geometry.}
\item{cloud}{Return pairwise cloud rather than lag bins.}
\item{directional}{Compute directional semivariograms.}
\item{alpha,tol.hor}{Directional geometry.}
\item{backend}{Requested native or optional cross-check backend.}
\item{...}{Reserved for backend extensions.}
}
\value{An S3 \code{afs_variogram} object retaining pair support, lag metadata, coordinates, target semantics, backend routing, and hashes.}
\description{Computes formal empirical variography in version 0.3.0. Baseline residuals are preferred for model-selection decisions; raw-response variography is explicitly marked exploratory.}
\details{An explicit n_lags is honoured exactly (width = cutoff/n_lags); empty bins are omitted with a warning, not merged. Sampled variogram clouds are marked \code{formal_fit_allowed = FALSE}. Directional variograms retain low-support directions rather than silently pooling them.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
m <- afs_fit_classical(yield ~ block + genotype, d)
v <- afs_variogram(m, n_lags = 8)
v
afs_variogram(d, variable = "yield", estimator = "cressie", n_lags = 8)
afs_variogram_directional(m, alpha = c(0, 90), tol.hor = 30)
afs_variogram_cloud(m, cutoff = 6)
}
