\name{afs_bayes_ar1xar1}
\alias{afs_bayes_ar1xar1}
\title{Bayesian separable AR1 by AR1 lattice analysis}
\usage{
afs_bayes_ar1xar1(formula, data, design = NULL, row = "row", col = "col", prior_rho_row = NULL, prior_rho_col = NULL, prior_precision = NULL, family = "gaussian", engine = "INLA", ...)
}
\arguments{
\item{formula}{Fixed-effect formula.}\item{data}{Canonical \code{afs_data}.}\item{design}{Optional design.}\item{row,col}{Ordered lattice columns.}\item{prior_rho_row,prior_rho_col}{Fisher-z Normal priors as mean and SD.}\item{prior_precision}{PC prior statement for spatial SD/precision.}\item{family}{Gaussian in the validated 0.8.0 route.}\item{engine}{Must be \code{INLA}.}\item{...}{INLA arguments; optional \code{control} carries the rho grid.}
}
\value{S3 \code{afs_bayes} containing the finite-grid posterior over row and column correlations, failures and diagnostics.}
\description{Uses a separable AR1 by AR1 precision at each correlation-grid cell and combines INLA marginal likelihoods with explicit priors. Each cell log marginal likelihood is corrected by +0.5*log|Q| for the supplied generic0 precision matrix (the determinant INLA omits); raw and corrected values are retained in the grid audit.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
## INLA grid fit: heavy optional backend. Runs only under the declared
## opt-in with INLA installed; otherwise prints this SKIP (never silent).
if (identical(Sys.getenv("AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES"), "true") && requireNamespace("INLA", quietly = TRUE)) {
  b <- afs_bayes_ar1xar1(yield ~ genotype, d, des,
                         prior_rho_row = c(0, .75), prior_rho_col = c(0, .75),
                         prior_precision = c(5, .05),
                         control = list(rho_grid = seq(-.7, .9, by = .2)))
  b$posterior$rho_summary
} else {
  cat("SKIP (declared): INLA AR1xAR1 grid fit not run; set",
      "AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true with INLA installed.\n")
}
}
