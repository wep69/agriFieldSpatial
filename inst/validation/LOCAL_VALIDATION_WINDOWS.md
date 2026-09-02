# agriFieldSpatial 1.0.0 — detailed local validation on Windows

This protocol validates the exact **1.0.0 Consolidated Scientific Release source snapshot**. The assembly environment does not contain R/Rscript, so source/static and independent numerical gates are supplied, but **runtime R validation is not claimed** until every required step below succeeds on the frozen snapshot.

## 1. Required software

Install a current R release compatible with `R (>= 4.3.0)` and matching Rtools. Use a clean or dedicated R library when practical.

```powershell
R --version
R CMD config CC
R CMD config CXX
python --version
```

## 2. Verify archive integrity before extraction

```powershell
Get-FileHash .\agriFieldSpatial_1.0.0_source_snapshot.zip -Algorithm SHA256
Get-FileHash .\agriFieldSpatial_1.0.0_source_snapshot.tar.gz -Algorithm SHA256
```

Compare with `agriFieldSpatial_1.0.0_SHA256SUMS.txt`. Do not modify the source before completing release validation.

## 3. Extract to a short local path

Recommended example: `D:\temp\agriFieldSpatial_1.0.0`.

## 4. Install core dependencies and development tools

```r
install.packages(c(
  "S7", "cli", "digest", "ggplot2", "Matrix", "rlang", "tibble", "vctrs",
  "testthat", "knitr", "rmarkdown", "roxygen2"
))
```

## 5. Install optional validation backends by tier

```r
install.packages(c(
  "boot", "emmeans", "desplot", "DHARMa", "FielDHub", "flextable",
  "FieldSimR", "future", "future.apply", "geoR", "georob", "gstat",
  "glmmTMB", "lme4", "mgcv", "nlme", "sf", "SpATS", "sommer",
  "spBayes", "spNNGP", "spdep", "statgenSTA", "terra"
))
```

Install INLA using the official R-INLA instructions. Python/PyMC is optional Tier 3 only; do not install it merely to pass core package validation.

## 6. Confirm frozen metadata and API

```r
d <- read.dcf("DESCRIPTION")
stopifnot(d[, "Package"] == "agriFieldSpatial")
stopifnot(d[, "Version"] == "1.0.0")

ns <- readLines("NAMESPACE")
exports <- grep("^export\\(", ns, value = TRUE)
stopifnot(length(exports) == 83L)
```

Expected: **83 exports = 75 functions + 8 S7 classes**. Compare current signatures against `inst/validation/API_SIGNATURES_1.0.0.json`; this ledger must be semantically identical to the frozen 0.9.0 public signature ledger.

## 7. Verify the ten teaching/validation data sets

The release contains exactly ten deterministic simulated teaching/validation fixtures:

`afs_wheat_grid`, `afs_maize_rcbd`, `afs_soy_augmented`, `afs_cotton_anisotropy`, `afs_horticulture_irregular`, `afs_no_spatial_signal`, `afs_ar1xar1_truth`, `afs_matern_truth`, `afs_influence_case`, and `afs_design_history`.

Compare their row counts, seeds and SHA-256 values with `inst/validation/TEACHING_DATA_MANIFEST_1.0.0.csv`. They are simulated fixtures and must not be presented as field evidence.

## 8. Run source/static and mathematical-reference gates

```powershell
python .\tools\static_validate_1.0.0.py
python .\tools\numerical_fixture_check_1.0.0.py
```

Expected:

```text
STATIC VALIDATION: PASS
INDEPENDENT NUMERICAL CHECK: PASS
```

These gates are not substitutes for R/backend execution.

## 9. Regenerate roxygen documentation and inspect differences

```r
roxygen2::roxygenise(".")
```

Unexpected changes to any of the 75 public signatures, aliases, NAMESPACE exports or grouped manuals are release blockers.

## 10. Run the complete R test suite from the source tree

```r
testthat::test_dir("tests/testthat", reporter = "progress")
```

No failure or unexpected warning is acceptable. The file `test-release-1.0.0.R` checks the frozen surface and data resources, but it does not replace module-specific tests.

## 11. Validate the foundational and geostatistical layers

Run representative workflows for:

- data/layout/design validation;
- non-spatial baselines and residual diagnostics;
- empirical/directional variograms and anisotropy;
- variogram fitting/ranking;
- ordinary, simple, universal/regression and block kriging;
- kriging CV and geoR/gstat cross-engine comparisons where definitions match.

When cross-engine values are compared, use numerical tolerances and identical parameterizations. Do not require byte-identical backend objects.

## 12. Validate spatial field-trial models

With `lme4`, `nlme`, `sommer` and `SpATS` installed, run the row/column, AR1, AR1-by-AR1 and P-spline tests. Check convergence, boundary behavior, spatial residuals and preservation of treatment/genotype estimands.

With `glmmTMB` and INLA installed, run the explicitly Tier-2 routes only. A Tier-2 backend failure must not be reclassified as a core package failure unless the package adapter itself violates its documented contract.

## 13. Validate BLUE/BLUP, PEV/SED and precision estimands

Run tests for BLUE/BLUP extraction, marginal and conditional PEV, SED using full prediction-error covariance when available, reliability, generalized/Cullis-type heritability and rank stability. Confirm that unsupported PEV/SED routes fail with stable capability conditions rather than fabricating quantities.

## 14. Validate robust and bootstrap layers

With `georob`, `spdep` and `DHARMa` available, run influence, local anomaly, residual-spatial and resistant-sensitivity tests. Run parametric, conditional-spatial, spatial-block and design-cluster bootstrap tests. Confirm attempted/successful/failed replication accounting and reproducible seeds. IID plot bootstrap must not silently become the default.

## 15. Validate Bayesian routes

With INLA installed, run SPDE and finite-grid AR1-by-AR1 Bayesian tests. With `spBayes`/`spNNGP`, run adapter tests using explicit backend-native priors, starting values and tuning. If PyMC is intentionally enabled, record Python and PyMC versions. Bootstrap selection frequencies must never be labelled posterior probabilities.

## 16. Validate simulation, power and future-design workflows

With `FieldSimR` and `FielDHub` installed, run simulation and candidate-generation adapters. Confirm that `afs_design_evaluate(..., paired_truth = TRUE)` uses the same truth states across candidate designs and that `afs_design_recommend()` applies feasibility constraints before Pareto/minimax/weighted decision rules. Weighted utility requires explicit user-supplied weights.

## 17. Cross-engine golden tests

For scenarios supported by multiple engines, compare scientifically equivalent estimands using declared tolerances. Recommended pairs include native/gstat/geoR variography or kriging where parameterizations match, native AR1-by-AR1 versus a validated external implementation, and native/reference quantities for mixed-model prediction-error calculations. Record backend versions, convergence state, tolerance and any non-comparable quantity. Never compare unlike likelihoods or silently reparameterized covariance families.

## 18. Heavy-vignette precomputation

Run `tools/precompute_heavy_vignettes.R` only after the relevant optional backends pass. Store generated results under the documented precomputation protocol. Heavy inferential fits must not be silently rerun merely to render a vignette or report.

## 19. Render all vignettes

```r
vigs <- list.files("vignettes", pattern = "[.]Rmd$", full.names = TRUE)
for (f in vigs) {
  rmarkdown::render(f, quiet = FALSE)
}
```

Confirm that the central tutorial renders and that all 17 focused vignettes remain coherent with the frozen 1.0.0 API.

## 20. Build the formal R source tarball

From the parent directory:

```powershell
R CMD build agriFieldSpatial
```

This must produce `agriFieldSpatial_1.0.0.tar.gz`. The source snapshot supplied by the assembly environment is **not** a substitute for this formal R build artifact.

## 21. Run the final tarball check

```powershell
R CMD check --as-cran agriFieldSpatial_1.0.0.tar.gz
```

Run the check on the exact tarball produced in step 20. A source-tree check is useful during development but does not replace this gate.

## 22. Clean-library installation test

Create a clean R library and install the exact tarball:

```r
dir.create("D:/temp/afs-lib", showWarnings = FALSE, recursive = TRUE)
install.packages("agriFieldSpatial_1.0.0.tar.gz", repos = NULL, type = "source", lib = "D:/temp/afs-lib")
library(agriFieldSpatial, lib.loc = "D:/temp/afs-lib")
stopifnot(packageVersion("agriFieldSpatial") == "1.0.0")
```

Re-run a compact workflow using only documented public functions.

## 23. Record the final environment

Archive `sessionInfo()`, package/backend versions, optional Python environment information if used, `R CMD check` output, testthat output, vignette-render log and SHA-256 of the final R-built tarball. Runtime validation can be declared complete only after these records exist.
