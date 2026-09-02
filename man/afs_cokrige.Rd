\name{afs_cokrige}
\alias{afs_cokrige}
\title{Cokriging with a linear model of coregionalization}
\usage{
afs_cokrige(primary, secondary, coordinates, newdata, models = NULL,
  cross_variogram = "auto", fit_lmc = TRUE, backend = "gstat", ...)
}
\arguments{
\item{primary,secondary}{Numeric vectors or column names.}
\item{coordinates}{Data frame containing paired coordinates and variables when names are used.}
\item{newdata}{Prediction coordinates.}
\item{models}{Optional initial gstat variogram model.}
\item{cross_variogram}{Cross-variogram policy.}
\item{fit_lmc}{Fit a positive-semidefinite linear model of coregionalization.}
\item{backend}{Tier-2 \code{gstat} backend.}
\item{...}{Arguments forwarded to LMC fitting.}
}
\value{An \code{afs_kriging} object retaining primary predictions, cross-variogram and fitted LMC diagnostics.}
\description{Supports multivariable cokriging when a scientifically meaningful secondary variable and cross-covariance structure are available.}
\examples{
\dontrun{
df <- data.frame(x=1:10,y=rep(1:2,5),yield=rnorm(10),ec=rnorm(10))
afs_cokrige("yield","ec",df,data.frame(x=5.5,y=1.5))
afs_cokrige(df$yield,df$ec,df[c("x","y")],data.frame(x=5.5,y=1.5))
afs_cokrige("yield","ec",df,data.frame(x=c(3,7),y=c(1,2)),fit_lmc=TRUE)
}
}
