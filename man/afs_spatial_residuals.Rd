\name{afs_spatial_residuals}
\alias{afs_spatial_residuals}
\title{Integrated spatial residual diagnostics}
\usage{
afs_spatial_residuals(model,
  diagnostics = c("map", "moran", "variogram", "rowcol"),
  standardize = TRUE, ...)
}
\arguments{
\item{model}{Fitted \code{afs_model}.}
\item{diagnostics}{Any of map, Moran, variogram, and row/column diagnostics.}
\item{standardize}{Standardize residuals for map/table presentation.}
\item{...}{Additional arguments, including \code{permutations} and \code{seed} for Moran.}
}
\description{
Integrated spatial residual diagnostics. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
afs_spatial_residuals(m)
}
