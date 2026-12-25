\name{afs_calibration}
\alias{afs_calibration}
\title{Known-truth calibration of bootstrap and HDI/credible intervals}
\usage{
afs_calibration(n_sim = 100, B = 199, level = 0.95, seed = NULL,
  truth, prior, contrast = NULL, threshold = 0, top_k = 1)
}
\arguments{
\item{n_sim}{Number of simulated experiments (declared; every MCSE scales with it). Small values are smoke tests.}
\item{B}{Bootstrap replicates per simulated experiment.}
\item{level}{Nominal interval level.}
\item{seed}{Reproducible seed.}
\item{truth}{List with named \code{genotype_effects} (required), and optional \code{n_block} (4), \code{intercept} (10), \code{block_effects}, \code{sd_noise} (1), \code{sd_spatial} (0), \code{rho_row}/\code{rho_col} (0.6/0.6).}
\item{prior}{Explicit Normal prior for the contrast, \code{list(mean = , sd = )} (required; never defaulted).}
\item{contrast}{Two genotype labels; estimand is second minus first. Default: last minus first declared effect.}
\item{threshold}{Threshold for the posterior exceedance probability / Brier score (declared in the output).}
\item{top_k}{Selection set size for rank/top-k calibration.}
}
\value{S3 \code{afs_calibration} with \code{summary} (metric, estimate, MCSE, nominal, n_sim, n_success, denominator, under-coverage flag, definition), per-replicate ledger, failures, truth, prior and declarations.}
\description{
Simulates RCBD field experiments with known genotype effects (genotypes randomised within block, optional separable AR1xAR1 spatial field plus iid noise) and measures against the known truth: coverage/width of the package parametric-bootstrap percentile interval and of the posterior HDI/equal-tail credible interval for a declared contrast (conjugate Normal-Normal posterior from the BLUE contrast and plug-in SE under the explicit prior; labelled as that approximation, not a full spatial Bayes fit), contrast bias/RMSE, Brier score of the exceedance probability, top-k accuracy, mean bootstrap \code{frequency_top_k} of truly-top-k vs other genotypes (a frequency, never a posterior probability), and Spearman rank correlation. Failures stay in the attempted denominator. Coverage significantly below nominal warns (\code{AFS_W_CALIBRATION_UNDERCOVERAGE}) and is flagged, never hidden; with \code{sd_spatial > 0} the classical analysis is misspecified by design, so under-coverage measures the cost of ignoring spatial correlation.
}
\examples{
afs_calibration(n_sim = 8, B = 39, seed = 11,
                truth = list(genotype_effects = c(A = 0, B = 0.4, C = 0.8, D = 1.2)),
                prior = list(mean = 0, sd = 5))
}
