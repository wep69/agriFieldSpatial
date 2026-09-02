# agriFieldSpatial 1.0.0 — Consolidated Scientific Release

`agriFieldSpatial` is an R-first, design-aware framework for spatial analysis of agricultural field experiments. Its scientific grammar now extends through simulation-based decision support:

**experimental unit/randomization -> baseline -> residual spatial diagnosis -> variography/kriging -> joint spatial model -> comparison/precision -> sensitivity/uncertainty -> simulation/power -> future-design decision.**

Version 1.0.0 freezes the complete pre-release scientific grammar without adding another estimator merely to increase the function count. The release consolidates the 75-function public API, eight S7 specification classes, ten frozen teaching/validation datasets, cross-version numerical fixtures, reference verification, deterministic source snapshots, and an explicit local runtime-validation protocol.

The cumulative public surface is **75 functions plus eight S7 specification classes = 83 exports**.

## 1.0.0 scientific freeze

The 1.0.0 release adds no public estimator. Its release evidence is instead built around four frozen contracts:

1. **API contract:** all 75 function signatures are byte-normalized against the 0.9.0 signature ledger; no export is added or removed.
2. **Scientific contract:** design roles, prediction targets, uncertainty semantics, failure accounting, and decision criteria remain explicit and auditable.
3. **Validation contract:** historical numerical fixtures from 0.3.0–0.9.0 are rerun and a consolidated 1.0.0 cross-layer fixture is added.
4. **Release contract:** source-tree hashes, deterministic archives, reference audit, dataset manifest, and Windows runtime gates are frozen together.

Runtime R validation is deliberately distinguished from source/static validation. A snapshot is not described as `R CMD check --as-cran` validated unless that command has actually been executed on the exact frozen source.

## Installation

```r
# Install from GitHub (requires remotes)
remotes::install_github(
    "wep69/agriFieldSpatial",
    dependencies = TRUE,
    build_vignettes = TRUE,
    upgrade = "ask",
    force = FALSE
)
```

The package documentation site is at https://wep69.github.io/agriFieldSpatial/ (pkgdown, updated from the validated tarball).

## Core teaching workflow

```r
library(agriFieldSpatial)
data(afs_wheat_grid)

wheat <- afs_data(
  afs_wheat_grid,
  response = "yield",
  plot_id = "plot_id",
  row = "row",
  col = "col",
  block = "block",
  genotype = "genotype"
)

design <- afs_design(
  wheat,
  type = "rcbd",
  block = "block",
  genotype = "genotype",
  fixed = "genotype",
  random = "block"
)

# Explicit row/column terms
if (requireNamespace("lme4", quietly = TRUE)) {
  m_rc <- afs_fit_rowcol(
    yield ~ genotype,
    wheat,
    design,
    row_effect = "random",
    col_effect = "random"
  )
}

# One ordered direction
if (requireNamespace("nlme", quietly = TRUE)) {
  m_ar1 <- afs_fit_ar1(
    yield ~ genotype + factor(block),
    wheat,
    axis = "col",
    group = "row",
    engine = "nlme"
  )
}

# Separable lattice correlation
spec <- afs_ar1xar1(
  row = "row",
  col = "col",
  estimate = "both",
  nugget = TRUE
)

m_a11 <- afs_fit_ar1xar1(
  yield ~ genotype,
  wheat,
  design,
  spec = spec,
  engine = "native_profile"
)

afs_ar1xar1_diagnose(m_a11)
```

## Why these models are kept distinct

- **row/column effects** represent discrete field strata;
- **AR1** represents ordered correlation along one equally spaced axis;
- **AR1 x AR1** represents separable lattice correlation in two directions;
- **SpATS** represents a smooth 2-D P-spline field trend through SAP or PSANOVA;
- **SPDE** represents a continuous-space Matérn field;
- **spatial GLMMs** extend covariance modeling to non-Gaussian responses.

These are alternative scientific representations, not aliases for one generic “spatial correction”.

## SpATS/P-spline route

```r
if (requireNamespace("SpATS", quietly = TRUE)) {
  m_spats <- afs_fit_spats(
    response = "yield",
    genotype = "genotype",
    data = wheat,
    design = design,
    genotype_as = "fixed",
    spatial = "PSANOVA",
    nseg = c(8, 12)
  )

  afs_spatial_trend(m_spats)
  afs_effective_dimension(m_spats)
}
```

`SAP` and `PSANOVA` settings are retained in the fitted wrapper. Genotype fixed/random status is checked against `AfsDesign` rather than being silently changed.

## Expert SPDE route

`afs_fit_spde()` uses the optional INLA backend and `inla.spde2.pcmatern()` with explicit range and marginal-standard-deviation PC priors. Mesh geometry, coordinate scale and priors are retained in the model metadata. This is a **Tier-2** capability and remains excluded from default automatic model selection in 0.8.0.

## Spatial GLMM route

`afs_fit_spatial_glmm()` supports AR1 and the exponential, Gaussian and Matérn covariance structures exposed by optional `glmmTMB`, and can route `spatial="spde"` to INLA. Upstream spatial covariance structures that are documented as experimental remain **Tier 2** in `agriFieldSpatial`.

## Safeguards

Version 1.0.0 preserves the Bayesian and design-decision safeguards and freezes them as part of the public scientific contract.

- spatial covariance does not replace undefined design/randomization terms;
- random roles cannot simultaneously appear as fixed terms in the AR1 x AR1/SPDE routes;
- discrete AR1 uses ordered equal spacing;
- AR1 x AR1 fixed correlations satisfy `abs(rho) < 1`;
- missing lattice cells must be represented explicitly before AR1 x AR1 fitting;
- boundary estimates are flagged;
- failed profile cells remain in the profile table;
- SpATS coordinate columns must be finite numeric values;
- SPDE priors and coordinate geometry are validated before backend execution;
- Tier-2 methods are labelled and excluded from default automatic selection.

## Backends

The package remains installable without specialized spatial engines. Optional backends include:

- `lme4` / `sommer`: explicit row-column mixed effects;
- `nlme`: Tier-1 one-dimensional AR1;
- `SpATS`: Tier-1 SAP/PSANOVA P-splines;
- `glmmTMB`: Tier-2 spatial GLMM covariance structures;
- `INLA`: Tier-2 Matérn-SPDE and Bayesian SPDE/AR1 x AR1 routes;
- `spBayes` / `spNNGP`: expert Bayesian point-referenced sensitivity and scalable NNGP routes;
- `reticulate`/PyMC: optional Tier-3 user-validated bridge.

No backend is installed automatically. Use `afs_capabilities()` and `afs_doctor()` to distinguish implemented features from locally available software.

## 0.8.0 Bayesian spatial layer

Version 0.8.0 adds explicit-prior Bayesian SPDE, Bayesian separable AR1 x AR1 grid integration, and expert MCMC/NNGP routes. Posterior probabilities remain distinct from the bootstrap frequencies introduced in 0.7.0.

## Validation status

The distributed artifact from this construction environment is a **source snapshot for local R validation**. R is not installed here, so no `testthat`, vignette rendering, `R CMD build`, or `R CMD check --as-cran` success is claimed until those gates are run locally on the exact frozen snapshot.

See `inst/validation/LOCAL_VALIDATION_WINDOWS.md`.

## 0.6.0 comparative inference

Version 0.6.0 adds `afs_compare()`, `afs_precision_gain()`, `afs_blue()`, `afs_blup()`, `afs_pev()`, `afs_sed()`, `afs_heritability()`, and `afs_rank_stability()`. Automatic comparison uses only criteria available for every eligible candidate and may retain an equivalent/Pareto set rather than force a single winner.

## 0.7.0 influence and bootstrap API

The ten new functions are `afs_influence()`, `afs_outlier()`, `afs_local_anomaly()`, `afs_spatial_residuals()`, `afs_robust_sensitivity()`, `afs_bootstrap()`, `afs_variogram_boot()`, `afs_model_boot()`, `afs_precision_boot()`, and `afs_rank_boot()`. Use v12 for influence/resistant sensitivity and v13 for spatial/model bootstrap uncertainty.


## Simulation, power, and future-design decision support

The decision layer introduced in 0.9.0 and frozen in 1.0.0 evaluates decisions by simulation rather than optimizing against a single fitted field surface. `afs_simulate()` retains treatment/genetic truth, spatial components, observation noise, seeds, and backend metadata. `afs_power()` reports operating characteristics with attempted and successful simulation counts and Monte Carlo standard errors.

Candidate future designs are generated with `afs_design_candidates()` and evaluated under common truth draws with `afs_design_evaluate()`. The default recommendation is the Pareto-efficient set. A single design is not forced when alternatives are practically equivalent. Minimax and weighted utility require explicit directions and, for weighted utility, researcher-supplied weights.

`afs_workflow()` orchestrates existing estimators rather than creating a hidden estimator. Weak residual spatial evidence can retain the design-based baseline. `afs_report()` extracts already-computed numerical objects and does not refit models merely to render a report.
