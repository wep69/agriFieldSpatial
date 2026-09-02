\name{afs_local_anomaly}
\alias{afs_local_anomaly}
\title{Local anomaly diagnostics for field trials}
\usage{
afs_local_anomaly(x, model = NULL, neighbors = "rook", statistic = c("neighbor_z","local_moran","conditional_residual"), permutations = 999, seed = NULL, ...)
}
\description{
Local anomaly diagnostics for field trials. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
