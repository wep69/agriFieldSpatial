\name{afs_design_recommend}
\alias{afs_design_recommend}
\title{Recommend future designs transparently}
\usage{
afs_design_recommend(
  x,
  rule = c("pareto", "minimax", "weighted"),
  weights = NULL,
  constraints = list(),
  practical_tolerance = NULL,
  ...
)
}
\arguments{
\item{x}{An \code{afs_design_evaluation}.}
\item{rule}{Pareto, minimax or weighted utility.}
\item{weights}{Explicit named weights required for weighted utility.}
\item{constraints}{Feasibility constraints.}
\item{practical_tolerance}{Named tolerances for retaining near-equivalent alternatives.}
\item{...}{Optional metric directions/targets.}
}
\value{An S3 \code{afs_design_recommendation}.}
\description{Applies constraints before decision rules and never hides user-supplied value judgments.}
\examples{
ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B","C"),power=c(.82,.86,.80),sed=c(.42,.47,.55),failure_rate=c(.01,.02,.01)),metrics=c("power","sed","failure_rate")),class="afs_design_evaluation")
afs_design_recommend(ev,"pareto")
afs_design_recommend(ev,"minimax")
afs_design_recommend(ev,"weighted",weights=c(power=.6,sed=.3,failure_rate=.1))
}
