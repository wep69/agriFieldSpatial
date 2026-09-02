\name{afs_variogram_rank}
\alias{afs_variogram_rank}
\title{Multi-criterion ranking of variogram candidates}
\usage{
afs_variogram_rank(fits, data = NULL,
  criteria = c("convergence", "cv_rmse", "cv_mae", "bias", "std_error",
    "coverage", "aicc", "bic", "residual_spatial", "bootstrap_stability",
    "complexity"),
  selection = c("pareto", "cv_first", "likelihood_first", "weighted"),
  weights = NULL, tolerance = list(), return_all = TRUE, ...)
}
\arguments{
\item{fits}{One fitted variogram or a candidate-fit list.}
\item{data}{Optional original data reserved for external validation adapters.}
\item{criteria}{Evidence fields retained for ranking.}
\item{selection}{Selection policy.}
\item{weights}{Explicit named weights required only for weighted mode.}
\item{tolerance}{Named equivalence tolerances.}
\item{return_all}{Retain all candidates in the visible table.}
\item{...}{Reserved.}
}
\value{An S3 \code{afs_vgm_rank} object containing the full comparison table, Pareto set, selected candidate set, comparability flags, and routing log.}
\description{Ranks candidate families without a hidden weighted sum. Likelihood information criteria are used only when fitted to comparable data under the same likelihood method; missing criteria remain missing.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
m <- afs_fit_classical(yield ~ block + genotype, d)
v <- afs_variogram(m, n_lags = 8)
fits <- afs_variogram_fit(v,
  candidates = afs_variogram_candidates(v, families = c("exponential","spherical","gaussian")))
afs_variogram_rank(fits)
afs_variogram_rank(fits, selection = "weighted", weights = c(cv_rmse = .7, complexity = .3))
}
