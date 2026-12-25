\name{afs_fit_rowcol}
\alias{afs_fit_rowcol}
\title{Fit design-aware row and column field models}
\usage{
afs_fit_rowcol(formula, data, design = NULL, row = "row", col = "col",
  row_effect = c("random", "fixed", "none"),
  col_effect = c("random", "fixed", "none"),
  engine = c("auto", "lme4", "sommer"), ...)
}
\arguments{
\item{formula}{Fixed-effect formula for the response and declared scientific effects.}
\item{data}{Canonical \code{afs_data}.}
\item{design}{An \code{AfsDesign} preserving randomization roles.}
\item{row,col}{Lattice coordinate columns.}
\item{row_effect,col_effect}{Whether row/column are random, fixed, or omitted.}
\item{engine}{Optional \code{lme4}/\code{sommer} router.}
\item{...}{Compatible backend arguments.}
}
\value{An S3 \code{afs_model} with design, row/column structure, routing, diagnostics, and backend fit.}
\description{Adds explicit row/column effects to the declared experimental design without replacing block or treatment/genotype terms.}
\examples{
data(afs_wheat_grid)
d <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
              block = "block", genotype = "genotype")
des <- afs_design(d, "rcbd", block = "block", genotype = "genotype",
                  fixed = "genotype", random = "block")
afs_fit_rowcol(yield ~ genotype, d, des, row_effect = "random",
               col_effect = "random")
afs_fit_rowcol(yield ~ genotype, d, des, row_effect = "fixed",
               col_effect = "random")
afs_residual_map(afs_fit_rowcol(yield ~ genotype, d, des))
}
