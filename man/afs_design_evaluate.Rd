\name{afs_design_evaluate}
\alias{afs_design_evaluate}
\title{Evaluate future designs across spatial uncertainty}
\usage{
afs_design_evaluate(
  candidates,
  spatial_uncertainty,
  analysis = "recommended",
  metrics = c("power", "pev", "sed", "coverage", "rank_accuracy"),
  n_sim = 1000,
  seed = NULL,
  paired_truth = TRUE,
  parallel = FALSE,
  ...
)
}
\arguments{
\item{candidates}{An \code{afs_design_candidates}.}
\item{spatial_uncertainty}{Explicit plausible truth states.}
\item{analysis}{Analysis rule.}
\item{metrics}{Operating-characteristic metrics.}
\item{n_sim}{Number of paired truth states.}
\item{seed}{Seed.}
\item{paired_truth}{Use common truth IDs across designs.}
\item{parallel}{Optional parallel evaluation.}
\item{...}{Passed to \code{afs_power()}, including \code{target} and \code{effect}.}
}
\value{An S3 \code{afs_design_evaluation}.}
\description{Compares candidates under a common uncertainty distribution and keeps candidate-specific failures in the result.}
\examples{
f <- AfsField(field_id="f",row=rep(1:6,each=6),col=rep(1:6,6),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
cs <- afs_design_candidates(f,c("A","B"),designs=c("rcbd","row_column"),constraints=list(reps=3),n_candidates=4,seed=1)
t <- list(list(intercept=5,treatment_effects=c(A=0,B=.8),response=list(family="gaussian",sd=.5)))
afs_design_evaluate(cs,t,metrics=c("power","failure_rate"),n_sim=10,seed=2,target="test",effect=c("A","B"))
afs_design_evaluate(cs,t,metrics=c("rank_accuracy","failure_rate"),n_sim=10,seed=3,target="selection",effect=list(top_k=1))
afs_design_evaluate(cs,t,metrics=c("coverage","rmse"),n_sim=10,seed=4,target="prediction")
}
