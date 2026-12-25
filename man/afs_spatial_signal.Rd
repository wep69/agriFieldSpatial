\name{afs_spatial_signal}
\alias{afs_spatial_signal}
\title{Summarize exploratory residual spatial signal}
\usage{
afs_spatial_signal(x, model = NULL, variable = NULL,
  tests = c("moran", "variogram", "trend", "rowcol"),
  permutations = 999, seed = NULL, alpha = 0.05, ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{afs_model}.}
\item{model}{Optional design-aware baseline.}
\item{variable}{Optional explicitly exploratory raw numeric variable.}
\item{tests}{Diagnostic components.}
\item{permutations}{Moran permutation count.}
\item{seed}{Optional seed.}
\item{alpha}{Diagnostic reference level.}
\item{...}{Passed to neighborhood diagnostics.}
}
\value{An \code{afs_spatial_signal} object containing each component result and a descriptive evidence count.}
\description{Combines residual spatial diagnostics without manufacturing an omnibus p-value and without forcing a spatial model. In release 0.3.0 the variogram component uses the formal empirical variogram API, while theoretical family fitting and ranking remain separate auditable operations.}
\examples{
d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=c(4.1,5.2,5.8,7.3,5.0,6.4,6.9,8.2,4.6,5.5,6.7,7.4))
x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
des <- afs_design(x,"rcbd",block="block",treatment="trt")
m <- afs_fit_classical(y ~ block + trt,x,des)
suppressWarnings(afs_spatial_signal(m,tests=c("moran","trend"),permutations=19,seed=1))
}
