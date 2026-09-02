\name{afs_blue}
\alias{afs_blue}
\alias{afs_blup}
\alias{afs_pev}
\alias{afs_sed}
\alias{afs_heritability}
\title{BLUE, BLUP, Prediction-Error Variance, SED, and Named Heritability}
\usage{
afs_blue(
  model,
  term = "genotype",
  vcov = TRUE,
  interval = TRUE,
  level = 0.95,
  transform = NULL,
  ...
)

afs_blup(
  model,
  term = "genotype",
  include_fixed = TRUE,
  interval = FALSE,
  level = 0.95,
  reliability = TRUE,
  ...
)

afs_pev(
  model,
  term = "genotype",
  type = c("marginal", "conditional"),
  ...
)

afs_sed(
  model,
  term = "genotype",
  pairs = NULL,
  summary = c("matrix", "mean", "median", "quantiles"),
  ...
)

afs_heritability(
  model,
  term = "genotype",
  method = c("auto", "cullis", "spats_generalized", "entry_mean", "reliability"),
  confidence = FALSE,
  uncertainty = NULL,
  ...
)
}
\arguments{
\item{model}{Fitted \code{afs_model}.}
\item{term}{Declared genotype/treatment role or grouping column.}
\item{vcov}{Return adjusted-estimand covariance where supported.}
\item{interval}{Return uncertainty intervals where supported.}
\item{level}{Interval confidence level.}
\item{transform}{Optional transformation function for BLUE estimates.}
\item{include_fixed}{Add a defensible fixed intercept/mean to random deviations.}
\item{reliability}{Attach reliability when PEV and genetic variance are available.}
\item{type}{Marginal full-MME or backend conditional PEV.}
\item{pairs}{Optional two-column data frame of levels for selected SED values.}
\item{summary}{SED return form.}
\item{method}{Named heritability/reliability definition.}
\item{confidence}{Request uncertainty only when externally supplied in 0.6.0.}
\item{uncertainty}{Optional externally generated uncertainty metadata.}
\item{...}{Reserved backend arguments.}
}
\value{\code{afs_blue()}, \code{afs_blup()}, and \code{afs_heritability()} return S3 \code{afs_genetic} objects. \code{afs_pev()} returns a tibble. \code{afs_sed()} returns a matrix, scalar, or tibble according to \code{summary}.}
\description{Provides capability-gated adjusted fixed estimands and random predictions. PEV is never replaced by genetic variance, and pairwise SED requires a full covariance matrix. Heritability is always labeled by definition.}
\examples{
\dontrun{
blue <- afs_blue(fixed_model,"genotype")
blup <- afs_blup(random_model,"genotype")
pev <- afs_pev(random_model,"genotype",type="marginal")
sed <- afs_sed(random_model,"genotype",summary="mean")
h2 <- afs_heritability(random_model,"genotype",method="cullis")
afs_heritability(random_model,"genotype",method="reliability")
afs_heritability(spats_random,"genotype",method="spats_generalized")
}
}
