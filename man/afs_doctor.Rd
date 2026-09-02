\name{afs_doctor}
\alias{afs_doctor}
\title{Diagnose local readiness for a plan}
\description{Cross-references a plan with the capability registry, distinguishes planned features from executable features, and returns non-destructive installation guidance.}
\usage{afs_doctor(plan = NULL, include_python = FALSE, verbose = TRUE)}
\arguments{
  \item{plan}{Optional AfsSpatialPlan.}
  \item{include_python}{Logical; include optional Python inspection.}
  \item{verbose}{Logical; print a concise readiness message.}
}
\value{An S3 \code{afs_doctor} object containing a readiness table. Future features remain labelled as planned even when their upstream backend is installed.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
