\name{afs_field_map}
\alias{afs_field_map}
\title{Plot field geometry and plot-level values}
\description{Creates a descriptive field map that preserves physical geometry and does not imply spatial fitting.}
\usage{afs_field_map(x, value = NULL, fill = NULL, label = NULL, show_design = TRUE,
  show_missing = TRUE, coord = c("grid", "metric"), return_data = FALSE, ...)}
\arguments{
  \item{x}{afs_data or AfsField object.}
  \item{value,fill,label}{Optional plot-level column names for afs_data.}
  \item{show_design}{Logical; reserved for design-overlay compatibility.}
  \item{show_missing}{Logical; display unobserved cells inside the grid extent.}
  \item{coord}{Grid or metric coordinate mode.}
  \item{return_data}{Logical; return an afs_map bundle with plot and data.}
  \item{...}{Reserved for future map adapters.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
