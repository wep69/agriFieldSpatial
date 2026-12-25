\name{afs_anisotropy}
\alias{afs_anisotropy}
\title{Geometric anisotropy screening and candidate comparison}
\usage{
afs_anisotropy(x, method = c("directional", "likelihood", "cv"),
  angles = seq(0, 165, 15), ratios = c(1, 1.5, 2, 3, 4),
  model = NULL, backend = "auto", seed = NULL, ...)
}
\arguments{
\item{x}{An \code{afs_variogram}, \code{afs_model}, or \code{afs_data}.}
\item{method}{Directional screening, likelihood comparison, or internal residual-GP CV comparison.}
\item{angles,ratios}{Candidate geometric anisotropy settings.}
\item{model}{Optional covariance family or \code{AfsVariogramSpec}.}
\item{backend}{Validated 0.3.0 route.}
\item{seed}{Optional reproducibility seed retained in metadata.}
\item{...}{Reserved.}
}
\value{An S3 \code{afs_anisotropy} object plus an updated S7 \code{AfsVariogramSpec}.}
\description{Estimates or compares geometric anisotropy without assuming that anisotropy must be present. Isotropy is always retained as a candidate.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
dv <- afs_variogram_directional(m, alpha = c(0, 45, 90, 135))
afs_anisotropy(dv)
## Likelihood route over an angle/ratio grid is heavy (~40 s even for a
## 2x2 grid on this data): declared opt-in, otherwise this SKIP is printed.
if (identical(Sys.getenv("AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES"), "true")) {
  afs_anisotropy(afs_variogram(m, n_lags = 8), method = "likelihood",
                 angles = c(0, 90), ratios = c(1, 2))
} else {
  cat("SKIP (declared): likelihood anisotropy grid not run; set",
      "AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true to run it.\n")
}
}
