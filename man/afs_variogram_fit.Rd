\name{afs_variogram_fit}
\alias{afs_variogram_fit}
\title{Fit theoretical variogram and covariance families}
\usage{
afs_variogram_fit(vgm, candidates = NULL, family = NULL,
  method = c("wls", "ols", "ml", "reml"), start = NULL,
  bounds = NULL, anisotropy = NULL, backend = "auto",
  control = list(), ...)
}
\arguments{
\item{vgm}{An omnidirectional \code{afs_variogram}.}
\item{candidates}{One or more S7 \code{AfsVariogramSpec} objects.}
\item{family}{Single-family shortcut.}
\item{method}{WLS, OLS, ML, or REML.}
\item{start,bounds}{Starting values and optional constraints.}
\item{anisotropy}{Optional list with angle and ratio.}
\item{backend}{Automatic, native, \code{gstat}, \code{geoR}, or \code{georob}.}
\item{control}{Optimizer/backend control list.}
\item{...}{Reserved.}
}
\value{One S3 \code{afs_vgm_fit} or a list with class \code{afs_vgm_fit_list}. Failed candidates are retained with explicit status and backend diagnostics.}
\description{Fits theoretical structures without treating WLS/OLS criteria as interchangeable with likelihood criteria. Native 0.3.0 fitting covers conservative covariance families; optional \code{gstat} and \code{geoR} routes provide cross-backend expansion.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
m <- afs_fit_classical(yield ~ block + genotype, d)
v <- afs_variogram(m, n_lags = 8)
afs_variogram_fit(v, family = "exponential", method = "wls")
fits <- afs_variogram_fit(v,
  candidates = afs_variogram_candidates(v, families = c("spherical",
                                                        "gaussian")))
fits
## REML via geoR is an optional Suggests backend.
if (requireNamespace("geoR", quietly = TRUE)) {
  afs_variogram_fit(v, family = "matern", method = "reml", backend = "geoR")
} else {
  cat("SKIP (declared): optional backend 'geoR' is not installed.\n")
}
}
