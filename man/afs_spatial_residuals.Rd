\name{afs_spatial_residuals}
\alias{afs_spatial_residuals}
\title{Integrated spatial residual diagnostics}
\usage{
afs_spatial_residuals(model, diagnostics = c("map","moran","variogram","rowcol"), standardize = TRUE, ...)
}
\description{
Integrated spatial residual diagnostics. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
