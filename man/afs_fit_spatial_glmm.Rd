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
\dontrun{afs_fit_spatial_glmm(count ~ treatment,pest_field,pest_design,family="poisson",spatial="exp",coordinates=c("x","y"))}
\dontrun{afs_fit_spatial_glmm(cbind(diseased,healthy) ~ treatment,disease_field,disease_design,family="binomial",spatial="mat",coordinates=c("x","y"))}
\dontrun{afs_fit_spatial_glmm(count ~ treatment,pest_field,pest_design,family="poisson",spatial="ar1",coordinates=c("col","row"))}
}
