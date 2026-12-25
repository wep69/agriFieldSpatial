\name{afs_local_anomaly}
\alias{afs_local_anomaly}
\title{Local anomaly diagnostics for field trials}
\usage{
afs_local_anomaly(x, model = NULL, neighbors = "rook",
  statistic = c("neighbor_z", "local_moran", "conditional_residual"),
  permutations = 999, seed = NULL, ...)
}
\arguments{
\item{x}{Canonical \code{afs_data} or fitted \code{afs_model}.}
\item{model}{Optional fitted model; model residuals are preferred for formal diagnosis.}
\item{neighbors}{Rook, queen, distance, or k-nearest neighborhood rule.}
\item{statistic}{Neighbor-z, local Moran, or conditional-residual statistic.}
\item{permutations}{Number of permutation draws for local Moran inference.}
\item{seed}{Reproducibility seed.}
\item{...}{Passed to \code{afs_neighbor_map()}.}
}
\description{
Local anomaly diagnostics for field trials. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
## permutations = 99 is a declared smoke size for the example.
afs_local_anomaly(d, model = m, permutations = 99, seed = 1)
}
