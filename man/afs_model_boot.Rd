\name{afs_model_boot}
\alias{afs_model_boot}
\title{Bootstrap model-selection and equivalence uncertainty}
\usage{
afs_model_boot(plan_or_models, data = NULL, B = 499, method = "parametric", compare = TRUE, seed = NULL, parallel = FALSE, ...)
}
\description{
Bootstrap model-selection and equivalence uncertainty. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
