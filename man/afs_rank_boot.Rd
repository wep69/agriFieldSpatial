\name{afs_rank_boot}
\alias{afs_rank_boot}
\title{Bootstrap genotype or treatment rank uncertainty}
\usage{
afs_rank_boot(model, term = "genotype", B = 999, method = "parametric", top_k = c(5,10), seed = NULL, ...)
}
\description{
Bootstrap genotype or treatment rank uncertainty. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
\dontrun{
# See vignettes v12 and v13 for complete agronomic workflows.
}
}
