\name{afs_robust_sensitivity}
\alias{afs_robust_sensitivity}
\title{Resistant spatial sensitivity analysis}
\usage{
afs_robust_sensitivity(formula = NULL, data = NULL, model = NULL, engine = c("georob","refit"), compare = c("fixed","variance","spatial","rank"), ...)
}
\description{
Resistant spatial sensitivity analysis. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
