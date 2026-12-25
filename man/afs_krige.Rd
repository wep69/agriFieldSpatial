\name{afs_krige}
\alias{afs_krige}
\alias{afs_krige_surface}
\alias{afs_krige_block}
\title{Guarded point, surface, and block kriging}
\usage{
afs_krige(x, model, newdata = NULL,
  type = c("ordinary", "simple", "universal"),
  target = c("spatial_process", "residual", "response"),
  trend = NULL, beta = NULL, nmax = Inf, maxdist = Inf,
  allow_response_kriging = FALSE, backend = "gstat", ...)

afs_krige_surface(x, model, grid = NULL, resolution = NULL, mask = "field",
  type = "ordinary", target = "spatial_process", extrapolate = FALSE, ...)

afs_krige_block(x, model, blocks, discretization = NULL,
  type = c("ordinary", "universal"), target = "spatial_process",
  backend = "gstat", ...)
}
\arguments{
\item{x}{Canonical \code{afs_data} or an \code{afs_model}.}
\item{model}{Converged, kriging-admissible \code{afs_vgm_fit}.}
\item{newdata}{Prediction locations and optional drift covariates.}
\item{type}{Ordinary, simple, or universal kriging.}
\item{target}{Spatial-process, residual-observation, or raw-response target.}
\item{trend}{Explicit trend formula for universal/simple kriging.}
\item{beta}{Known mean/trend coefficients for simple kriging.}
\item{nmax,maxdist}{Local-neighbourhood restrictions.}
\item{allow_response_kriging}{Explicit expert override for raw experimental responses.}
\item{backend}{\code{native}, \code{gstat}, \code{geoR}, or automatic routing where supported.}
\item{grid,resolution,mask,extrapolate}{Prediction-surface controls.}
\item{blocks,discretization}{Block support and numerical discretization/backend block specification.}
\item{...}{Compatible extension/backend arguments.}
}
\value{An S3 \code{afs_kriging} object retaining predictions, variance, routing, model, support, and hashes.}
\description{Performs geostatistical prediction while preserving the distinction between treatment/genotype inference and spatial-process interpolation.}
\details{Raw-response kriging is blocked by default when experimental roles are declared. The residual target predicts a new residual observation including a fresh nugget (it does not interpolate the observed residual at an observed plot); trend/beta supplied with ordinary kriging is an error. The package-native engine is a reference implementation for validated single covariance families; nested and advanced block structures are routed to established backends.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
m <- afs_fit_classical(yield ~ block + genotype, d)
v <- afs_variogram(m, n_lags=8)
vf <- afs_variogram_fit(v, family="exponential", backend="native")
afs_krige(m, vf, data.frame(row=6.5,col=9.5), backend="native")
afs_krige_surface(m, vf, resolution=.5, backend="native")
afs_krige_block(m, vf, data.frame(row=6,col=9,width=1,height=1), discretization=3, backend="native")
}
