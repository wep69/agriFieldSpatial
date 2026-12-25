\name{afs_data}
\alias{afs_data}
\title{Create canonical agricultural field-trial data}
\description{Creates an S3 afs_data object while preserving observed values and supplied row order exactly. The retained hash is row-order invariant (rows sorted by plot_id).}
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
  \item{units}{Measurement units as a named list or named character vector
with canonical keys \code{response} (e.g. \code{"Mg ha-1"}) and
\code{coordinate_units} (e.g. \code{"m"}); \code{coordinates}/\code{coordinate} are accepted
aliases for \code{coordinate_units}. Declared units travel into figure axes
and legends; undeclared units are shown as undeclared, never guessed.}
  \item{metadata}{Additional provenance metadata.}
  \item{strict}{Logical; enforce structural construction checks.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
