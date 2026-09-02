\name{afs_regression_krige}
\alias{afs_regression_krige}
\title{Regression kriging with an explicit mean component}
\usage{
afs_regression_krige(formula, data, model = NULL, newdata,
  residual_model = "auto", backend = "gstat", return_components = TRUE, ...)
}
\arguments{
\item{formula}{Explicit scientific mean/trend formula.}
\item{data}{Canonical \code{afs_data}.}
\item{model}{Optional fitted residual covariance model.}
\item{newdata}{Prediction data with coordinates and all mean-model covariates.}
\item{residual_model}{\code{auto} or a variogram family when \code{model} is omitted.}
\item{backend}{Kriging backend.}
\item{return_components}{Retain fitted mean and residual components.}
\item{...}{Arguments passed to residual kriging.}
}
\value{An \code{afs_kriging} object containing mean, spatial, and combined predictions.}
\description{Combines an explicitly fitted mean/trend model with kriging of its residual spatial process.}
\details{Treatment and genotype variables enter only when explicitly included in the formula; they are never inferred as spatial drift covariates.}
\examples{
\dontrun{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
nd <- as.data.frame(d[1:3,]); nd$row <- nd$row + .2; nd$col <- nd$col + .2
afs_regression_krige(yield ~ block + genotype,d,newdata=nd,backend="native")
afs_regression_krige(yield ~ block + genotype,d,newdata=nd,residual_model="exponential",backend="native")
rk <- afs_regression_krige(yield ~ block + genotype,d,newdata=nd); rk$components
}
}
