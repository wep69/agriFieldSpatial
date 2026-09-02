\name{afs_capabilities}
\alias{afs_capabilities}
\title{Inspect scientific/backend capabilities}
\description{Returns the capability registry without installing software and distinguishes backend availability from feature implementation in the current release.}
\usage{afs_capabilities(refresh = FALSE, python = FALSE, details = TRUE)}
\arguments{
  \item{refresh}{Logical; recompute installed-version status.}
  \item{python}{Logical; inspect optional Python modules through reticulate.}
  \item{details}{Logical; return the full or compact registry.}
}
\value{An S3 \code{afs_capabilities} data frame. In the full registry, \code{backend_available} reports local software availability, \code{feature_implemented} reports the current package-release boundary, and \code{ready} is true only when both conditions are met.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
