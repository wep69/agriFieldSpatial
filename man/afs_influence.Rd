\name{afs_influence}
\alias{afs_influence}
\title{Influence diagnostics for spatial field-trial models}
\usage{
afs_influence(model, unit = c("plot", "block", "genotype"),
  method = c("approx", "delete_refit"),
  metrics = c("estimate", "fit", "rank"), max_refits = Inf,
  parallel = FALSE, ...)
}
\arguments{
\item{model}{Fitted \code{afs_model} with preserved plot IDs and design roles.}
\item{unit}{Deletion unit for influence: plot, block, or genotype.}
\item{method}{Approximate diagnostics or exact delete-and-refit sensitivity.}
\item{metrics}{Influence domains to retain.}
\item{max_refits}{Maximum exact refits.}
\item{parallel}{Use optional \code{future.apply} for exact refits.}
\item{...}{Reserved backend arguments.}
}
\description{
Influence diagnostics for spatial field-trial models. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
afs_influence(m, unit = "plot", method = "approx")
}
