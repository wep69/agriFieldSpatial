\name{afs_outlier}
\alias{afs_outlier}
\title{Flag unusual residuals without automatic deletion}
\usage{
afs_outlier(model, method = c("standardized", "studentized", "simulation"),
  threshold = NULL, adjust = c("none", "fdr"), action = "flag", ...)
}
\arguments{
\item{model}{Fitted \code{afs_model}.}
\item{method}{Standardized, studentized, or simulation residuals.}
\item{threshold}{Residual-magnitude cutoff, or p-value cutoff for simulation residuals.}
\item{adjust}{No multiplicity adjustment or FDR.}
\item{action}{Stable API currently accepts only \code{"flag"}.}
\item{...}{Reserved.}
}
\description{
Flag unusual residuals without automatic deletion. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
}
\value{
An auditable agriFieldSpatial S3 result containing the requested diagnostic or uncertainty analysis together with routing, failure, and reproducibility metadata.
}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
afs_outlier(m, method = "standardized")
}
