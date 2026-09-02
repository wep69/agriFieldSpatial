\name{afs_variogram_boot}
\alias{afs_variogram_boot}
\title{Bootstrap variogram and family-selection uncertainty}
\usage{
afs_variogram_boot(vgm_or_fit, data = NULL, method = c("parametric","spatial_block"), B = 999, refit_candidates = TRUE, seed = NULL, ...)
}
\description{
Bootstrap variogram and family-selection uncertainty. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
