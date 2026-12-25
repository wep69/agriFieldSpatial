\name{afs_neighbor_map}
\alias{afs_neighbor_map}
\title{Inspect field-neighborhood geometry}
\usage{
afs_neighbor_map(x, neighbors = c("rook", "queen", "distance", "k"),
  distance = NULL, k = NULL, plot_id = NULL, return_graph = TRUE, ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{AfsField}.}
\item{neighbors}{Neighborhood rule.}
\item{distance}{Positive radius for distance neighbors.}
\item{k}{Positive nearest-neighbor count.}
\item{plot_id}{Optional focal plot identifier.}
\item{return_graph}{Return the graph bundle rather than only the plot.}
\item{...}{Optional \code{title}.}
}
\value{An \code{afs_neighbor_map} containing a ggplot, sparse adjacency matrix, edge table, and node data, or only the ggplot.}
\description{Builds a symmetric physical adjacency graph for exploratory diagnostics. No spatial covariance parameter is estimated.}
\examples{
d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
x <- afs_data(d,"y","plot",row="row",col="col")
afs_neighbor_map(x,"rook")
}
