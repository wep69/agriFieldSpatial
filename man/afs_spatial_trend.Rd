\name{afs_spatial_trend}
\alias{afs_spatial_trend}
\title{Extract an explicitly fitted spatial trend}
\usage{afs_spatial_trend(model, grid = NULL, component = c("total", "smooth", "row", "col"), se = FALSE, ...)}
\arguments{
\item{model}{Supported SpATS or SPDE \code{afs_model}.}
\item{grid}{Prediction/extraction grid where supported.}
\item{component}{Requested fitted spatial component.}
\item{se}{Retain uncertainty where backend supports it.}
\item{...}{Compatible backend arguments.}
}
\value{An S3 \code{afs_spatial_trend} with coordinates, fitted component, provenance, and uncertainty when available.}
\description{Extracts spatial components without recomputing or re-smoothing raw observations.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
if (requireNamespace("SpATS", quietly = TRUE)) {
  spats_model <- afs_fit_spats("yield", "genotype", d, des,
                               genotype_as = "fixed", spatial = "PSANOVA",
                               nseg = c(4, 6))
  afs_spatial_trend(spats_model)
  afs_spatial_trend(spats_model, component = "smooth")
} else {
  cat("SKIP (declared): optional backend 'SpATS' is not installed.\n")
}
}
