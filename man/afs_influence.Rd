\name{afs_influence}
\alias{afs_influence}
\title{Influence diagnostics for spatial field-trial models}
\usage{
afs_influence(model, unit = c("plot","block","genotype"), method = c("approx","delete_refit"), metrics = c("estimate","fit","rank"), max_refits = Inf, parallel = FALSE, ...)
}
\description{
Influence diagnostics for spatial field-trial models. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
