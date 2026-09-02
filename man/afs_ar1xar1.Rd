\name{afs_ar1xar1}
\alias{afs_ar1xar1}
\title{Specify separable AR1 by AR1 field covariance}
\usage{
afs_ar1xar1(row = "row", col = "col", rho_row = NULL, rho_col = NULL,
  estimate = c("both", "row", "col", "none"), nugget = TRUE,
  backend = c("auto", "native_profile", "sommer_profile", "INLA", "asreml"))
}
\arguments{
\item{row,col}{Ordered lattice coordinate roles.}
\item{rho_row,rho_col}{Starting or fixed AR1 correlations, strictly inside (-1,1).}
\item{estimate}{Correlation parameters to estimate.}
\item{nugget}{Estimate an independent residual component.}
\item{backend}{Declared computational route.}
}
\value{An S7 \code{AfsModelSpec} with an auditable separable residual-covariance contract.}
\description{Defines the row-by-column covariance specification separately from model fitting.}
\examples{
afs_ar1xar1()
afs_ar1xar1(rho_row=.5,rho_col=.2,estimate="none")
afs_ar1xar1(row="field_row",col="field_col",estimate="both",nugget=TRUE)
}
