\name{afs_simulate_design}
\alias{afs_simulate_design}
\title{Generate a candidate experimental design}
\usage{
afs_simulate_design(
  design = c("rcbd", "row_column", "alpha_lattice", "augmented", "p_rep"),
  treatments,
  field = NULL,
  blocks = NULL,
  reps = NULL,
  checks = NULL,
  seed = NULL,
  backend = c("auto", "FielDHub", "native"),
  ...
)
}
\arguments{
\item{design}{Design family.}
\item{treatments}{Treatment/genotype labels or count.}
\item{field}{Optional field capacity/geometry.}
\item{blocks,reps}{Design counts.}
\item{checks}{Optional check labels.}
\item{seed}{Randomization seed.}
\item{backend}{Native or optional FielDHub generator.}
\item{...}{Backend controls.}
}
\value{An S7 \code{AfsDesign}.}
\description{Generates a design/layout only. It never invents response values.}
\examples{
afs_simulate_design("rcbd", c("A", "B", "C"), reps = 4, seed = 1)
f <- AfsField(field_id = "f", row = rep(1:6, each = 6), col = rep(1:6, 6),
              x = NULL, y = NULL, plot_width = NULL, plot_length = NULL,
              coordinate_units = NULL, orientation = NULL, crs = NULL,
              missing_cells = data.frame(), metadata = list())
afs_simulate_design("rcbd", paste0("G", 1:6), field = f, reps = 4, seed = 2)
## Alpha-lattice generation is routed to optional FielDHub.
if (requireNamespace("FielDHub", quietly = TRUE)) {
  ## Incomplete-block size k is explicit (never guessed).
  afs_simulate_design("alpha_lattice", paste0("G", 1:80), reps = 2,
                      backend = "FielDHub", seed = 3, k = 4)
} else {
  cat("SKIP (declared): optional backend 'FielDHub' is not installed.\n")
}
}
