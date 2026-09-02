\name{afs_design}
\alias{afs_design}
\title{Encode experimental design semantics}
\description{Encodes the experimental unit, randomization roles, and conservative design label.}
\usage{afs_design(x, type = c("auto", "crd", "rcbd", "row_column", "alpha_lattice",
  "augmented", "p_rep", "custom"), experimental_unit = "plot_id", block = NULL,
  replicate = NULL, treatment = NULL, genotype = NULL, check = NULL, fixed = NULL,
  random = NULL, strata = NULL, metadata = list(), strict = TRUE)}
\arguments{
  \item{x}{Canonical afs_data object.}
  \item{type}{Declared design type; auto recognition is conservative.}
  \item{experimental_unit}{Column identifying the persistent experimental unit.}
  \item{block,replicate,treatment,genotype,check}{Optional design-role columns.}
  \item{fixed,random}{Role or column names declared fixed or random.}
  \item{strata}{Optional custom randomization strata.}
  \item{metadata}{Additional design metadata.}
  \item{strict}{Logical design-consistency policy.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
