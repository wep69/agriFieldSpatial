\name{afs_compare}
\alias{afs_compare}
\title{Compare Design-Aware Model Portfolios}
\usage{
afs_compare(
  ...,
  baseline = NULL,
  criteria = c("aicc", "bic", "cv", "residual_spatial", "sed", "pev"),
  mode = c("scientific", "pareto", "user_weighted"),
  weights = NULL,
  refit_ml = FALSE,
  bootstrap = NULL
)
}
\arguments{
\item{...}{Two or more fitted \code{afs_model} objects, preferably named.}
\item{baseline}{Optional candidate name or model used as scientific reference.}
\item{criteria}{Evidence columns requested for the scorecard.}
\item{mode}{Scientific/Pareto comparison or explicit weighted ranking.}
\item{weights}{Named non-negative weights for weighted mode.}
\item{refit_ml}{Logical safeguard. Cross-backend automatic ML refitting is not performed in 0.6.0.}
\item{bootstrap}{Optional externally generated uncertainty metadata.}
}
\value{An S3 \code{afs_comparison} object with scorecard, usable criteria, Pareto/equivalent set, and routing log.}
\description{Compares already fitted design-aware models without reducing model selection to a smallest-information-criterion rule. Unsupported or partially available criteria remain visible but cannot bias the automatic decision; a requested criterion that is non-finite for any candidate is excluded from selection with an explicit warning naming it. lme4 (S4) candidates are supported.}
\examples{
data(afs_wheat_grid)
x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,d,engine="native")
## REML geostat vs ML classical: likelihood criteria are set to NA, never compared.
afs_compare(classical=m0,geostat=m1,criteria=c("aicc","residual_variance","sed"))
m1ml <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,d,engine="native",method="ml")
afs_compare(classical=m0,geostat=m1ml,criteria=c("aicc","bic","residual_variance","sed"))
}
