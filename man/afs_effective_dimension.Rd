\name{afs_effective_dimension}
\alias{afs_effective_dimension}
\title{Extract SpATS effective-dimension summaries}
\usage{afs_effective_dimension(model, component = NULL, standardized = TRUE)}
\arguments{
\item{model}{SpATS-backed \code{afs_model}.}
\item{component}{Optional component filter.}
\item{standardized}{Add effective/nominal dimension ratio where defined.}
}
\value{A tidy table containing backend-reported effective and nominal dimensions.}
\description{Returns SpATS complexity summaries directly; it does not manufacture an effective-dimension surrogate for other engines.}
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
  afs_effective_dimension(spats_model)
  afs_effective_dimension(spats_model, standardized = FALSE)
} else {
  cat("SKIP (declared): optional backend 'SpATS' is not installed.\n")
}
}
