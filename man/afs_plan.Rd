\name{afs_plan}
\alias{afs_plan}
\title{Freeze a design-aware spatial analysis plan}
\description{Creates an AfsSpatialPlan without fitting a model.}
\usage{afs_plan(data, design, goal = c("inference", "prediction", "selection", "design"),
  genotype = c("auto", "fixed", "random"), spatial = c("auto", "none", "screen", "full"),
  variogram = c("auto", "none"), uncertainty = c("none", "bootstrap", "bayes"),
  candidates = NULL, seed = NULL, strict = TRUE, metadata = list())}
\arguments{
  \item{data}{Canonical afs_data object.}
  \item{design}{AfsDesign linked to the canonical data state.}
  \item{goal}{Scientific goal: inference, prediction, selection, or design.}
  \item{genotype}{Fixed/random genotype policy.}
  \item{spatial}{Spatial-analysis scope.}
  \item{variogram}{Variogram policy.}
  \item{uncertainty}{Uncertainty layer.}
  \item{candidates}{Optional explicit future model candidate IDs.}
  \item{seed}{Optional non-negative integer seed.}
  \item{strict}{Logical; explicit unavailable candidates stop planning when TRUE.}
  \item{metadata}{Additional plan metadata.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
