\name{afs_fit_spats}
\alias{afs_fit_spats}
\title{Fit a two-dimensional SpATS P-spline field model}
\usage{
afs_fit_spats(response, genotype, data, design = NULL,
  genotype_as = c("fixed", "random"), row = "row", col = "col",
  random = NULL, fixed = NULL, spatial = c("SAP", "PSANOVA"),
  nseg = NULL, degree = 3, nest.div = 2, control = list(), ...)
}
\arguments{
\item{response,genotype}{Response and genotype columns.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{A design object retaining randomization.}
\item{genotype_as}{Treat genotype as \code{"fixed"} or \code{"random"}; consistency with \code{AfsDesign} is checked.}
\item{row,col}{Numeric field coordinates; column is supplied as the first SpATS spatial coordinate and row as the second.}
\item{random,fixed}{Optional additional right-hand SpATS model formulas.}
\item{spatial}{SAP or PSANOVA spatial representation.}
\item{nseg,degree,nest.div}{Spline segmentation, B-spline degree, and nested-basis divisor.}
\item{control}{Arguments used to construct \code{SpATS::controlSpATS()}.}
\item{...}{Additional arguments passed to \code{SpATS::SpATS()}.}
}
\value{An S3 \code{afs_model} wrapping the SpATS fit and retaining spatial-basis metadata.}
\description{Fits a smooth two-dimensional field surface jointly with genotype and declared design effects.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
desf <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                   fixed = c("block", "genotype"))
m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), d, desf)
if (requireNamespace("SpATS", quietly = TRUE)) {
  spats_model <- afs_fit_spats("yield", "genotype", d, des,
                               genotype_as = "fixed", spatial = "PSANOVA",
                               nseg = c(4, 6))
  spats_model
  afs_spatial_trend(spats_model)
} else {
  cat("SKIP (declared): optional backend 'SpATS' is not installed.\n")
}
}
