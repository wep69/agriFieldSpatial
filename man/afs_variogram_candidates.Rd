\name{afs_variogram_candidates}
\alias{afs_variogram_candidates}
\title{Variogram family registry and admissibility}
\usage{
afs_variogram_candidates(x = NULL, target = c("fit", "kriging", "simulation"),
  families = "recommended", nested = FALSE, backend = "auto",
  tier_max = 2, include_expert = FALSE)
}
\arguments{
\item{x}{Optional empirical variogram.}
\item{target}{Scientific use that determines admissibility filters.}
\item{families}{Recommended, all, or explicit family names.}
\item{nested}{Whether downstream nested structures are allowed.}
\item{backend}{Backend filter.}
\item{tier_max,include_expert}{Validation-tier controls.}
}
\value{\code{afs_variogram_candidates()} returns a list of S7 \code{AfsVariogramSpec} objects. Nested structures are specified with \code{\link{afs_variogram_nested}}.}
\description{Separates mathematical availability from covariance, kriging, simulation, backend, and validation-tier admissibility.}
\examples{
afs_variogram_candidates(target = "fit")
afs_variogram_candidates(target = "kriging", families = c("exponential", "power"), tier_max = 3, include_expert = TRUE)
afs_variogram_nested(components = c("exponential", "spherical"))
}
