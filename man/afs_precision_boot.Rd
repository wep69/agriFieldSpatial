\name{afs_precision_boot}
\alias{afs_precision_boot}
\title{Paired bootstrap uncertainty for precision gain}
\usage{
afs_precision_boot(model, reference, B = 999, method = "parametric",
  metrics = c("sed", "pev", "cv_rmse"), seed = NULL,
  dgp = c("candidate", "reference", "both", "mixture"),
  dgp_weights = NULL, ...)
}
\arguments{
\item{model}{Candidate fitted model.}
\item{reference}{Reference fitted model.}
\item{B}{Number of paired bootstrap replicates (per DGP for \code{dgp = "both"}).}
\item{method}{Parametric bootstrap (plug-in DGP as declared by \code{dgp}).}
\item{metrics}{Precision metrics.}
\item{seed}{Reproducibility seed.}
\item{dgp}{Data-generating process: \code{"candidate"} (default), \code{"reference"}, \code{"both"}, or \code{"mixture"}.}
\item{dgp_weights}{Mixture weights over \code{c(candidate, reference)}, named or in that order; only used with \code{dgp = "mixture"}.}
\item{...}{Reserved.}
}
\description{
Paired bootstrap uncertainty for precision gain. Summaries carry a labelled 95% percentile interval (\code{interval_level/type/source}) and \code{frequency_gain_positive} (bootstrap frequency; \code{probability_*} is a deprecated alias with identical values). Failed replicates remain in audit metadata and attempted denominators.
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
ma <- afs_fit_ar1(yield ~ block + genotype, d, axis = "row", group = "col")
## B = 9 is a declared smoke size (warning shown; use B >= 999 in work).
afs_precision_boot(ma, m, B = 9, metrics = "sed", seed = 1)
}
