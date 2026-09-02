\name{afs_precision_gain}
\alias{afs_precision_gain}
\title{Quantify Design-Aware Gain in Precision}
\usage{
afs_precision_gain(
  model,
  reference,
  metrics = c("sed", "pev", "cv_rmse", "interval_width", "heritability",
    "residual_variance"),
  by = NULL,
  uncertainty = NULL,
  ...
)
}
\arguments{
\item{model}{Candidate fitted \code{afs_model}.}
\item{reference}{Reference fitted \code{afs_model}.}
\item{metrics}{Named precision metrics to compare.}
\item{by}{Optional grouping variable reserved for aligned summaries.}
\item{uncertainty}{Optional externally generated uncertainty metadata.}
\item{...}{Reserved.}
}
\value{An S3 \code{afs_precision} object. Positive gain always means improvement according to the declared metric direction.}
\description{Reports metric-specific precision changes rather than a single ambiguous percentage.}
\examples{
data(afs_wheat_grid)
x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,d,engine="native")
afs_precision_gain(m1,m0,metrics="residual_variance")
afs_precision_gain(m1,m0,metrics=c("residual_variance","cv_rmse"))
afs_precision_gain(m1,m0,metrics="residual_variance",uncertainty=list(source="external"))
}
