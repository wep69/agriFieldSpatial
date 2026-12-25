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
\item{x}{Supported result object: workflow, comparison, model, design evaluation/recommendation, bootstrap, Bayes, kriging, genetic, power, variogram, variogram fit, or precision object.}
\item{file}{Output path.}
\item{format}{Markdown, HTML or DOCX.}
\item{sections}{\code{"recommended"} or explicit section names (summary, table, figure, provenance, routing, reproducibility, session, boundary, plus class-specific sections). Unknown sections are an error; requested sections are honoured exactly.}
\item{include_code}{Include the stored/supplied call (via \code{...$call}) and provenance metadata; a missing call is declared, never invented.}
\item{include_routing}{Include routing log.}
\item{include_session}{Include session information.}
\item{...}{Optional \code{title}, \code{call}, and \code{digits}.}
}
\value{Invisibly, an S3 \code{afs_report_manifest}.}
\description{Extracts authoritative numerical objects and provenance with real Markdown tables and an embedded PNG figure (alternative text included) when the object carries plottable data. Teaching/simulation-data provenance is warned about for any derived class. Heavy analyses are never rerun merely to render documentation.}
\examples{
ev <- structure(list(
  summary = tibble::tibble(candidate_id = c("A", "B"), power = c(.8, .85),
    power_mcse = c(.03, .03), n_attempted = c(100L, 100L),
    n_success = c(99L, 100L)),
  metrics = "power", paired_truth = TRUE, n_sim = 100,
  routing_log = tibble::tibble(step = "demo")),
  class = "afs_design_evaluation")
afs_report(ev, file = tempfile(fileext = ".md"), format = "md")
## docx rendering needs pandoc: run when available, else declared SKIP.
if (requireNamespace("rmarkdown", quietly = TRUE) &&
    rmarkdown::pandoc_available()) {
  afs_report(ev, file = tempfile(fileext = ".docx"), format = "docx")
} else {
  cat("SKIP (declared): pandoc not available for the docx report.\n")
}
}
