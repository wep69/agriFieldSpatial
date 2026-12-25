\name{afs_model_boot}
\alias{afs_model_boot}
\title{Bootstrap model-selection and equivalence uncertainty}
\usage{
afs_model_boot(plan_or_models, data = NULL, B = 499,
  method = "parametric", compare = TRUE, seed = NULL, parallel = FALSE,
  dgp = c("each_candidate", "mixture"), dgp_weights = NULL, ...)
}
\arguments{
\item{plan_or_models}{A list of fitted \code{afs_model} candidates, or an object containing a \code{$models} list of fitted candidates.}
\item{data}{Optional canonical data. The data state must match all models.}
\item{B}{Number of bootstrap replicates per DGP candidate (\code{dgp = "each_candidate"}) or in total (\code{dgp = "mixture"}).}
\item{method}{Parametric bootstrap (plug-in DGP per candidate).}
\item{compare}{Run \code{afs_compare()} on every successfully refitted candidate set.}
\item{seed}{Reproducibility seed.}
\item{parallel}{Use optional \code{future.apply}.}
\item{dgp}{\code{"each_candidate"} (selection matrix, default) or \code{"mixture"}.}
\item{dgp_weights}{Mixture weights, named by candidate or in candidate order; only used with \code{dgp = "mixture"}. Equal weights by default.}
\item{...}{Passed to \code{afs_compare()} (e.g. \code{criteria = "aicc"}).}
}
\description{
Bootstrap model-selection and equivalence uncertainty. The 0.7.0 implementation preserves experimental-design semantics, retains failed replicates or refits in audit metadata, and does not delete observations automatically.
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
## B = 9 is a declared smoke size (warning shown; use B >= 499 in work).
afs_model_boot(list(classical = m, ar1 = ma), B = 9, seed = 1,
               criteria = "aicc")
}
