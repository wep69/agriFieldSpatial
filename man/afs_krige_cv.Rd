\name{afs_krige_cv}
\alias{afs_krige_cv}
\title{Cross-validate kriging predictions}
\usage{
afs_krige_cv(x, model, folds = c("loo", "kfold", "spatial_block"),
  k = 5, block = NULL, seed = NULL,
  metrics = c("rmse", "mae", "bias", "mspe", "coverage", "std_error", "bias_z"),
  backend = "auto", ...)
}
\arguments{
\item{x}{Canonical data or baseline model.}
\item{model}{Fitted kriging-admissible variogram.}
\item{folds}{Leave-one-out, random k-fold, or spatial-block strategy.}
\item{k}{Number of folds.}
\item{block}{Optional explicit fold labels.}
\item{seed}{Seed retained for reproducibility.}
\item{metrics}{Requested predictive metrics.}
\item{backend}{Native or optional gstat route.}
\item{...}{Reserved.}
}
\value{An S3 \code{afs_kriging_cv} with held-out predictions, fold assignment, standardized residuals, metrics, and routing metadata.}
\description{Evaluates predictive performance on held-out locations. Covariance parameters are held fixed in the 0.4.0 reference implementation and this policy is recorded explicitly.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
m <- afs_fit_classical(yield~block+genotype,d)
vf <- afs_variogram_fit(afs_variogram(m),family="exponential",backend="native")
afs_krige_cv(m,vf,folds="loo",backend="native")
afs_krige_cv(m,vf,folds="kfold",k=5,seed=260831,backend="native")
afs_krige_cv(m,vf,folds="spatial_block",k=4,seed=260831,backend="native")
}
