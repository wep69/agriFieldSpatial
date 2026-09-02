\name{afs_report}
\alias{afs_report}
\title{Generate a reproducible scientific report without recomputing estimates}
\usage{
afs_report(
  x,
  file = NULL,
  format = c("md", "html", "docx"),
  sections = "recommended",
  include_code = TRUE,
  include_routing = TRUE,
  include_session = TRUE,
  ...
)
}
\arguments{
\item{x}{Supported workflow/model/comparison/design-evaluation object.}
\item{file}{Output path.}
\item{format}{Markdown, HTML or DOCX.}
\item{sections}{Recommended or explicit sections.}
\item{include_code}{Include reproducibility metadata.}
\item{include_routing}{Include routing log.}
\item{include_session}{Include session information.}
\item{...}{Title/rendering controls.}
}
\value{Invisibly, an S3 \code{afs_report_manifest}.}
\description{Extracts authoritative numerical objects and provenance. Heavy analyses are never rerun merely to render documentation.}
\examples{
ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.9)),metrics="power",paired_truth=TRUE,n_sim=10,routing_log=tibble::tibble(step="demo")),class="afs_design_evaluation")
afs_report(ev,file=tempfile(fileext=".md"),format="md")
afs_report(ev,file=tempfile(fileext=".md"),include_routing=TRUE)
\dontrun{afs_report(ev,file="future_design.docx",format="docx")}
}
