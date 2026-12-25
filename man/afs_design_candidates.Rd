\name{afs_design_candidates}
\alias{afs_design_candidates}
\title{Generate feasible future-design candidates}
\usage{
afs_design_candidates(
  field,
  treatments,
  designs = c("rcbd", "row_column", "alpha_lattice", "p_rep"),
  constraints = list(),
  n_candidates = 20,
  seed = NULL,
  backend = "auto",
  ...
)
}
\arguments{
\item{field}{A future \code{AfsField}.}
\item{treatments}{Treatment/genotype labels.}
\item{designs}{Candidate design families.}
\item{constraints}{Logistical/design constraints.}
\item{n_candidates}{Total candidate layouts requested.}
\item{seed}{Seed.}
\item{backend}{Generator route.}
\item{...}{Passed to candidate generation.}
}
\value{An S3 \code{afs_design_candidates}.}
\description{Generates multiple candidate randomizations and preserves rejected designs and reasons.}
\examples{
f <- AfsField(field_id = "f", row = rep(1:6, each = 6), col = rep(1:6, 6),
              x = NULL, y = NULL, plot_width = NULL, plot_length = NULL,
              coordinate_units = NULL, orientation = NULL, crs = NULL,
              missing_cells = data.frame(), metadata = list())
afs_design_candidates(f, c("A", "B", "C"), designs = "rcbd",
                      constraints = list(reps = 3), n_candidates = 3, seed = 1)
## Alpha-lattice generation is routed to optional FielDHub.
if (requireNamespace("FielDHub", quietly = TRUE)) {
  ## Incomplete-block size k is explicit (never guessed).
  afs_design_candidates(f, paste0("G", 1:12), designs = "alpha_lattice",
                        constraints = list(reps = 2), n_candidates = 2,
                        backend = "FielDHub", seed = 3, k = 3)
} else {
  cat("SKIP (declared): optional backend 'FielDHub' is not installed.\n")
}
}
