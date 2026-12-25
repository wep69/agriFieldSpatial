\name{afs_fit_spde}
\alias{afs_fit_spde}
\title{Fit a Matern spatial field with the INLA SPDE approximation}
\usage{
afs_fit_spde(formula, data, design = NULL, coordinates = c("x", "y"),
  mesh = NULL, prior_range = NULL, prior_sigma = NULL, family = "gaussian",
  engine = "INLA", control = list(), ...)
}
\arguments{
\item{formula}{Fixed-effect formula. Random roles declared in \code{AfsDesign} are represented as iid random terms.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{Optional design; required for field-trial use.}
\item{coordinates}{Two numeric coordinate columns.}
\item{mesh}{Optional prebuilt INLA mesh.}
\item{prior_range,prior_sigma}{PC-prior probability statements.}
\item{family}{INLA response family. Release 0.5.0 validates Gaussian, Poisson, and binary-binomial responses; aggregated binomial trials are not converted silently.}
\item{engine}{Must be \code{INLA}.}
\item{control,...}{Mesh and INLA controls.}
}
\value{A Tier-2 \code{afs_model} retaining the mesh, SPDE model, priors, stack, spatial summaries, and diagnostics.}
\description{Fits a continuous-space Matern field through the INLA SPDE representation. Mesh and prior choices remain part of the scientific output.}
\examples{
data(afs_matern_truth)
xy <- afs_data(afs_matern_truth, "yield", "plot_id", x = "x", y = "y",
               genotype = "genotype")
des_xy <- afs_design(xy, "custom", genotype = "genotype", fixed = "genotype")
## INLA SPDE fit: heavy optional backend, declared opt-in only.
if (identical(Sys.getenv("AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES"), "true") && requireNamespace("INLA", quietly = TRUE)) {
  m <- afs_fit_spde(yield ~ genotype, xy, des_xy, coordinates = c("x", "y"),
                    prior_range = c(20, .05), prior_sigma = c(5, .05))
  afs_spatial_trend(m, se = TRUE)
} else {
  cat("SKIP (declared): INLA SPDE fit not run; set",
      "AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true with INLA installed.\n")
}
}
