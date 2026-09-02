\name{afs_effective_dimension}
\alias{afs_effective_dimension}
\title{Extract SpATS effective-dimension summaries}
\usage{afs_effective_dimension(model, component = NULL, standardized = TRUE)}
\arguments{
\item{model}{SpATS-backed \code{afs_model}.}
\item{component}{Optional component filter.}
\item{standardized}{Add effective/nominal dimension ratio where defined.}
}
\value{A tidy table containing backend-reported effective and nominal dimensions.}
\description{Returns SpATS complexity summaries directly; it does not manufacture an effective-dimension surrogate for other engines.}
\examples{
\dontrun{afs_effective_dimension(spats_model)}
\dontrun{afs_effective_dimension(spats_model,component="f(col,row)")}
\dontrun{afs_effective_dimension(spats_model,standardized=FALSE)}
}
