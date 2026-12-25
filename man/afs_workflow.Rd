\name{afs_workflow}
\alias{afs_workflow}
\title{Run the integrated design-aware spatial field-trial workflow}
\usage{
afs_workflow(
  data,
  response,
  design = NULL,
  field = NULL,
  genotype = NULL,
  genotype_role = c("fixed", "random"),
  spatial = c("auto", "none", "recommended", "full"),
  variogram = c("auto", "none"),
  uncertainty = c("none", "bootstrap", "bayes"),
  compare = TRUE,
  seed = NULL,
  strict = TRUE,
  ...
)
}
\arguments{
\item{data}{Raw data or \code{afs_data}.}
\item{response}{Response column.}
\item{design}{Optional \code{AfsDesign}.}
\item{field}{Optional \code{AfsField}.}
\item{genotype}{Optional genotype column.}
\item{genotype_role}{Fixed or random genotype policy.}
\item{spatial}{Spatial routing policy.}
\item{variogram}{Variogram routing policy.}
\item{uncertainty}{No uncertainty, bootstrap, or Bayes.}
\item{compare}{Compare admissible candidates.}
\item{seed}{Seed.}
\item{strict}{Stop rather than silently changing scientific meaning.}
\item{...}{Raw-data role and backend controls.}
}
\value{An S3 \code{afs_workflow}.}
\description{Orchestrates existing package estimators while exposing every automatic route and allowing the non-spatial baseline to remain selected.}
\examples{
data(afs_maize_rcbd)
afs_workflow(afs_maize_rcbd, "yield", spatial = "none", compare = FALSE,
             plot_id = "plot_id", row = "row", col = "col", block = "block",
             treatment = "nitrogen", seed = 1)
## Bootstrap uncertainty at a declared smoke size B = 19 (warning shown).
afs_workflow(afs_maize_rcbd, "yield", uncertainty = "bootstrap", B = 19,
             plot_id = "plot_id", row = "row", col = "col", block = "block",
             treatment = "nitrogen", seed = 3)
}
