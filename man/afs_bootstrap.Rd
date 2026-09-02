\name{afs_bootstrap}
\alias{afs_bootstrap}
\title{Design-aware and spatial bootstrap engine}
\usage{
afs_bootstrap(model = NULL, data = NULL, design = NULL, method = c("parametric","conditional_spatial","spatial_block","design_cluster"), B = 999, block = NULL, cluster = NULL, refit = TRUE, seed = NULL, parallel = FALSE, spec = NULL, ...)
}
\description{
Design-aware and spatial bootstrap engine. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
