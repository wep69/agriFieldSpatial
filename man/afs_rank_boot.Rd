\name{afs_rank_boot}
\alias{afs_rank_boot}
\title{Bootstrap genotype or treatment rank uncertainty}
\usage{
afs_rank_boot(model, term = "genotype", B = 999, method = "parametric",
  top_k = c(5, 10), seed = NULL, ...)
}
\arguments{
\item{model}{Fitted model with a fixed or random genotype/treatment estimand.}
\item{term}{Genetic/treatment term.}
\item{B}{Number of bootstrap replicates.}
\item{method}{Parametric bootstrap (plug-in DGP; see Details).}
\item{top_k}{One or more top-k set sizes.}
\item{seed}{Reproducibility seed.}
\item{...}{Reserved.}
}
\description{
Bootstrap genotype or treatment rank uncertainty. Summaries carry a labelled 95% percentile interval and \code{frequency_top_k} (bootstrap frequency; \code{probability_*} is a deprecated alias with identical values). Failed replicates remain in audit metadata and attempted denominators.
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
## B = 19 is a declared smoke size (warning shown; use B >= 999 in work).
afs_rank_boot(m, B = 19, top_k = 3, seed = 1)
}
