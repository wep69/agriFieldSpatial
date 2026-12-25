\name{afs_fit_geostat}
\alias{afs_fit_geostat}
\title{Joint likelihood geostatistical field model}
\usage{
afs_fit_geostat(formula, data, design = NULL,
  covariance = c("exponential", "gaussian", "spherical", "matern", "cauchy"),
  nugget = TRUE, anisotropy = NULL, method = c("reml", "ml"),
  engine = c("auto", "nlme", "georob", "geoR", "native"), ...)
}
\arguments{
\item{formula}{Fixed/design mean formula.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{Optional matching \code{AfsDesign}.}
\item{covariance}{Continuous-space covariance family.}
\item{nugget}{Estimate a nugget component.}
\item{anisotropy}{Optional geometric anisotropy list with angle and ratio.}
\item{method}{ML or REML.}
\item{engine}{Native reference likelihood or optional backend.}
\item{...}{Backend/control arguments.}
}
\value{An S3 \code{afs_model} containing the joint mean/covariance fit, spatial parameters, routing log and backend diagnostics.}
\description{Fits the fixed experimental/design mean and continuous-space residual covariance jointly rather than subtracting a kriged raw-response surface.}
\details{The 0.4.0 native engine profiles GLS fixed effects inside Gaussian ML/REML covariance optimization. The nlme adapter covers exponential, Gaussian and spherical correlation. geoR is optional. A Tier-2 georob route fits Gaussian ML/REML exponential, Gaussian, or spherical covariance with tuning.psi = 1000; its resistant-estimation role remains reserved for a later sensitivity module. Random genotype/treatment effects are reserved for the mixed spatial layer in 0.5.0.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
afs_fit_geostat(yield ~ block + genotype, d, covariance = "exponential",
                engine = "native")
afs_fit_geostat(yield ~ block + genotype, d, covariance = "gaussian",
                method = "ml", engine = "native")
afs_fit_geostat(yield ~ block + genotype, d, covariance = "spherical",
                engine = "nlme")
}
