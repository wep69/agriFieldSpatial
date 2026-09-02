\name{afs_outlier}
\alias{afs_outlier}
\title{Flag unusual residuals without automatic deletion}
\usage{
afs_outlier(model, method = c("standardized","studentized","simulation"), threshold = NULL, adjust = c("none","fdr"), action = "flag", ...)
}
\description{
Flag unusual residuals without automatic deletion. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
