\name{afs_variogram_boot}
\alias{afs_variogram_boot}
\title{Bootstrap variogram and family-selection uncertainty}
\usage{
afs_variogram_boot(vgm_or_fit, data = NULL,
  method = c("parametric", "spatial_block"), B = 999,
  refit_candidates = TRUE, seed = NULL,
  dgp = c("each_candidate", "mixture"), dgp_weights = NULL,
  bounds = NULL, ...)
}
\arguments{
\item{vgm_or_fit}{Empirical \code{afs_variogram}, one \code{afs_vgm_fit}, or an \code{afs_vgm_fit_list}.}
\item{data}{Optional original canonical data; normally recovered from the variogram.}
\item{method}{Parametric covariance simulation or moving spatial-block bootstrap.}
\item{B}{Number of replicates per DGP family (\code{dgp = "each_candidate"}) or in total (mixture / spatial-block).}
\item{refit_candidates}{Refit the supplied candidate family/families.}
\item{seed}{Reproducibility seed.}
\item{dgp}{Parametric DGP: \code{"each_candidate"} (default) or \code{"mixture"}.}
\item{dgp_weights}{Mixture weights named by candidate id (see \code{dgp_declaration}) or in candidate order; only for \code{dgp = "mixture"}.}
\item{bounds}{Optional named list of \code{c(lower, upper)} bounds for \code{nugget}/\code{psill}/\code{range}/\code{shape}, applied to every candidate refit. \code{NULL} uses template bounds if present, else derived protective bounds.}
\item{...}{Reserved.}
}
\description{
Bootstrap variogram and family-selection uncertainty. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
v <- afs_variogram(m, n_lags = 8)
f <- afs_variogram_fit(v, family = "exponential")
## B = 9 is a declared smoke size (warning shown; use B >= 999 in work);
## refit_candidates = FALSE keeps the example fast.
afs_variogram_boot(f, B = 9, seed = 1, refit_candidates = FALSE)
}
