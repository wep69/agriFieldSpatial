\name{afs_variogram_candidates}
\alias{afs_variogram_candidates}
\alias{afs_variogram_nested}
\title{Variogram family registry and nested specifications}
\usage{
afs_variogram_candidates(x = NULL, target = c("fit", "kriging", "simulation"),
  families = "recommended", nested = FALSE, backend = "auto",
  tier_max = 2, include_expert = FALSE)

afs_variogram_nested(..., components, nugget = TRUE,
  constraints = NULL, backend = "gstat")
}
\arguments{
\item{x}{Optional empirical variogram.}
\item{target}{Scientific use that determines admissibility filters.}
\item{families}{Recommended, all, or explicit family names.}
\item{nested}{Whether downstream nested structures are allowed.}
\item{backend}{Backend filter.}
\item{tier_max,include_expert}{Validation-tier controls.}
\item{...}{Optional directly supplied components.}
\item{components}{Structured variogram specifications or family labels.}
\item{nugget}{Estimate a nugget in the nested model.}
\item{constraints}{Optional named fitting constraints.}
}
\value{\code{afs_variogram_candidates()} returns a list of S7 \code{AfsVariogramSpec} objects. \code{afs_variogram_nested()} returns one nested \code{AfsVariogramSpec}.}
\description{Separates mathematical availability from covariance, kriging, simulation, backend, and validation-tier admissibility.}
\examples{
afs_variogram_candidates(target = "fit")
afs_variogram_candidates(target = "kriging", families = c("exponential", "power"), tier_max = 3, include_expert = TRUE)
afs_variogram_nested(components = c("exponential", "spherical"))
}
