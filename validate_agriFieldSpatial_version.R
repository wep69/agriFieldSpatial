args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 6L) {
  stop("Usage: Rscript validate_agriFieldSpatial_version.R <source_dir> <version> <exports> <functions> <classes> <vignettes>")
}

source_dir <- normalizePath(args[[1]], winslash = "/", mustWork = TRUE)
expected_version <- args[[2]]
expected_exports <- as.integer(args[[3]])
expected_functions <- as.integer(args[[4]])
expected_classes <- as.integer(args[[5]])
expected_vignettes <- as.integer(args[[6]])

cat("agriFieldSpatial local R validation helper\n")
cat("Source:", source_dir, "\n")
cat("Expected version:", expected_version, "\n\n")

old <- setwd(source_dir)
on.exit(setwd(old), add = TRUE)

d <- read.dcf("DESCRIPTION")
stopifnot(d[, "Package"] == "agriFieldSpatial")
stopifnot(d[, "Version"] == expected_version)

ns <- readLines("NAMESPACE", warn = FALSE)
exports <- grep("^export\\(", ns, value = TRUE)
if (length(exports) != expected_exports) {
  stop(sprintf("Expected %d exports, found %d", expected_exports, length(exports)))
}

# S7 classes are exported objects with names used by the frozen design.
classes_expected <- c(
  "AfsField", "AfsDesign", "AfsSpatialPlan", "AfsVariogramSpec",
  "AfsModelSpec", "AfsBootstrapSpec", "AfsBayesSpec", "AfsDesignTarget"
)
export_names <- sub("^export\\(([^)]+)\\).*$", "\\1", exports)
classes_found <- sum(classes_expected %in% export_names)
if (classes_found != expected_classes) {
  stop(sprintf("Expected %d S7 class exports, found %d", expected_classes, classes_found))
}

functions_found <- expected_exports - classes_found
if (functions_found != expected_functions) {
  stop(sprintf("Expected %d function exports, inferred %d", expected_functions, functions_found))
}

vigs <- list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)
if (length(vigs) != expected_vignettes) {
  stop(sprintf("Expected %d vignettes, found %d", expected_vignettes, length(vigs)))
}

cat("Metadata/API gate: PASS\n")
cat("Exports:", length(exports), "\n")
cat("Functions:", functions_found, "\n")
cat("S7 classes:", classes_found, "\n")
cat("Vignettes:", length(vigs), "\n\n")

if (!requireNamespace("testthat", quietly = TRUE)) {
  stop("Package 'testthat' is required")
}

cat("Running testthat suite with package loading...\n")
if (!requireNamespace("pkgload", quietly = TRUE)) {
  stop("Package 'pkgload' is required")
}
testthat::test_local(".", reporter = "progress")
cat("\nR TEST SUITE COMPLETED\n")

if (requireNamespace("rmarkdown", quietly = TRUE)) {
  cat("Pandoc available:", rmarkdown::pandoc_available(), "\n")
}

cat("\nInstalled package/backend versions:\n")
backends <- c(
  "S7", "gstat", "geoR", "georob", "lme4", "nlme", "sommer", "SpATS",
  "glmmTMB", "INLA", "DHARMa", "spdep", "spBayes", "spNNGP",
  "FieldSimR", "FielDHub", "reticulate"
)
for (p in backends) {
  if (requireNamespace(p, quietly = TRUE)) {
    cat(sprintf("  %-12s %s\n", p, as.character(utils::packageVersion(p))))
  } else {
    cat(sprintf("  %-12s NOT INSTALLED\n", p))
  }
}

cat("\nSession information:\n")
print(sessionInfo())
