\name{afs_layout}
\alias{afs_layout}
\title{Define field geometry and lattice semantics}
\description{Creates an AfsField object and field-geometry metadata.}
\usage{afs_layout(x, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL,
  plot_width = NULL, plot_length = NULL, orientation = NULL, serpentine = FALSE,
  holes = NULL, strict = TRUE)}
\arguments{
  \item{x}{An afs_data object or raw data frame.}
  \item{row,col}{Row and column column names for raw input or overrides.}
  \item{x_coord,y_coord}{Metric-coordinate column names.}
  \item{plot_width,plot_length}{Optional positive physical plot dimensions.}
  \item{orientation}{Optional physical orientation metadata.}
  \item{serpentine}{Logical acquisition-order flag; physical neighbors are unchanged.}
  \item{holes}{Optional data frame with row and col for non-planted cells.}
  \item{strict}{Logical structural-check policy.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
