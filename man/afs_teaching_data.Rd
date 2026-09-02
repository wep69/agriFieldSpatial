\name{afs_teaching_data}
\alias{afs_wheat_grid}
\alias{afs_maize_rcbd}
\alias{afs_soy_augmented}
\alias{afs_cotton_anisotropy}
\alias{afs_horticulture_irregular}
\alias{afs_no_spatial_signal}
\alias{afs_ar1xar1_truth}
\alias{afs_matern_truth}
\alias{afs_influence_case}
\alias{afs_design_history}
\title{Frozen simulated agricultural field-trial teaching and validation datasets}
\description{Deterministic simulated datasets used in examples, software tests, numerical validation, and design-decision demonstrations. They are teaching/validation data and are not field evidence. Exact seeds and SHA-256 hashes are recorded in \code{inst/validation/TEACHING_DATA_MANIFEST_1.0.0.csv}.}
\usage{
data(afs_wheat_grid)
data(afs_maize_rcbd)
data(afs_soy_augmented)
data(afs_cotton_anisotropy)
data(afs_horticulture_irregular)
data(afs_no_spatial_signal)
data(afs_ar1xar1_truth)
data(afs_matern_truth)
data(afs_influence_case)
data(afs_design_history)
}
\format{\itemize{
\item \code{afs_wheat_grid}: 216 plots on a 12 by 18 regular breeding grid.
\item \code{afs_maize_rcbd}: 20 plots in four RCBD blocks.
\item \code{afs_soy_augmented}: 36 augmented/check plots with two intentionally missing responses.
\item \code{afs_cotton_anisotropy}: 140 plots with known geometric anisotropy and retained spatial/noise truth.
\item \code{afs_horticulture_irregular}: 80 irregularly spaced plot centers with continuous-space spatial truth.
\item \code{afs_no_spatial_signal}: 96 plots with treatment/block effects and iid residual noise but no spatial process.
\item \code{afs_ar1xar1_truth}: 120 plots with known separable row-by-column correlation parameters.
\item \code{afs_matern_truth}: 100 irregular locations with known Matern-3/2 covariance parameters.
\item \code{afs_influence_case}: 144 plots containing a legitimate spatial patch plus one frozen artificial measurement anomaly.
\item \code{afs_design_history}: 60 weighted spatial-uncertainty draws representing previous-trial information for future-design evaluation.
}}
\source{Simulated by the package development workflow with frozen seeds.}
\keyword{datasets}
