\name{afs_bootstrap}
\alias{afs_bootstrap}
\title{Design-aware and spatial bootstrap engine}
\usage{
afs_bootstrap(model = NULL, data = NULL, design = NULL,
  method = c("parametric", "conditional_spatial", "spatial_block",
             "design_cluster"),
  B = 999, block = NULL, cluster = NULL, refit = TRUE, seed = NULL,
  parallel = FALSE, spec = NULL, ...)
}
\arguments{
\item{model}{Optional fitted \code{afs_model} used for simulation/refitting.}
\item{data}{Optional canonical data when a model is not required by the route.}
\item{design}{Optional \code{AfsDesign}.}
\item{method}{Parametric, conditional-spatial, spatial-block, or design-cluster bootstrap.}
\item{B}{Number of bootstrap replicates.}
\item{block}{Spatial-block definition; a column name or vector aligned to plots.}
\item{cluster}{Experimental cluster definition; defaults to declared block when available.}
\item{refit}{Refit the model on every resampled response.}
\item{seed}{Reproducibility seed.}
\item{parallel}{Use optional \code{future.apply}.}
\item{spec}{Optional \code{AfsBootstrapSpec}.}
\item{...}{Reserved backend arguments.}
}
\description{
Design-aware and spatial bootstrap engine. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically. Parametric/conditional draws for classical, lme4, nlme and native spatial engines are generated in canonical plot_id order, so the same seed gives the same per-plot realisation under input row permutation.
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
## B = 19 is a declared smoke size (the function warns: percentile
## intervals/frequencies need B >= 199, ideally 999).
afs_bootstrap(m, method = "parametric", B = 19, seed = 1)
}
