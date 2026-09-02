\name{afs_precision_boot}
\alias{afs_precision_boot}
\title{Paired bootstrap uncertainty for precision gain}
\usage{
afs_precision_boot(model, reference, B = 999, method = "parametric", metrics = c("sed","pev","cv_rmse"), seed = NULL, ...)
}
\description{
Paired bootstrap uncertainty for precision gain. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
