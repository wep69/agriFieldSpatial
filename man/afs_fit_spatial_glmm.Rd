\name{afs_fit_spatial_glmm}
\alias{afs_fit_spatial_glmm}
\title{Fit non-Gaussian or Gaussian spatial mixed models}
\usage{
afs_fit_spatial_glmm(formula, data, design = NULL, family,
  spatial = c("exp", "gau", "mat", "ar1", "spde"),
  coordinates = NULL, engine = c("auto", "glmmTMB", "INLA"),
  control = list(), ...)
}
\arguments{
\item{formula}{Mean-model formula.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{Design object whose random roles are retained.}
\item{family}{Response family object or supported family name.}
\item{spatial}{Spatial covariance/latent-field family.}
\item{coordinates}{Coordinate columns. For \code{ar1}, the first is the discrete axis and the optional second defines independent groups.}
\item{engine}{\code{glmmTMB} or \code{INLA}.}
\item{control}{Backend control list.}
\item{...}{Additional backend arguments.}
}
\value{A Tier-2 S3 \code{afs_model}.}
\description{Provides explicitly capability-gated spatial GLMMs. The glmmTMB covariance routes are treated as Tier 2. The 0.5.0 SPDE router validates Gaussian, Poisson, and binary-binomial responses and refuses silent translation of unsupported family parameterizations.}
\examples{
z <- expand.grid(row = 1:4, col = 1:4)
z$plot_id <- paste0("p", 1:16); z$block <- factor(z$row)
z$trt <- factor(rep(c("A", "B"), 8)); z$count <- rep(c(1, 2, 3, 4), 4)
d <- afs_data(z, "count", "plot_id", row = "row", col = "col",
              block = "block", treatment = "trt")
des <- afs_design(d, "custom", block = "block", treatment = "trt",
                  fixed = "treatment", random = "block")
## glmmTMB is an optional Suggests backend: run when installed, else SKIP.
if (requireNamespace("glmmTMB", quietly = TRUE)) {
  afs_fit_spatial_glmm(count ~ trt, d, des, family = "poisson",
                       spatial = "exp", engine = "glmmTMB")
} else {
  cat("SKIP (declared): optional backend 'glmmTMB' is not installed.",
      "The INLA/SPDE route is exercised under the heavy opt-in in",
      "afs_fit_spde/afs_bayes_spde.\n")
}
}
