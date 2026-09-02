\name{afs_simulate}
\alias{afs_simulate}
\title{Simulate complete agricultural field experiments}
\usage{
afs_simulate(
  design,
  truth,
  spatial = NULL,
  genetic = NULL,
  response = list(family = "gaussian"),
  n = 1,
  seed = NULL,
  backend = "auto",
  return_truth = TRUE,
  ...
)
}
\arguments{
\item{design}{An \code{AfsDesign}.}
\item{truth}{Named list containing explicit treatment/genotype and intercept truth.}
\item{spatial}{Optional spatial specification or \code{afs_simulation}.}
\item{genetic}{Optional named genotype effects or variance specification.}
\item{response}{Response family and observation parameters.}
\item{n}{Number of experiments.}
\item{seed}{Reproducibility seed.}
\item{backend}{Simulation orchestration preference.}
\item{return_truth}{Retain latent truth components.}
\item{...}{Reserved documented extensions.}
}
\value{An S3 \code{afs_simulation} object.}
\description{Combines experimental design, genetic/treatment truth, spatial variation and response sampling without hiding latent components.}
\examples{
d <- afs_simulate_design("rcbd", c("A","B"), reps = 3, seed = 1)
afs_simulate(d, list(intercept=5,treatment_effects=c(A=0,B=1)), seed=2)
afs_simulate(d, list(intercept=0,treatment_effects=c(A=0,B=.2)), response=list(family="binomial",size=1), seed=3)
afs_simulate(d, list(intercept=5,treatment_effects=c(A=0,B=1)), spatial=list(model="exponential",variance=.3,range=2), seed=4)
}
