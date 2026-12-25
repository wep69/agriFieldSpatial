# agriFieldSpatial 1.1.0

* Presentation layer: tidy/glance/autoplot, labelled uncertainty in tables and figures, and `afs_report()`.
* Posterior summaries (HDI/pd/ROPE with declared thresholds), known-truth calibration with MCSE and flagged undercoverage, prior sensitivity and posterior decision under a declared loss plan.
* Complete documentation reference (92 exports), executed examples and vignettes.

# agriFieldSpatial 1.0.0.9008 (development, Fase 4 - fechamento Rd)

## Documentation (Fase 4, closing)

- Fixed the two `R CMD check --as-cran` WARNINGs found in the 1.0.0.9007
  validation, documentation only: the ten bootstrap/diagnostic topics
  that lacked an arguments section (`afs_bootstrap`, `afs_influence`,
  `afs_local_anomaly`, `afs_model_boot`, `afs_outlier`,
  `afs_precision_boot`, `afs_rank_boot`, `afs_robust_sensitivity`,
  `afs_spatial_residuals`, `afs_variogram_boot`) now document every
  argument, including the previously undocumented `dgp`/`dgp_weights`
  (model, precision and variogram bootstrap) and `bounds` (variogram
  bootstrap) in both usage and arguments; the S3 usage entries in
  `afs_autoplot`, `afs_print` and `tidy` use the `\method` markup, and
  the explicit `n`/`digits` arguments of the posterior-summary,
  prior-sensitivity and calibration print methods are documented.
- No API, NAMESPACE, estimator or R code change in this entry; the
  proposed README, formatted cheatsheet and infographic colour schemes
  remain outside the package tarball for approval, the package README
  is unchanged and nothing is published.

# agriFieldSpatial 1.0.0.9007 (development, Fase 4 - documentacao)

## Documentation (Fase 4)

- Reference is complete and unambiguous: all 92 NAMESPACE exports and all
  105 registered S3 methods have exactly one Rd alias (81 topics, 213
  aliases, no duplicates; the stale duplicated `afs_genetic_estimands`
  topic and duplicated variogram aliases were removed). A root
  `_pkgdown.yml` lists every topic exactly once (no orphans) and all 18
  vignettes as articles.
- No `\dontrun`/`\donttest` remains in `man/`. The 53 former occurrences
  became executed examples (small declared sizes where the production
  size is long), optional-backend guards that run when the Suggests
  package is installed and print a declared SKIP otherwise, heavy
  opt-in guards (`AGRIFIELDSPATIAL_RUN_HEAVY_EXAMPLES=true`) for INLA and
  estimated-rho AR1xAR1 fits, and one declared reference-only contract
  (`afs_bayes_mcmc()`, whose backend-native priors/starting/tuning are
  never defaulted). Item-by-item audit in
  `fase4/auditoria_eval_false.md` (outside the package tarball).
- Every vignette (v00-v17) declares its executed and non-executed code
  blocks at the top; v02-v17 gained a thematic executed chunk, so all 18
  vignettes now execute visible code at build time (52 visible executed
  chunks of 142 knitr chunks; 83 `eval=FALSE` chunks and 135 plain
  reference fences remain declared non-executed reference material).
- `inst/CITATION` reads the version from the installed package metadata
  (development builds declared as such) and carries both authors' ORCIDs;
  it no longer hard-codes version 1.0.0.
- Proposed README (8 self-contained examples proved in isolated clean
  sessions), a formatted visual cheatsheet covering all 92 exports and
  infographic colour-scheme proposals were prepared outside the package
  tarball (`fase4/` in the working tree) for approval; the package README
  is unchanged and nothing is published.
- No API, NAMESPACE or estimator change in this entry.

# agriFieldSpatial 1.0.0.9006 (development, Fase 3 - verificacao cega)

- Blind-verification fixes in `afs_calibration()`: attempted-denominator
  failure values are now metric-specific. A failed replicate scores the
  Brier error of a 0 probability, `(0 - indicator)^2` (previously 0, a
  perfect score), and `replicate_failure_rate` counts failures as 1
  (previously always 0). `contrast_bias` no longer carries a nominal
  level, so it can never trigger the under-coverage flag/warning.
- Posterior representations validate what they summarise: invalid
  Normal-mixture components (non-finite means, `sd <= 0`, negative or
  zero-total weights) and invalid INLA rho-grid weights/support are
  refused with `AFS_E_POSTERIOR_SOURCE`, and non-finite MCMC draws are
  excluded only with an explicit `AFS_W_BAYES_DIAGNOSTICS` warning
  naming the count, never silently.

# agriFieldSpatial 1.0.0.9005 (development, Fase 3 - incerteza/calibracao)

- Posterior uncertainty layer (new `afs_*` API, no new Bayesian engine, no
  default prior): `afs_posterior_summary()` computes HDI (shortest
  connected interval, mass declared), equal-tail credible intervals,
  probability of direction and ROPE from retained posterior distributions
  only -- MCMC draws, the weighted INLA rho grid, grid-weighted Normal
  mixtures of fixed-effect marginals (components now retained in
  `$posterior$fixed_mixture_components`), and INLA marginal densities /
  declared Normal approximations. Threshold and ROPE delta/interval must
  be declared (otherwise those columns are `NA`); MCMC rows carry bulk
  ESS, R-hat and MCSE, deterministic grid/mixture rows declare MCSE `NA`
  and grid ESS as effective support. Bootstrap objects and unlabelled
  numeric vectors are refused with `AFS_E_POSTERIOR_SOURCE`: HDI/ROPE are
  never applied to a bootstrap frequency.
- `afs_posterior_decision()`: posterior exceedance probability and
  expected exceedance magnitude for a declared threshold; a decision is
  only made under a declared false-positive/false-negative loss plan
  (expected-loss comparison), otherwise the probability is reported with
  no recommendation. A failed convergence gate errors by default in
  decisions and warns downstream in summaries
  (`AFS_W_BAYES_GATE_FAILED` / `AFS_E_BAYES_GATE_FAILED`); grid boundary
  mass, concentrated grid failures and CPO failures are re-declared
  downstream.
- `afs_bayes_prior_sensitivity()`: compares posterior summaries across
  explicitly re-fitted objects under different declared priors (same-data
  hash check, identical-prior warning, deltas vs reference scenario).
- `afs_calibration()`: executable known-truth calibration (declared
  `n_sim`/`B`, MCSE on every metric, attempted denominator) of
  parametric-bootstrap percentile coverage, posterior HDI/credible
  coverage (conjugate Normal contrast posterior under an explicit prior,
  plug-in SE, labelled as such), bias/RMSE, Brier score, and
  selection/rank bootstrap frequencies vs the true top-k. Coverage
  significantly below nominal warns
  (`AFS_W_CALIBRATION_UNDERCOVERAGE`) and is flagged in the summary:
  under-coverage (e.g. classical analysis of a spatially correlated
  field) is reported, not hidden.

# agriFieldSpatial 1.0.0.9004 (development, Fase 2 - verificacao cega visual)

- Blind visual verification fixes: long subtitles/captions wrap instead of
  clipping at standard figure sizes (kriging panels wrap narrower); the
  genetic forest plot only draws a zero reference when zero is inside the
  estimand range; bootstrap rank panels share one rank scale with no zero
  line; variogram-parameter bootstrap histograms use a pseudo-log x scale
  so boundary replicates do not compress the bulk; power/operating
  characteristics are faceted by metric on their own scales; directional
  variogram facets and Bayes rho legend follow numeric/declared order; the
  empirical variogram y axis starts at zero; `glance()` for Bayes objects
  reports `gate_passed = NA` when no gate was evaluated (grid/INLA).
- `afs_data(units = )` accepts a named character vector as well as a list,
  canonicalises `coordinates`/`coordinate` to `coordinate_units`, and the
  canonical keys (`response`, `coordinate_units`) are documented.

# agriFieldSpatial 1.0.0.9003 (development, Fase 2 - apresentacao)

- Presentation layer: `autoplot()`/`plot()` methods (ggplot2 generic
  re-exported) for variogram + fitted curve, kriging prediction and kriging
  SD side by side (separate colour scales), model-comparison delta vs the
  declared baseline, genetic forest plot with intervals, bootstrap
  distributions (precision/rank/model/variogram), Bayesian posterior
  (rho-grid marginals, MCMC draws, or credible-interval forest), power and
  future-design metrics with MCSE bars, and precision gain. Every figure has
  title/subtitle/axis units where declared, a declared colourblind-safe
  palette (`afs_palettes()`: viridis sequential, zero-centred diverging,
  Okabe-Ito categorical), and `afs_plot_data`/`afs_alt_text`/`afs_palette`
  attributes. Residual and centred/z heatmaps use the diverging scale with
  symmetric limits; categorical fills with more than 12 levels warn;
  missing cells have their own legend entry.
- `tidy()`/`glance()` methods (own generics, no broom import) for the main
  result classes. Intervals travel with `interval_level`, `interval_type`
  and `interval_source`; variogram bin bounds are `bin_lower`/`bin_upper`;
  kriging gains a labelled normal plug-in prediction interval and
  `kriging_sd`; comparison tidy is long-format delta vs baseline with
  direction; design-evaluation tidy carries Monte Carlo intervals.
- Bootstrap frequencies are named `frequency_gain_positive` /
  `frequency_top_k` (with MCSE and attempted-denominator variants) in the
  stored summaries, print and reports; `probability_*` columns remain as
  deprecated aliases with identical values. Percentile summaries carry
  `interval_level = 0.95`, `interval_type` and `interval_source`.
- `print()` methods declare truncation ("showing k of n rows"), honour
  `n`/`digits`, and headers show interval level/type (genetic, bootstrap,
  Bayes), alpha and nominal coverage level (power), convergence/logLik/AICc
  (model, variogram fit), baseline and criterion directions (comparison),
  and attempted/successful/failed counts (bootstrap/power/design).
- `afs_report()` honours and validates `sections` (unknown sections error
  with the available list), emits real Markdown tables (no
  `capture.output()` tibble dumps), embeds a PNG figure with alternative
  text in md (data URI), html and docx when the object carries plottable
  data, warns about teaching/simulation data for any derived class
  (metadata flag or match to a frozen teaching dataset), includes the
  stored/supplied call or declares its absence under `include_code`, and
  now also reports bootstrap, Bayesian, kriging, genetic, power, variogram,
  variogram-fit, precision and design-recommendation objects.
- Decorative parameters implemented: `afs_heatmap(statistic = "mean")`
  colours plots by their declared treatment/genotype group mean (explicit
  error without a grouping role) and `afs_field_map(show_design = TRUE)`
  overlays block labels and declared design roles.
- `theme_afs()` and `afs_palettes()` are exported; `grid`/`grDevices`
  (base) join Imports for the two-panel kriging figure and report PNGs.

# agriFieldSpatial 1.0.0.9002 (development, Fase 1 - contestacoes da verificacao cega)

- B1: `afs_compare()` no longer crashes on lme4 (S4) candidates; backend fit
  fields are accessed through an S4-safe helper everywhere comparison and
  bootstrap code reads them. A requested criterion that is unavailable for a
  candidate is excluded with an explicit warning naming it.
- B2: MCMC diagnostics align chains by parameter name and never recycle
  draws: unequal chain lengths, non-finite draws, constant (stuck-sampler)
  chains and single chains invalidate R-hat/ESS and cannot pass the
  convergence gate. ESS is capped at the retained draw count.
- B3: the lme4 parametric bootstrap DGP is constructed directly from
  X/Z/beta/Lambda (unconditional new random effects; conditional on plug-in
  conditional modes for the rank bootstrap), replacing the failing
  `simulate(re.form = NULL)` route that failed every random-genotype
  rank-bootstrap replicate.
- B4: BLUE/SED for nlme `lme` fits use fixed effects (`fixed.effects()`),
  not per-group `coef()`; PEV columns declare their estimand (random effect
  `u`, not the location-shifted estimate).
- B5: native geostatistical fitting with `nugget = FALSE` no longer carries
  a flat log-nugget parameter, so `df`/AICc/BIC count only estimated
  covariance parameters. Huge Matérn/Cauchy shape or range beyond the field
  extent now warns at fit time.
- B6: `afs_power()` coverage honours `alpha` (interval level `1 - alpha`),
  and power/coverage/selection all use the attempted-replicate denominator
  (failure = non-rejection / zero coverage / zero accuracy), with labelled
  conditional-on-success rows and per-row definitions.
- B7: data/field identity hashes are row-order invariant (rows sorted by
  `plot_id`), and classical/lme4/nlme/native-spatial bootstrap draws are
  generated in canonical `plot_id` order, so the same seed gives the same
  per-plot realisation under input row permutation. Gaussian draws use the
  Cholesky factor (unique/stable) rather than an eigenbasis, which rotated
  arbitrarily in near-degenerate eigenspaces.
- Suite errors: cokriging projects a boundary-singular LMC to the nearest
  positive-definite model with a warning and retained before/after psills;
  Bayesian AR1xAR1 no longer passes the unsupported `scale.model` option to
  INLA `generic0` and corrects each cell log marginal likelihood by
  `+ 0.5 * log|Q|` (the determinant INLA omits), without which the rho
  posterior collapses to zero; SpATS converts declared grouping columns to
  factors before fitting.
- Minors: explicit `n_lags` is honoured (empty bins warned, not merged);
  quantile MCSE is NA under a point mass at the quantile; precision-gain
  definitions are complete and empty precision-bootstrap draws no longer
  warn about unknown columns; classical DGP likelihood is labelled ML;
  variogram REML complexity no longer counts the profiled mean; kriging
  `trend`/`beta` with ordinary kriging is an error and the `residual`
  target semantics are declared; AR1xAR1 rho SE coverage limits are
  documented and retained in diagnostics.

# agriFieldSpatial 1.0.0.9001 (development, Fase 1 - nucleo)

- Fixed mixed-baseline random-term parentheses: `~ 1 | block` is now a random
  intercept in lme4, not a random slope; a block declared fixed is no longer
  promoted to random, and the workflow keeps block fixed with a fixed genotype
  so the geostatistical candidate remains admissible.
- Model comparison refuses different data, never compares ML against REML
  likelihoods (AICc/BIC become `NA` with a warning), counts covariance
  parameters in `df`, and uses one conditional (nugget) definition of
  `residual_variance` everywhere, with `marginal_variance` reported separately.
  `residual_spatial` uses whitened residuals for native spatial models.
- BLUE/SED are now computed natively (GLS) for classical, lme4, nlme and native
  geostatistical/AR1xAR1 models, including teaching data with numeric
  block/genotype; BLUP location averages fixed factors, reliability uses
  conditional PEV, and native AR1xAR1 random-genotype BLUP/PEV/SED/Cullis are
  available through mixed-model equations.
- Corrected Cressie-Hawkins (missing 1/2 factor) and modulus (pi/4 correction)
  variogram estimators and `gamma(0) = 0`; periodic covariance is no longer
  registered as kriging/simulation admissible in 2D. Native variogram fitting
  uses Cressie model-based WLS weights, default finite bounds, multi-start and
  boundary/weak-identification diagnostics; likelihood AIC counts the profiled
  mean and LOOCV is exact ordinary-kriging LOO.
- Kriging: fixed block-kriging dimension bug (check example), cell-center block
  discretization, hull-boundary support, anisotropy-aware neighborhoods and
  gstat coordinate transformation, training-data identity guard, regression
  kriging with simple kriging of residuals and exact plug-in variance including
  mean uncertainty, and CV `std_error` as the SD of standardized errors
  (`bias_z` added) with residual-leakage declared.
- Power now tests exactly the declared two-level contrast with design-adjusted
  means/SE, selects on adjusted means, uses fit-SE coverage for the latent mean,
  and keeps failures in proportion denominators.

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
