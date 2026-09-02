\name{afs_data}
\alias{afs_data}
\title{Create canonical agricultural field-trial data}
\description{Creates an S3 afs_data object while preserving observed values exactly.}
\usage{afs_data(data, response, plot_id, row = NULL, col = NULL, x = NULL, y = NULL,
  block = NULL, replicate = NULL, treatment = NULL, genotype = NULL,
  check = NULL, subplot = NULL, units = NULL, metadata = list(), strict = TRUE)}
\arguments{
  \item{data}{A data frame, tibble, or point \code{sf} object.}
  \item{response}{Name of the numeric response column.}
  \item{plot_id}{Name of the unique experimental-unit identifier.}
  \item{row,col}{Optional integer-valued field row and column columns.}
  \item{x,y}{Optional numeric metric-coordinate columns.}
  \item{block,replicate,treatment,genotype,check,subplot}{Optional design-role column names.}
  \item{units}{Named unit metadata.}
  \item{metadata}{Additional provenance metadata.}
  \item{strict}{Logical; enforce structural construction checks.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
