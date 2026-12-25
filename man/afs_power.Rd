\name{afs_power}
\alias{afs_power}
\title{Estimate design-aware spatial operating characteristics}
\usage{
afs_power(
  design,
  truth,
  analysis = "recommended",
  effect = NULL,
  n_sim = 1000,
  alpha = 0.05,
  target = c("test", "selection", "prediction"),
  seed = NULL,
  parallel = FALSE,
  ...
)
}
\arguments{
\item{design}{Candidate \code{AfsDesign}.}
\item{truth}{Explicit truth state(s).}
\item{analysis}{Built-in analysis label or user function.}
\item{effect}{Declared test or selection target.}
\item{n_sim}{Simulation count.}
\item{alpha}{Test level; for prediction coverage the interval level is 1 - alpha.}
\item{target}{Test, selection or prediction operating characteristic.}
\item{seed}{Seed.}
\item{parallel}{Use optional reproducible future execution.}
\item{...}{Reserved controls.}
}
\value{An S3 \code{afs_power}.}
\description{Reports operating characteristics, Monte Carlo uncertainty and all failed simulation/refit attempts. Failures remain in the attempted denominator for power, coverage and selection alike; conditional-on-success rows are labelled.}
\examples{
d <- afs_simulate_design("rcbd",c("A","B"),reps=4,seed=1)
t <- list(intercept=10,treatment_effects=c(A=0,B=.8),response=list(family="gaussian",sd=1))
afs_power(d,t,effect=c("A","B"),n_sim=20,target="test",seed=2)
afs_power(d,t,effect=list(top_k=1),n_sim=20,target="selection",seed=3)
afs_power(d,t,n_sim=20,target="prediction",seed=4)
}
