# agriFieldSpatial 1.0.0 — Consolidated Scientific Release

- Froze the public API at **75 functions plus eight S7 specification classes = 83 exports**; no estimator was added solely for the major-version milestone.
- Preserved all **75/75** public function signatures from the frozen 0.9.0 ledger.
- Consolidated source/static validation so every public function is exported, documented, signature-matched to `Rd`, represented in the release registry, and covered by the public API test surface.
- Added a consolidated numerical validation harness that reruns the frozen 0.3.0–0.9.0 mathematical fixtures and adds cross-layer GLS/kriging/design invariants.
- Completed the ten-dataset teaching/validation set specified for 1.0.0, including known anisotropy, irregular geometry, no-spatial-signal, AR1 x AR1 truth, Matérn truth, influence, and prior-design uncertainty fixtures.
- Consolidated double-verified article metadata and refreshed current CRAN software-version metadata used by the backend crosswalk.
- Updated the central tutorial, reporting/validation vignette, state-of-the-art crosswalk, package citation, README, release status, and Windows validation protocol for the 1.0.0 freeze.
- Added final API, validation, dataset, reference, provenance, freeze, and archive-integrity manifests.
- Runtime R validation remains a separate gate: testthat, optional backend execution, vignette rendering, `R CMD build`, clean installation, and `R CMD check --as-cran` are not claimed unless executed on the exact frozen source.

# agriFieldSpatial 0.9.0

- Added `afs_simulate()`, `afs_simulate_field()`, and `afs_simulate_spatial()` with explicit truth-component and seed retention.
- Added `afs_simulate_design()` and `afs_design_candidates()` for reproducible, capacity-checked candidate layouts; specialized designs use optional `FielDHub` adapters rather than duplicated generators.
- Added `afs_power()` for simulation-based operating characteristics with Monte Carlo standard errors and explicit failure denominators.
- Added `afs_design_evaluate()` with paired truth draws across candidate designs whenever possible.
- Added `afs_design_recommend()` with feasibility-first Pareto, minimax, and explicit user-weighted decision rules; near-equivalent designs remain visible.
- Added `afs_workflow()` as a design-aware orchestrator that can retain the non-spatial baseline and logs every routing/fallback decision.
- Added `afs_report()` as a non-recomputing reporting layer; Markdown is the dependency-light authoritative output.
- Activated validation of `AfsDesignTarget` and added capability-registry entries for simulation, operating characteristics, design evaluation, workflow, and reporting.
- Corrected and double-verified `FielDHub` author metadata and documented the current `FieldSimR` version-source discrepancy without overwriting CRAN metadata.
- Preserved every public 0.8.0 function signature. Version 1.0.0 remains a consolidated API/validation freeze rather than a function-count expansion.

# agriFieldSpatial 0.8.0

- Added `afs_bayes_spde()`, `afs_bayes_ar1xar1()`, and `afs_bayes_mcmc()`.
- Bayesian analyses now retain explicit prior metadata and posterior diagnostics.
- Added separable AR1 x AR1 INLA finite-grid integration with failed-cell auditing.
- Added optional spBayes/spNNGP adapters and a validation-gated PyMC bridge.
- Preserved semantic separation between bootstrap frequencies and posterior probabilities.

# agriFieldSpatial 0.7.0

- Added `afs_influence()` for plot/block/genotype approximate and delete-refit sensitivity with failed refits retained.
- Added `afs_outlier()` and `afs_local_anomaly()` as diagnostic-only unusual-residual/local-spatial screens; neither deletes data.
- Added `afs_spatial_residuals()` to bundle residual maps, Moran evidence, residual variography, and row/column diagnostics under explicit residual semantics.
- Added `afs_robust_sensitivity()` with a constrained `georob` route and a controlled secondary refit route; the primary model is never replaced automatically.
- Added `afs_bootstrap()` with parametric, conditional-spatial, spatial-block, and design-cluster methods. Individual-plot iid bootstrap is intentionally not the default.
- Added `afs_variogram_boot()`, `afs_model_boot()`, `afs_precision_boot()`, and `afs_rank_boot()` for uncertainty in covariance family/parameters, portfolio decisions, precision gain, and selection ranking.
- Added attempted-versus-successful denominator accounting and explicit bootstrap failure ledgers.
- Activated validation for `AfsBootstrapSpec`; broader Bayesian uncertainty remains version-gated for 0.8.0.
- Added v12 and v13 focused vignettes and a double-verified metadata ledger for Anselin (1995), `georob`, `DHARMa`, `spdep`, and `boot`.
- Preserved all 0.1.0-0.6.0 public signatures.

# agriFieldSpatial 0.6.0

- Added `afs_compare()` with comparability safeguards, complete-case selection criteria, Pareto/equivalence sets, and explicit user-weighted ranking.
- Added `afs_precision_gain()` for direction-aware SED, PEV, CV-RMSE, interval-width, heritability, and residual-variance comparisons.
- Added BLUE/BLUP, PEV, SED, named heritability/reliability, and rank-stability APIs.
- Added a full marginal lme4 PEV reference route for random-intercept treatment/genotype terms using Henderson mixed-model equations.
- Added two focused vignettes and cross-checked Oakey et al. (2006) and Cullis et al. (2006) metadata.
- Bootstrap/Bayesian uncertainty, robust sensitivity, simulation, power, and design optimization remain outside the 0.6.0 boundary.

# agriFieldSpatial 0.5.0

## Spatial field-trial models

- Added `afs_fit_rowcol()` for explicit fixed/random row and column effects while retaining declared randomization terms.
- Added `afs_fit_ar1()` for one-dimensional discrete AR1 residual correlation with strict regular-spacing validation.
- Added `afs_ar1xar1()` as an S7 model specification for separable row-by-column correlation.
- Added `afs_fit_ar1xar1()` with a package-native Gaussian REML/ML reference solver that can retain covariance components for random roles declared in `AfsDesign`.
- Added `afs_ar1xar1_profile()` and `afs_ar1xar1_diagnose()` for objective-surface, boundary, conditioning, residual and profile-flatness diagnostics.
- Added `afs_fit_spats()` with optional SpATS SAP and PSANOVA backends, genotype fixed/random consistency checks, and auditable spline-basis settings.
- Added `afs_spatial_trend()` and `afs_effective_dimension()` for supported spatial smoothers; unsupported engines fail explicitly rather than fabricating comparable quantities.
- Added `afs_fit_spde()` as an expert Tier-2 INLA Matérn-SPDE route with explicit mesh and PC-prior metadata.
- Added `afs_fit_spatial_glmm()` for non-Gaussian spatial covariance via glmmTMB and an SPDE route via INLA; covariance structures documented as experimental upstream remain excluded from default automatic selection.
- Expanded the capability registry with `row_column_model`, `ar1_1d`, `ar1xar1_profile`, `spats_pspline`, `spde_matern`, and `spatial_glmm`.
- Added four focused vignettes: row/column + AR1, AR1 x AR1, SpATS/P-splines, and geostatistical/SPDE/spatial-GLMM modeling.
- Added independent numerical fixtures for AR1 and AR1 x AR1 covariance construction, Kronecker equivalence, likelihood/REML algebra, positive definiteness, profile recovery and Matérn range parameterization.
- Preserved all 0.1.0-0.4.0 exports and signatures.
- Kept automatic model-portfolio selection, formal precision gain, BLUE/BLUP/PEV/SED synthesis, heritability and rank stability version-gated for 0.6.0.

# agriFieldSpatial 0.4.0

## Kriging and likelihood-based geostatistical prediction

- Added `afs_krige()` with guarded ordinary, simple, and universal kriging and explicit `spatial_process`, `residual`, and expert-only raw `response` targets.
- Added a package-native reference kriging engine plus optional `gstat` and `geoR` prediction adapters.
- Added `afs_krige_cv()` with LOO, reproducible k-fold, and coordinate-based spatial-block CV; fold-level predictions and the fixed-covariance-parameter policy remain visible.
- Added `afs_krige_surface()` with explicit grid resolution, convex-support masking, and extrapolation diagnostics.
- Added `afs_krige_block()` for block-support prediction, including native rectangular discretization and an optional `gstat` route.
- Added `afs_regression_krige()` to combine an explicit mean model and residual spatial component without silently subtracting a raw-response spatial surface.
- Added `afs_cokrige()` as a Tier-2 `gstat` LMC/cokriging adapter with positive-semidefinite coregionalization fitting retained in backend diagnostics.
- Added `afs_fit_geostat()` for joint fixed-mean plus continuous-space correlated-residual Gaussian ML/REML fitting. Native, `nlme`, `geoR`, and a bounded Gaussian-(RE)ML `georob` route are capability-gated.
- Added stable kriging-target/admissibility/extrapolation/boundary safeguards and S3 printing for `afs_kriging` and `afs_kriging_cv`.
- Added focused vignettes for directional variography/anisotropy and kriging/geostatistical prediction while retaining the requested 50-60% relationship to the central tutorial.
- Added independent numerical fixtures for ordinary/simple/universal kriging equations, block support, CV metrics, and Gaussian geostatistical likelihood components.
- Preserved all 0.1.0-0.3.0 exports. AR1 x AR1, P-splines, full mixed spatial field models, bootstrap, Bayesian inference, precision gain, power, and future-design optimization remain later-release capabilities.

# agriFieldSpatial 0.3.0

## Extensive variography, anisotropy, nested models, and auditable ranking

- Added `afs_variogram()` with retained pair/lag metadata and package-native Matheron, Cressie-Hawkins, and modulus empirical estimators.
- Added `afs_variogram_directional()` with explicit directional pair support and no silent pooling of unsupported directions.
- Added `afs_variogram_cloud()` with stable plot-pair identities and deterministic visualization-only subsampling guards.
- Activated the S7 `AfsVariogramSpec` contract and added `afs_variogram_candidates()` with target-aware family/covariance/kriging/simulation admissibility.
- Added a broad registry including conservative and expert variogram families while keeping Tier 3 families out of automatic candidate sets.
- Added `afs_variogram_fit()` with native WLS/OLS and Gaussian ML/REML routes, explicit natural-scale bounds, failed-candidate retention, and optional `gstat`/`geoR` adapters.
- Added `afs_variogram_nested()`; multi-component nested fitting is routed to optional `gstat` rather than approximated silently by the native engine.
- Added `afs_anisotropy()` with directional, likelihood, and residual-GP CV screens; isotropy remains a candidate and ratio is normalized to >= 1.
- Added `afs_variogram_rank()` with Pareto, CV-first, likelihood-first, and explicitly weighted selection. AICc/BIC are admitted only for comparable likelihood fits.
- Upgraded the `afs_spatial_signal()` variogram component to use the formal empirical 0.3.0 variogram layer without selecting a covariance family.
- Added exact finite-sample Cressie-Hawkins tests, explicit-bound tests, anisotropy tests, candidate-admissibility tests, and ranking safeguards.
- Added the focused vignette `v03-extensive-variography-anisotropy-model-selection.Rmd`; all focused vignettes remain within 50-60% of the central tutorial under the frozen static counting rule.
- Added independent numerical fixtures for exact pair semivariance, Cressie-Hawkins, lag geometry, covariance positive-definiteness, geometric anisotropy transformation, and a frozen anisotropy-recovery scenario.
- Kept public kriging and full geostatistical prediction version-gated for 0.4.0.

# agriFieldSpatial 0.2.0

## Design-aware baselines and exploratory residual spatial diagnostics

- Added `afs_fit_classical()`, `afs_fit_mixed()`, and `afs_fit_baseline()` as the canonical non-spatial reference layer before any formal spatial correction.
- Added the S3 `afs_model` wrapper preserving canonical data, design, stable plot IDs, formulas, backend diagnostics, routing metadata, and residual adapters.
- Added `afs_heatmap()` with display-only centering/z-scaling and explicit residual mode.
- Added `afs_neighbor_map()` with rook, queen, distance, and symmetric k-nearest graphs using sparse adjacency matrices.
- Added `afs_moran()` with recorded neighborhood assumptions, permutation settings, and reproducible seed handling.
- Added `afs_trend()` for design-adjusted linear/quadratic directional trend screening and optional diagnostic `mgcv` smoothing.
- Added `afs_residual_map()` with explicit conditional, marginal, Pearson, standardized, and optional DHARMa residual definitions.
- Added `afs_spatial_signal()` as a guarded diagnostic bundle; it does not create an omnibus p-value and can recommend retaining the non-spatial baseline.
- Kept formal variogram fitting, covariance-family ranking, anisotropy, and kriging version-gated for 0.3.0 and later.
- Updated the capability registry so `baseline_classical` and `mixed_baseline` are implemented features while optional backend availability remains a separate state.
- Added a focused 0.2.0 vignette whose static length is within 50-60% of the central integrative vignette.
- Expanded tests for baseline numerical equivalence, residual alignment, adjacency matrices, Moran reproducibility, trend recovery, heatmap non-mutation, and guarded raw-data diagnostics.

# agriFieldSpatial 0.1.0

## Foundations release

- Added the hybrid S7 + S3 object architecture.
- Added `afs_data()`, `afs_layout()`, `afs_design()`, `afs_roles()`, `afs_validate()`, `afs_plan()`, `afs_capabilities()`, `afs_doctor()`, and `afs_field_map()`.
- Added stable `AFS_*` condition codes for foundational data, geometry, design, validation, and capability failures.
- Added conservative design auto-detection and auditable routing metadata.
- Added a non-destructive validation layer and explicit spatial-confounding screen.
- Added a capability registry that never installs software automatically.
- Added three frozen simulated teaching datasets; they are teaching data, not field evidence.
- Added central and focused instructional vignettes for the 0.1.0 scope.
- Added static release validation and Windows local validation instructions.

No variogram, kriging, AR1xAR1, SpATS, Bayesian, bootstrap, power, or future-design estimator is claimed as implemented in this release.
