\name{afs_rank_stability}
\alias{afs_rank_stability}
\title{Compare Treatment or Genotype Rank Stability}
\usage{
afs_rank_stability(
  ...,
  term = "genotype",
  reference = NULL,
  metrics = c("spearman", "kendall", "top_k_overlap", "rank_change"),
  k = 10,
  uncertainty = NULL
)
}
\arguments{
\item{...}{Two or more fitted models or \code{afs_genetic} objects.}
\item{term}{Genotype/treatment role for fitted models.}
\item{reference}{Optional reference candidate name.}
\item{metrics}{Rank-stability summaries.}
\item{k}{Top-k set size.}
\item{uncertainty}{Optional externally generated uncertainty metadata.}
}
\value{An S3 \code{afs_rank_stability} object with pairwise metrics and aligned ranks.}
\description{Aligns common support, uses average ranks for ties, and distinguishes correlation, top-k overlap, and mean absolute rank displacement.}
\examples{
g1 <- structure(list(estimates=tibble::tibble(level=letters[1:4],estimate=c(4,3,2,1))),class="afs_genetic")
g2 <- structure(list(estimates=tibble::tibble(level=letters[1:4],estimate=c(4,2,3,1))),class="afs_genetic")
afs_rank_stability(a=g1,b=g2,k=2)
afs_rank_stability(a=g1,b=g2,metrics=c("spearman","rank_change"))
afs_rank_stability(a=g1,b=g2,reference="a",k=3)
}
