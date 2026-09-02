\name{afs_validate}
\alias{afs_validate}
\title{Validate foundational field-trial semantics}
\description{Runs non-destructive structural checks and returns PASS/WARN/FAIL records.}
\usage{afs_validate(x, design = NULL, checks = c("identity", "geometry", "design",
  "estimability", "support", "missingness", "spacing", "confounding"),
  level = c("basic", "full"), strict = FALSE)}
\arguments{
  \item{x}{afs_data, AfsField, AfsDesign, or AfsSpatialPlan object.}
  \item{design}{Optional AfsDesign for trial data.}
  \item{checks}{Character vector of requested validation checks.}
  \item{level}{Basic or full validation depth.}
  \item{strict}{Logical; stop after the audit if any FAIL is present.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
