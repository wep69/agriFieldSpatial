\name{afs_moran}
\alias{afs_moran}
\title{Moran diagnostic with explicit field neighborhoods}
\usage{
afs_moran(x, variable = NULL, model = NULL,
  weights = c("rook", "queen", "distance", "k"), permutations = 999,
  seed = NULL, alternative = "two.sided", ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{afs_model}.}
\item{variable}{Optional explicitly exploratory raw numeric variable.}
\item{model}{Optional design-aware baseline model.}
\item{weights}{Neighborhood rule.}
\item{permutations}{Non-negative permutation count.}
\item{seed}{Optional reproducibility seed.}
\item{alternative}{Two-sided, greater, or less.}
\item{...}{Passed to \code{afs_neighbor_map()}.}
}
\value{A one-row \code{afs_moran} data frame with Moran's I, reference expectation, permutation p-value, and neighborhood metadata.}
\description{Computes Moran's I on the selected target while recording the neighborhood and permutation assumptions.}
\examples{
d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=c(1,2,3,2,3,4,3,4,5))
x <- afs_data(d,"y","plot",row="row",col="col")
afs_moran(x,"y",permutations=19,seed=1)
}
