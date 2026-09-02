\name{afs_baseline_models}
\alias{afs_fit_classical}
\alias{afs_fit_mixed}
\alias{afs_fit_baseline}
\title{Fit design-aware non-spatial baseline models}
\usage{
afs_fit_classical(formula, data, design = NULL, error = NULL,
  contrasts = NULL, na.action = stats::na.exclude, ...)

afs_fit_mixed(formula, random = NULL, data, design = NULL,
  engine = c("auto", "lme4", "nlme", "sommer"), REML = TRUE,
  control = list(), ...)

afs_fit_baseline(data, design, formula = NULL,
  genotype = c("auto", "fixed", "random"), engine = "auto",
  REML = TRUE, ...)
}
\arguments{
\item{formula}{Fixed-effects formula.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{An \code{AfsDesign}.}
\item{error}{Optional classical error-stratum expression.}
\item{contrasts}{Optional base-R contrasts.}
\item{na.action}{Missing-data action.}
\item{random}{Random-effects formula or grouping-column name.}
\item{engine}{Baseline fitting backend.}
\item{REML}{Use restricted maximum likelihood where supported.}
\item{control}{Backend control list.}
\item{genotype}{Fixed/random genotype policy for the automatic baseline.}
\item{...}{Additional backend arguments.}
}
\value{An S3 \code{afs_model} preserving the backend fit, canonical data, design, stable plot IDs, formulas, residual adapter metadata, and auditable routing information.}
\description{Fits the non-spatial experimental-design baseline against which later spatial candidates must be compared. No spatial term is inserted by these functions.}
\examples{
d <- data.frame(plot=1:12,block=rep(1:3,each=4),row=rep(1:3,each=4),col=rep(1:4,3),trt=rep(letters[1:4],3),y=1:12)
x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
afs_fit_classical(y ~ block + trt,x,des)
afs_fit_baseline(x,des)
}
