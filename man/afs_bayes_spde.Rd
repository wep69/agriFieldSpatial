\name{afs_bayes_spde}
\alias{afs_bayes_spde}
\title{Bayesian Matern SPDE field-trial analysis with explicit priors}
\usage{
afs_bayes_spde(formula, data, design = NULL, coordinates = c("x", "y"), family = "gaussian", prior_range, prior_sigma, genotype = c("auto", "fixed", "random"), mesh = NULL, control = list(), seed = NULL, ...)
}
\arguments{
\item{formula}{Fixed-effect formula.}\item{data}{Canonical \code{afs_data}.}\item{design}{Optional \code{AfsDesign}.}\item{coordinates}{Two metric coordinate columns.}\item{family}{Validated INLA family.}\item{prior_range}{Explicit PC range-prior statement.}\item{prior_sigma}{Explicit PC marginal-SD prior statement.}\item{genotype}{Genotype role check.}\item{mesh}{Optional INLA mesh.}\item{control}{Mesh/INLA controls.}\item{seed}{Seed retained in audit metadata.}\item{...}{Additional validated INLA arguments.}
}
\value{S3 \code{afs_bayes} retaining the INLA result, posterior summaries, priors, mesh and diagnostics.}
\description{Adds an explicit-prior Bayesian contract around the validated INLA/SPDE field-trial route.}
\examples{
data(afs_matern_truth)
xy <- afs_data(afs_matern_truth, "yield", "plot_id", x = "x", y = "y",
               genotype = "genotype")
des_xy <- afs_design(xy, "custom", genotype = "genotype", fixed = "genotype")
## INLA SPDE fit: heavy optional backend, declared opt-in only.
if (identical(Sys.getenv("AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES"), "true") && requireNamespace("INLA", quietly = TRUE)) {
  b <- afs_bayes_spde(yield ~ genotype, xy, des_xy,
                      coordinates = c("x", "y"),
                      prior_range = c(20, .05), prior_sigma = c(5, .05))
  afs_posterior_summary(b, threshold = 0)
} else {
  cat("SKIP (declared): INLA SPDE fit not run; set",
      "AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true with INLA installed.\n")
}
}
