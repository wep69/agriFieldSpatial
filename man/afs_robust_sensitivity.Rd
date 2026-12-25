\name{afs_robust_sensitivity}
\alias{afs_robust_sensitivity}
\title{Resistant spatial sensitivity analysis}
\usage{
afs_robust_sensitivity(formula = NULL, data = NULL, model = NULL,
  engine = c("georob", "refit"),
  compare = c("fixed", "variance", "spatial", "rank"), ...)
}
\arguments{
\item{formula}{Optional fixed-effects formula when \code{model} is not supplied.}
\item{data}{Optional canonical \code{afs_data}.}
\item{model}{Optional fitted \code{afs_model}.}
\item{engine}{\code{georob} or controlled \code{refit} sensitivity.}
\item{compare}{Domains: fixed, variance, spatial, rank.}
\item{...}{Optional \code{tuning.psi} for georob or \code{threshold} for refit screening.}
}
\description{
Resistant spatial sensitivity analysis. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
## Native refit route executes here; engine = "georob" additionally needs
## the optional georob backend and declared tuning.
afs_robust_sensitivity(model = m, engine = "refit")
}
