# `agriFieldSpatial`
## Formal implementation specification, S7/S3 contracts, algorithms, backends, tests, numerical validation and release roadmap

**Specification date:** 2026-08-31  
**Target language:** R-first  
**Python:** optional interoperability and numerical cross-checks only  
**Planned development range:** 0.1.0 to 1.0.0  
**Status:** formal implementation specification; no runtime validation is claimed in this document  
**Scientific identity:** design-aware spatial diagnosis, model comparison, adjustment, uncertainty quantification, precision assessment and future-design optimization for agricultural field experiments.

---

## 1. Purpose and scientific boundary

`agriFieldSpatial` is intended to make advanced spatial analysis of agricultural field experiments accessible without disconnecting spatial modeling from experimental design.

The package is organized around the following chain:

```text
fieldbook / plot layout
        ↓
experimental-unit and randomization semantics
        ↓
design-aware baseline model
        ↓
residual spatial diagnosis
        ↓
variography / anisotropy / trend
        ↓
admissible spatial candidate models
        ↓
classical vs mixed vs spatial comparison
        ↓
BLUE / BLUP / PEV / SED / heritability
        ↓
precision gain + uncertainty
        ↓
simulation / operating characteristics
        ↓
future-design recommendation
```

The package must be allowed to conclude that **no spatial correction is justified**. Spatial modeling is an extension to be supported by evidence and design logic, not a mandatory preprocessing step.

The package must not:

- krige the raw response and subtract the fitted surface before accounting for the randomization by default;
- infer treatment, genotype, block or experimental-unit roles only from factor names when the user has not declared them;
- treat row/column coordinates as interchangeable with randomization strata;
- rank variogram families only by weighted SSE;
- treat every mathematically available variogram as kriging-admissible;
- compare REML likelihood criteria across models with different fixed-effects structures as though they were directly comparable;
- delete influential plots automatically;
- perform iid bootstrap of plots when the design/spatial process makes that resampling invalid;
- claim a Bayesian analysis without explicit prior metadata;
- optimize a future field design against one fitted spatial surface while ignoring uncertainty in that surface;
- claim release validation from source inspection alone.

This architecture follows the Scientific Package Builder standard: R-first API, mature optional engines, three examples per public function, frozen teaching data, explicit validation tiers, developer-side precomputation for heavy computations, and final `R CMD build` plus `R CMD check --as-cran` on the exact frozen source tarball.

---

## 2. Package-level scientific principles

### 2.1 Design before spatial modeling

The baseline model must represent the experimental unit, treatment structure and known randomization before residual spatial dependence is interpreted. A variogram of raw yield is useful for reconnaissance, but it is not the default inferential basis for deciding whether treatment-adjusted residuals are spatially correlated.

### 2.2 Spatial correction is not automatically beneficial

The package must expose a baseline-retention branch. If spatial diagnostics are weak, candidate models are unstable, or prediction/inference does not improve materially, the recommendation may remain the design-based non-spatial model.

### 2.3 Backends are capabilities, not brands

The public API expresses scientific operations. Engines such as `gstat`, `geoR`, `SpATS`, `sommer`, `INLA`, `glmmTMB`, `georob`, `spBayes`, `spNNGP`, `FielDHub`, `FieldSimR`, GSTools, scikit-gstat, PyKrige and PyMC are accessed through adapters. Each adapter declares capability, parameterization, validation tier and known limitations.

### 2.4 Automatic decisions are auditable

Every automatic route stores:

```text
decision_id
question
candidate_set
excluded_candidates
exclusion_reason
criterion
criterion_value
practical_tolerance
selected_or_equivalent_set
user_override
backend
backend_version
warnings
timestamp
```

No automatic decision exists only in a console message.

### 2.5 Uncertainty belongs to the workflow

A model selected once is not automatically treated as certain. Bootstrap and Bayesian layers can quantify uncertainty in variogram parameters, model ranking, genotype ranking, precision gains and design recommendations.

---

## 3. S7 + S3 architecture

### 3.1 Decision

Use a **hybrid S7 + S3 architecture**.

S7 is used for small semantically rich scientific specifications where invalid properties can invalidate downstream analyses. S3 is used for large analysis results, model wrappers, tables, spatial outputs and objects that must interoperate naturally with the established R spatial/statistical ecosystem.

### 3.2 Public S7 specification classes

```text
AfsField
AfsDesign
AfsSpatialPlan
AfsVariogramSpec
AfsModelSpec
AfsBootstrapSpec
AfsBayesSpec
AfsDesignTarget
```

#### `AfsField`

Core properties:

```text
field_id
row
col
x
y
plot_width
plot_length
coordinate_units
orientation
crs
missing_cells
metadata
```

Validator requirements:

- at least one valid coordinate system: row/column or metric x/y;
- unique observed plot locations;
- positive plot dimensions where supplied;
- known coordinate units for metric distance methods;
- CRS validity when spatial geometry is used;
- missing grid cells represented explicitly rather than compressed away.

#### `AfsDesign`

Core properties:

```text
plot_id
experimental_unit
block
replicate
treatment
genotype
check
subplot
whole_plot
roles
randomization
fixed_random_policy
metadata
```

Validator requirements:

- unique plot IDs;
- all role columns map to real data fields;
- fixed/random role is explicit when required;
- treatment/genotype roles cannot be contradictory;
- nested/whole-plot structure remains identifiable;
- declared replication matches actual incidence.

#### `AfsSpatialPlan`

Core properties:

```text
baseline_spec
diagnostic_spec
variogram_spec
model_specs
comparison_spec
uncertainty_spec
prediction_spec
seed
strict
metadata
```

It is a recipe, not a fitted object.

#### `AfsVariogramSpec`

Core properties:

```text
family
estimator
cutoff
width
lag_definition
direction
tolerance
nugget_policy
anisotropy
nested_components
fit_method
selection_metrics
kriging_admissibility
backend
parameterization
metadata
```

A family registry stores backend-specific range/scale definitions so that a “range” is never assumed to mean the same mathematical quantity in all engines.

#### `AfsModelSpec`

Core properties:

```text
model_id
family
fixed
random
residual_structure
spatial_structure
genotype_role
backend
estimation
control
validation_tier
metadata
```

#### `AfsBootstrapSpec`

Core properties:

```text
method
resampling_unit
block_definition
B
seed
parallel
failure_policy
store_draws
metadata
```

#### `AfsBayesSpec`

Core properties:

```text
engine
likelihood
spatial_structure
priors
chains
iterations
warmup
seed
diagnostics
metadata
```

#### `AfsDesignTarget`

Core properties:

```text
estimand
minimum_effect
selection_goal
precision_metric
power_target
cost_constraints
field_constraints
decision_rule
metadata
```

### 3.3 S3 analysis/result classes

```text
afs_data
afs_validation
afs_field_map
afs_spatial_diagnostic
afs_variogram
afs_variogram_fit
afs_variogram_ranking
afs_kriging
afs_model
afs_ar1xar1_profile
afs_comparison
afs_precision
afs_prediction
afs_genetic
afs_influence
afs_bootstrap
afs_bayes
afs_simulation
afs_power
afs_design_candidates
afs_design_evaluation
afs_design_recommendation
afs_workflow
afs_report
afs_capabilities
afs_doctor
```

All S3 constructors must be centralized (`new_afs_*()`) and all validators centralized (`validate_afs_*()`); analysis functions should not scatter raw `structure()` calls.

---

## 4. Common public-API conventions

### 4.1 Argument conventions

```text
x / data        primary object
response        response variable
field           AfsField
design          AfsDesign
plan            AfsSpatialPlan
backend/engine  "auto" or explicit backend
strict          scientific/data contract errors stop when TRUE
seed            integer seed for stochastic operations
...             documented backend-specific controls only
```

### 4.2 Common result metadata

Every analytical object should retain, where applicable:

```text
package_version
function
timestamp
input_hash
field_hash
design_hash
response
units
coordinate_units
backend
backend_version
estimation_method
parameterization
seed
validation_tier
warnings
routing_log
session_metadata
```

### 4.3 Print/summary behavior

`print()` provides a concise scientific summary.  
`summary()` provides estimates, uncertainty, diagnostics and routing details.  
`plot()` never refits a model.  
`predict()` preserves whether predictions are conditional, marginal, block or point predictions.

---

## 5. Variogram registry and admissibility

The variogram subsystem is intentionally broad, but models are separated by mathematical role and validation tier.

### Tier 1: automatic candidate set

Typical initial families:

```text
nugget
spherical
exponential
gaussian
Matérn
stable / powered exponential when the chosen backend supports the requested parameterization
```

### Tier 2: advanced candidate set

Examples:

```text
circular
pentaspherical
cubic
Cauchy
generalized Cauchy
selected Gneiting families
nested admissible structures
```

### Tier 3 / expert diagnostic set

Examples:

```text
wave
hole-effect
power
logarithmic
other backend-specific generalized families
```

The registry must explicitly record whether a family supports:

- empirical variogram fitting;
- positive-definite covariance use;
- ordinary/simple/universal kriging;
- geometric anisotropy;
- nested structures;
- ML/REML fitting;
- Bayesian fitting;
- simulation;
- automatic model selection.

A successful least-squares variogram fit is **not** sufficient to certify covariance or kriging admissibility.

---

## 6. Guarded model-comparison policy

`afs_compare()` and `afs_variogram_rank()` do not implement a “smallest AIC wins” rule.

Depending on comparability and method, evidence may include:

```text
convergence and boundary diagnostics
weighted variogram SSE
likelihood / REML profile
AIC / AICc / BIC where mathematically comparable
leave-one-out or spatial-block cross-validation
RMSE / MAE / bias
standardized prediction errors
predictive interval coverage
CRPS when available
residual Moran/variogram diagnostics
average SED
average PEV
heritability / reliability
genotype rank stability
bootstrap model-selection stability
computational cost
```

The default decision is an **equivalence/Pareto-aware set**, not necessarily one winner. A weighted score is allowed only when the user supplies and records the weights.

---

## 7. Precision-gain definitions

`afs_precision_gain()` must return a bundle rather than a single percentage.

For any positive loss metric \(L\) where smaller is better:

```text
gain_percent = 100 × (1 - L_candidate / L_reference)
```

Primary metrics may include:

```text
mean SED
mean PEV
CV RMSE
prediction interval width
residual variance (reported separately)
heritability/reliability change
genotype rank stability
```

“Equivalent replication gain” is not computed by a generic algebraic shortcut. It is reported only when justified by a declared simulation/variance model.

For a random-genotype model, a Cullis-type measure may be supported when the required assumptions hold:

```text
H2_Cullis = 1 - mean(SED^2) / (2 × sigma_g^2)
```

`SpATS` generalized heritability must be delegated to and numerically checked against the upstream implementation rather than rederived from memory.

---

## 8. Stable condition/message system

The package should expose structured conditions with machine-readable codes.

### Errors

```text
AFS_E_DUPLICATE_PLOT_ID
AFS_E_DUPLICATE_CELL
AFS_E_COORDINATE_INVALID
AFS_E_COORDINATE_UNITS
AFS_E_DESIGN_UNDEFINED
AFS_E_DESIGN_INCONSISTENT
AFS_E_CONFOUNDING
AFS_E_BACKEND_MISSING
AFS_E_BACKEND_CAPABILITY
AFS_E_VARIOGRAM_PAIRS
AFS_E_VARIOGRAM_INVALID
AFS_E_KRIGING_TARGET
AFS_E_AR1_GRID
AFS_E_MODEL_COMPARISON
AFS_E_REPLICATION
AFS_E_POWER_TARGET
AFS_E_BAYES_PRIOR
AFS_E_DESIGN_CAPACITY
```

### Warnings

```text
AFS_W_NO_SPATIAL_SIGNAL
AFS_W_BOUNDARY_ESTIMATE
AFS_W_VARIOGRAM_UNSTABLE
AFS_W_MODEL_EQUIVALENCE
AFS_W_SPATIAL_CONFOUNDING
AFS_W_EXTRAPOLATION
AFS_W_BOOTSTRAP_FAILURES
AFS_W_EXPERT_TIER
```

Example user-facing messages:

```text
[AFS_E_DUPLICATE_CELL] Two observed plots occupy row 7, column 11.
Resolve the fieldbook/layout mapping before fitting a spatial model.

[AFS_W_NO_SPATIAL_SIGNAL] Residual spatial diagnostics do not provide
material evidence that a spatial extension improves the design-based baseline.
The baseline model is retained in the recommended set.

[AFS_E_KRIGING_TARGET] Raw-response kriging is disabled by default because
it can remove treatment/genotype signal. Supply a residual/latent spatial target
or set allow_response_kriging = TRUE with an explicit scientific justification.
```

---

## 9. Dependency policy

### 9.1 Proposed `Imports`

Keep the hard dependency surface small:

```text
S7 (>= 0.2.2)
cli
rlang
vctrs
tibble
Matrix
digest
ggplot2
```

Use R base/recommended packages without unnecessary Imports inflation:

```text
stats
graphics
grDevices
methods
utils
```

### 9.2 Proposed `Suggests`

```text
gstat
geoR
nlme
lme4
sommer
SpATS
statgenSTA
georob
glmmTMB
emmeans
spdep
DHARMa
boot
future
future.apply
sf
terra
stars
desplot
FielDHub
FieldSimR
spBayes
spNNGP
reticulate
testthat
knitr
rmarkdown
flextable
pkgdown
```

`INLA` is an optional external-repository dependency and must not be required for core package installation.

ASReml-R is a licensed expert/validation backend only and must never be required by the public core workflow.

Python packages, accessed only through an explicit `reticulate` route, are optional:

```text
GSTools
scikit-gstat
PyKrige
PyMC
```

A user who never installs Python must retain the R-first core workflow.

---

## 10. Version roadmap

| Version | Primary implementation gate |
|---|---|
| 0.1.0 | canonical data/layout/design objects, validation, capabilities/doctor, field maps |
| 0.2.0 | design-based baselines, trend/Moran/neighborhood/residual diagnostics |
| 0.3.0 | extensive empirical variography, directional structure, anisotropy, nested models, ranking |
| 0.4.0 | kriging, block/regression/co-kriging, spatial CV and likelihood geostatistics |
| 0.5.0 | row/column, AR1, AR1×AR1, SpATS/P-splines, SPDE, spatial GLMM |
| 0.6.0 | portfolio comparison, precision gain, BLUE/BLUP, PEV/SED, heritability, rank stability |
| 0.7.0 | influence/local anomalies/resistant sensitivity, spatial/bootstrap uncertainty |
| 0.8.0 | Bayesian SPDE, Bayesian AR1×AR1, MCMC/NNGP expert layer |
| 0.9.0 | simulation, operating characteristics, future design, workflow and reporting |
| 1.0.0 | API freeze, full quantitative validation, documentation freeze and consolidated scientific release |

---

## 11. Function-by-function implementation contracts

The public analytical API specified here contains **75 functions** before the 1.0.0 freeze. No additional exported function should be added merely to expose an upstream backend option; prefer internal adapters unless the scientific operation is genuinely distinct.


# Release 0.1.0: Foundations: data, layout, design semantics, validation, capabilities and field maps


### 1. `afs_data()`

**Introduced:** 0.1.0  
**R file:** `R/data.R`  
**Primary unit-test file:** `tests/testthat/test-data.R`

**Purpose**

Create the canonical trial-data object without changing observed values.

**Signature**

```r
afs_data(data, response, plot_id, row = NULL, col = NULL, x = NULL, y = NULL,
         block = NULL, replicate = NULL, treatment = NULL, genotype = NULL,
         check = NULL, subplot = NULL, units = NULL, metadata = list(),
         strict = TRUE)
```

**Arguments**

`data`: data.frame/tibble; `response`: response column; `plot_id`: unique experimental-unit ID; row/column or metric x/y coordinates; optional design-role columns; `units` and provenance metadata.

**Input classes / contract**

`data.frame`/`tibble`; optional sf-compatible columns.

**Output classes / contract**

S3 `afs_data` plus an embedded or linked `AfsField` specification.

**Algorithm / scientific contract**

Standardize column roles, preserve original columns, create deterministic schema/hash, and record units/provenance. No imputation, smoothing, spatial correction or outlier deletion occurs.

**Backends and validation tier**

Native core; optional `sf` adapter only when geometry is supplied.

**Required validations**

Unique plot IDs; finite response where observed; coordinate role consistency; no duplicate row-column cells; no treatment/genotype role ambiguity.

**Primary stable conditions**

- `AFS_E_DUPLICATE_PLOT_ID`: `plot_id` must identify one experimental unit exactly once; duplicated IDs were found.
- `AFS_E_DUPLICATE_CELL`: Two or more observed plots map to the same field cell/coordinate.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat breeding trial with 30 genotypes on a 12×18 grid.
2. Maize nitrogen RCBD with metric plot-center coordinates.
3. Soybean augmented trial with checks and missing plots explicitly retained.

**Unit tests**

Schema mapping, duplicate IDs/cells, missing-coordinate policies, factor preservation, hash stability.

**Numerical / golden tests**

Round-trip serialization; identical numeric response before/after construction.

**Dependency policy stated in the function contract**

`S7`, `cli`, `rlang`, `vctrs`, `tibble`, `digest`; `sf` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `S7`, `cli`, `digest`, `rlang`, `tibble`, `vctrs`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `sf`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 2. `afs_layout()`

**Introduced:** 0.1.0  
**R file:** `R/layout.R`  
**Primary unit-test file:** `tests/testthat/test-layout.R`

**Purpose**

Define field geometry and ordered lattice semantics independently from treatment assignment.

**Signature**

```r
afs_layout(x, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL,
           plot_width = NULL, plot_length = NULL, orientation = NULL,
           serpentine = FALSE, holes = NULL, strict = TRUE)
```

**Arguments**

Existing `afs_data` or raw coordinate columns; plot dimensions; orientation; optional holes/non-planted cells and serpentine acquisition order.

**Input classes / contract**

`afs_data` or tabular coordinates.

**Output classes / contract**

S7 `AfsField` and S3 `afs_layout` view.

**Algorithm / scientific contract**

Build grid index, metric coordinates when plot dimensions are supplied, adjacency candidates and field extent. Serpentine order affects data acquisition only, never physical neighbor identity.

**Backends and validation tier**

Native core; optional `sf` geometry export.

**Required validations**

Row/column pairs unique; positive plot dimensions; holes cannot coincide with observed plots; orientation must be explicit if used for directional interpretation.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: A valid row/column grid or finite metric x/y coordinates are required.
- `AFS_E_COORDINATE_UNITS`: Metric distance methods require declared coordinate units.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Rectangular wheat field with 1.5 × 5 m plots.
2. Sugarcane trial with unequal plot length and row spacing.
3. Irregular soybean field with an internal non-planted drainage strip.

**Unit tests**

Grid indexing, holes, metric conversion, orientation, neighbor distances.

**Numerical / golden tests**

Known hand-built 3×4 grid distances and adjacency matrix.

**Dependency policy stated in the function contract**

`Matrix`; optional `sf`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `Matrix`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `sf`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 3. `afs_design()`

**Introduced:** 0.1.0  
**R file:** `R/design.R`  
**Primary unit-test file:** `tests/testthat/test-design.R`

**Purpose**

Encode randomization, experimental-unit hierarchy and fixed/random scientific roles.

**Signature**

```r
afs_design(x, type = c("auto","crd","rcbd","row_column","alpha_lattice",
             "augmented","p_rep","custom"), experimental_unit = "plot_id",
             block = NULL, replicate = NULL, treatment = NULL, genotype = NULL,
             check = NULL, fixed = NULL, random = NULL, strata = NULL,
             metadata = list(), strict = TRUE)
```

**Arguments**

Trial object, named design type, experimental-unit field, blocking/replication/treatment/genotype roles, optional custom strata and fixed/random declarations.

**Input classes / contract**

`afs_data`.

**Output classes / contract**

S7 `AfsDesign`.

**Algorithm / scientific contract**

Build design graph and estimability metadata. Automatic type recognition is conservative and records evidence in `routing_log`; ambiguous designs remain `custom` until resolved.

**Backends and validation tier**

Native core; optional FielDHub/statgenSTA conversion adapters.

**Required validations**

Experimental unit exists and is unique; declared block/replicate variables are compatible; genotype cannot be simultaneously fixed and random without an explicit comparison plan.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Experimental-unit, treatment/genotype and blocking roles are insufficiently defined.
- `AFS_E_DESIGN_INCONSISTENT`: Declared roles or replication do not match the observed incidence structure.
- `AFS_W_SPATIAL_CONFOUNDING`: Treatment placement is strongly aligned with a spatial direction; spatial and treatment effects may be difficult to separate.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. RCBD maize fertilization experiment.
2. Alpha-lattice wheat genotype trial.
3. Partially replicated soybean breeding trial with checks.

**Unit tests**

Role conflicts, hierarchy, balance metadata, custom strata, auto-detection refusal under ambiguity.

**Numerical / golden tests**

Design matrices/ranks for frozen small designs; no silent change in treatment coding.

**Dependency policy stated in the function contract**

`S7`, `Matrix`; `FielDHub`, `statgenSTA` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `Matrix`, `S7`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FielDHub`, `statgenSTA`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 4. `afs_roles()`

**Introduced:** 0.1.0  
**R file:** `R/design.R`  
**Primary unit-test file:** `tests/testthat/test-design.R`

**Purpose**

Inspect or explicitly update semantic roles without fitting a model.

**Signature**

```r
afs_roles(x, response = NULL, treatment = NULL, genotype = NULL, check = NULL,
          block = NULL, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL,
          fixed = NULL, random = NULL, overwrite = FALSE)
```

**Arguments**

Trial/design object and optional role assignments; `overwrite` must be TRUE to replace an existing incompatible role.

**Input classes / contract**

`afs_data`/`AfsDesign`.

**Output classes / contract**

Updated object plus role table.

**Algorithm / scientific contract**

Validate role uniqueness and return a readable role registry used by all downstream functions.

**Backends and validation tier**

Native.

**Required validations**

Reject conflicting role assignments and unknown columns.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Experimental-unit, treatment/genotype and blocking roles are insufficiently defined.
- `AFS_E_DESIGN_INCONSISTENT`: Declared roles or replication do not match the observed incidence structure.
- `AFS_W_SPATIAL_CONFOUNDING`: Treatment placement is strongly aligned with a spatial direction; spatial and treatment effects may be difficult to separate.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Mark genotype as random for wheat BLUP analysis.
2. Mark treatment as fixed and block as random in maize.
3. Declare row/column coordinates after importing a legacy fieldbook.

**Unit tests**

Role replacement, conflict errors, printing.

**Numerical / golden tests**

No numerical estimator; verify design-matrix role mapping.

**Dependency policy stated in the function contract**

Core only.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 5. `afs_validate()`

**Introduced:** 0.1.0  
**R file:** `R/validate.R`  
**Primary unit-test file:** `tests/testthat/test-validate.R`

**Purpose**

Run a non-destructive audit before spatial analysis.

**Signature**

```r
afs_validate(x, design = NULL, checks = c("identity","geometry","design",
             "estimability","support","missingness","spacing","confounding"),
             level = c("basic","full"), strict = FALSE)
```

**Arguments**

Trial/layout/design object, checks and validation depth.

**Input classes / contract**

`afs_data`, `AfsField`, `AfsDesign` or `AfsSpatialPlan`.

**Output classes / contract**

S3 `afs_validation`.

**Algorithm / scientific contract**

Run deterministic structural checks, rank/alias screening and geometry diagnostics. Return PASS/WARN/FAIL with suggested remediation; do not alter data.

**Backends and validation tier**

Native; optional `Matrix` rank diagnostics.

**Required validations**

All requested checks must be recognized; strict mode stops on FAIL.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Experimental-unit, treatment/genotype and blocking roles are insufficiently defined.
- `AFS_E_DESIGN_INCONSISTENT`: Declared roles or replication do not match the observed incidence structure.
- `AFS_W_SPATIAL_CONFOUNDING`: Treatment placement is strongly aligned with a spatial direction; spatial and treatment effects may be difficult to separate.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Detect duplicated plot coordinates in wheat.
2. Identify a treatment confounded with field rows.
3. Document 12% missing plots in an augmented soybean trial.

**Unit tests**

Every validation code, strict behavior, no mutation, deterministic ordering.

**Numerical / golden tests**

Known rank-deficient fixtures and estimable fixtures.

**Dependency policy stated in the function contract**

`Matrix`, `cli`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `Matrix`, `cli`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 6. `afs_plan()`

**Introduced:** 0.1.0  
**R file:** `R/plan.R`  
**Primary unit-test file:** `tests/testthat/test-plan.R`

**Purpose**

Freeze the intended scientific analysis before expensive fitting.

**Signature**

```r
afs_plan(data, design, goal = c("inference","prediction","selection","design"),
         genotype = c("auto","fixed","random"), spatial = c("auto","none","screen",
         "full"), variogram = c("auto","none"), uncertainty = c("none","bootstrap",
         "bayes"), candidates = NULL, seed = NULL, strict = TRUE, metadata = list())
```

**Arguments**

Canonical data/design, scientific goal, genotype role, spatial/variogram policy, uncertainty layer, explicit candidate list and seed.

**Input classes / contract**

`afs_data` + `AfsDesign`.

**Output classes / contract**

S7 `AfsSpatialPlan`.

**Algorithm / scientific contract**

Create a capability-aware candidate graph. Automatic routing is only planned here; no model is fitted. The plan hash changes if any scientific setting changes.

**Backends and validation tier**

Native capability registry.

**Required validations**

Requested candidates must be compatible with design, response family and installed/declared backends.

**Primary stable conditions**

- `AFS_E_BACKEND_CAPABILITY`: The requested scientific operation is not supported by the selected backend/capability tier.
- `AFS_E_DESIGN_UNDEFINED`: A design-aware plan cannot be frozen before field/design semantics are valid.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat genotype selection with random genotype and full spatial comparison.
2. Maize treatment inference with fixed treatment and spatial screening only.
3. Future-design evaluation using bootstrap uncertainty from a prior soybean trial.

**Unit tests**

Plan hash, capability refusal, seed validation, no side effects.

**Numerical / golden tests**

Candidate eligibility on frozen design fixtures.

**Dependency policy stated in the function contract**

Core only.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 7. `afs_capabilities()`

**Introduced:** 0.1.0  
**R file:** `R/capabilities.R`  
**Primary unit-test file:** `tests/testthat/test-capabilities.R`

**Purpose**

Return the canonical feature/backend registry and installed capability status.

**Signature**

```r
afs_capabilities(refresh = FALSE, python = FALSE, details = TRUE)
```

**Arguments**

Whether to refresh package/version detection and inspect optional Python engines.

**Input classes / contract**

None.

**Output classes / contract**

S3 `afs_capabilities` data frame/list.

**Algorithm / scientific contract**

Registry contains feature, engine, minimum policy, validation tier, response families, geometry support, installed version and readiness. It never installs software.

**Backends and validation tier**

Native inspection; `reticulate` only if `python=TRUE`.

**Required validations**

No failure for missing optional package; missing core dependencies are errors during package load.

**Primary stable conditions**

- `AFS_E_BACKEND_CAPABILITY`: An explicitly requested backend or feature name is unknown to the capability registry.
- `AFS_W_EXPERT_TIER`: The requested feature is available only through an advanced/expert validation tier.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Check whether SpATS is ready on a teaching workstation.
2. Inspect INLA availability before Bayesian SPDE fitting.
3. Check optional GSTools/scikit-gstat availability on a research machine.

**Unit tests**

Registry columns, missing-package status, stable feature IDs.

**Numerical / golden tests**

Version-comparison fixtures.

**Dependency policy stated in the function contract**

`utils`; optional `reticulate`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: `utils`.
- Optional CRAN `Suggests`: `reticulate`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 8. `afs_doctor()`

**Introduced:** 0.1.0  
**R file:** `R/capabilities.R`  
**Primary unit-test file:** `tests/testthat/test-capabilities.R`

**Purpose**

Diagnose whether the local installation can execute a requested plan.

**Signature**

```r
afs_doctor(plan = NULL, include_python = FALSE, verbose = TRUE)
```

**Arguments**

Optional `AfsSpatialPlan`, Python inspection flag and verbosity.

**Input classes / contract**

`AfsSpatialPlan` or NULL.

**Output classes / contract**

S3 `afs_doctor`.

**Algorithm / scientific contract**

Cross-reference plan requirements with capability registry, system requirements and package versions; emit install guidance without modifying the system.

**Backends and validation tier**

Native.

**Required validations**

Never auto-install; explicit status for INLA non-CRAN repository and compiled dependencies.

**Primary stable conditions**

- `AFS_E_BACKEND_CAPABILITY`: An explicitly requested backend or feature name is unknown to the capability registry.
- `AFS_W_EXPERT_TIER`: The requested feature is available only through an advanced/expert validation tier.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Preflight a SpATS + gstat workflow on Windows.
2. Check a full Bayesian plan before a workshop.
3. Audit a minimal CRAN-only installation.

**Unit tests**

Missing optional packages, version mismatch, no plan.

**Numerical / golden tests**

No numerical estimator.

**Dependency policy stated in the function contract**

Core; optional `reticulate`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `reticulate`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 9. `afs_field_map()`

**Introduced:** 0.1.0  
**R file:** `R/plot-field.R`  
**Primary unit-test file:** `tests/testthat/test-plot-field.R`

**Purpose**

Plot the fieldbook or any plot-level variable while retaining design geometry.

**Signature**

```r
afs_field_map(x, value = NULL, fill = NULL, label = NULL, show_design = TRUE,
              show_missing = TRUE, coord = c("grid","metric"), return_data = FALSE, ...)
```

**Arguments**

Trial/layout object, value/fill/labels and coordinate representation.

**Input classes / contract**

`afs_data`/`AfsField`.

**Output classes / contract**

`ggplot` when available and/or S3 `afs_map`.

**Algorithm / scientific contract**

Join plot geometry to selected variable and draw true cell layout; missing plots remain visible.

**Backends and validation tier**

`ggplot2` preferred; `desplot` adapter for compatible layouts.

**Required validations**

Reject duplicated cells; do not reorder physical neighbors by factor level.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: This visualization requires valid field coordinates or row/column positions.
- `AFS_E_DUPLICATE_CELL`: A field map cannot be constructed while multiple plots occupy the same declared location.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Raw wheat yield map.
2. Genotype assignment map for an alpha-lattice trial.
3. Missing-plot map after storm damage in maize.

**Unit tests**

Mapping variables, missing cells, coordinate orientation.

**Numerical / golden tests**

Pixel-independent data-layer snapshot on frozen field.

**Dependency policy stated in the function contract**

`ggplot2`; `desplot` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `ggplot2`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `desplot`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.2.0: Design-aware baselines and exploratory spatial diagnostics


### 10. `afs_heatmap()`

**Introduced:** 0.2.0  
**R file:** `R/plot-field.R`  
**Primary unit-test file:** `tests/testthat/test-plot-field.R`

**Purpose**

Create a diagnostic heatmap without implying a fitted spatial model.

**Signature**

```r
afs_heatmap(x, value, statistic = c("value","mean","residual"),
            scale = c("none","center","z"), show_data = TRUE, ...)
```

**Arguments**

Object, plot-level variable/statistic and optional scaling.

**Input classes / contract**

`afs_data` or fitted model with extractable residuals.

**Output classes / contract**

S3 `afs_map`/`ggplot`.

**Algorithm / scientific contract**

Map values to field cells. Standardization affects only displayed values and is recorded.

**Backends and validation tier**

`ggplot2`; optional `desplot`.

**Required validations**

Residual statistic requires a fitted model; scaling cannot overwrite stored values.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: This visualization requires valid field coordinates or row/column positions.
- `AFS_E_DUPLICATE_CELL`: A field map cannot be constructed while multiple plots occupy the same declared location.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Yield heatmap before modeling.
2. Residual heatmap after RCBD model.
3. Standardized plant-height heatmap for comparing two fields.

**Unit tests**

Scaling, residual extraction, no mutation.

**Numerical / golden tests**

Known standardized values.

**Dependency policy stated in the function contract**

`ggplot2`; `desplot` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `ggplot2`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `desplot`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 11. `afs_neighbor_map()`

**Introduced:** 0.2.0  
**R file:** `R/neighbors.R`  
**Primary unit-test file:** `tests/testthat/test-neighbors.R`

**Purpose**

Inspect the neighborhood graph implied by field geometry.

**Signature**

```r
afs_neighbor_map(x, neighbors = c("rook","queen","distance","k"),
                 distance = NULL, k = NULL, plot_id = NULL, return_graph = TRUE, ...)
```

**Arguments**

Field object, adjacency rule, radius or k and optional focal plot.

**Input classes / contract**

`AfsField`/`afs_layout`.

**Output classes / contract**

S3 map plus sparse adjacency matrix.

**Algorithm / scientific contract**

Build symmetric physical adjacency; distance mode uses metric coordinates and k mode records possible edge asymmetry before symmetrization.

**Backends and validation tier**

Native + `Matrix`.

**Required validations**

Positive distance/k; no self-neighbors; disconnected components reported.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: This visualization requires valid field coordinates or row/column positions.
- `AFS_E_DUPLICATE_CELL`: A field map cannot be constructed while multiple plots occupy the same declared location.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Four-neighbor wheat lattice.
2. Distance-based neighbors for irregular sugarcane plots.
3. Inspect neighbors of one soybean plot near a field edge.

**Unit tests**

Adjacency counts, symmetry, edge cases, holes.

**Numerical / golden tests**

Hand-verified small adjacency matrices.

**Dependency policy stated in the function contract**

`Matrix`, `ggplot2`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `Matrix`, `ggplot2`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 12. `afs_spatial_signal()`

**Introduced:** 0.2.0  
**R file:** `R/spatial-signal.R`  
**Primary unit-test file:** `tests/testthat/test-spatial-signal.R`

**Purpose**

Summarize evidence for residual spatial structure without automatically forcing a spatial model.

**Signature**

```r
afs_spatial_signal(x, model = NULL, variable = NULL,
                   tests = c("moran","variogram","trend","rowcol"),
                   permutations = 999, seed = NULL, alpha = 0.05, ...)
```

**Arguments**

Trial/model, target variable, diagnostic set, permutation count/seed.

**Input classes / contract**

`afs_data` or `afs_model`.

**Output classes / contract**

S3 `afs_spatial_signal`.

**Algorithm / scientific contract**

Default target is residuals from a design-aware baseline. Combine diagnostics descriptively; no omnibus p-value or automatic yes/no based on one test.

**Backends and validation tier**

Native + optional `spdep`; variogram through `gstat`.

**Required validations**

Raw-response analysis must be explicitly requested if a design model is available; permutations respect declared exchangeability where possible.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Residual spatial diagnosis requires a valid design-aware baseline or an explicitly declared exploratory raw-data target.
- `AFS_E_COORDINATE_INVALID`: Spatial diagnostics require valid coordinates.
- `AFS_W_NO_SPATIAL_SIGNAL`: The diagnostic does not show material residual spatial structure under the declared rule.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat RCBD residual spatial screening.
2. Check whether row effects explain maize residual pattern.
3. Confirm absence of material spatial signal in a well-blocked soybean trial.

**Unit tests**

Target selection, permutation reproducibility, no-spatial warning.

**Numerical / golden tests**

Type-I error/power simulation fixtures for Moran and trend screens.

**Dependency policy stated in the function contract**

`gstat`; `spdep` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`, `spdep`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 13. `afs_trend()`

**Introduced:** 0.2.0  
**R file:** `R/trend.R`  
**Primary unit-test file:** `tests/testthat/test-trend.R`

**Purpose**

Estimate large-scale directional trend for diagnosis and candidate generation.

**Signature**

```r
afs_trend(x, model = NULL, response = NULL, coordinates = c("rowcol","xy"),
          degree = c(1,2), smooth = FALSE, adjust_design = TRUE, ...)
```

**Arguments**

Data/model, coordinate system, polynomial degree or optional smoother and design-adjustment flag.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 trend object with fitted surface and diagnostics.

**Algorithm / scientific contract**

Fit design-adjusted polynomial trend by default; smoother route is diagnostic only until a formal spatial model is chosen.

**Backends and validation tier**

`stats::lm`; optional `mgcv`.

**Required validations**

Coordinates required; treatment/design terms cannot be silently omitted when `adjust_design=TRUE`.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Residual spatial diagnosis requires a valid design-aware baseline or an explicitly declared exploratory raw-data target.
- `AFS_E_COORDINATE_INVALID`: Spatial diagnostics require valid coordinates.
- `AFS_W_NO_SPATIAL_SIGNAL`: The diagnostic does not show material residual spatial structure under the declared rule.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. North-south fertility gradient in wheat.
2. Quadratic waterlogging bowl in rice field.
3. No detectable large-scale trend after blocks in maize.

**Unit tests**

Formula construction, coordinate scaling, adjustment behavior.

**Numerical / golden tests**

Recovery of known linear/quadratic simulated surfaces.

**Dependency policy stated in the function contract**

`stats`; `mgcv` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: `stats`.
- Optional CRAN `Suggests`: `mgcv`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 14. `afs_moran()`

**Introduced:** 0.2.0  
**R file:** `R/moran.R`  
**Primary unit-test file:** `tests/testthat/test-moran.R`

**Purpose**

Compute design-aware Moran diagnostics with explicit neighborhood assumptions.

**Signature**

```r
afs_moran(x, variable = NULL, model = NULL, weights = c("rook","queen",
          "distance","k"), permutations = 999, seed = NULL, alternative = "two.sided", ...)
```

**Arguments**

Data/model target, weight rule and permutation settings.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 diagnostic table.

**Algorithm / scientific contract**

Compute Moran's I on chosen target; permutation scheme and weight standardization are recorded.

**Backends and validation tier**

`spdep` preferred; native small-matrix fallback possible.

**Required validations**

At least three connected observations; constant target invalid; seed retained.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Residual spatial diagnosis requires a valid design-aware baseline or an explicitly declared exploratory raw-data target.
- `AFS_E_COORDINATE_INVALID`: Spatial diagnostics require valid coordinates.
- `AFS_W_NO_SPATIAL_SIGNAL`: The diagnostic does not show material residual spatial structure under the declared rule.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Residual Moran I in wheat.
2. Moran I on raw soil EC covariate for reconnaissance.
3. Compare rook vs distance weights in irregular sugarcane layout.

**Unit tests**

Constant vector, disconnected graph, seed, weight standardization.

**Numerical / golden tests**

Match `spdep::moran.test`/`moran.mc` on frozen fixtures.

**Dependency policy stated in the function contract**

`spdep` Suggests, `Matrix`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `Matrix`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `spdep`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 15. `afs_residual_map()`

**Introduced:** 0.2.0  
**R file:** `R/plot-residuals.R`  
**Primary unit-test file:** `tests/testthat/test-plot-residuals.R`

**Purpose**

Map residuals from fitted models on the original field geometry.

**Signature**

```r
afs_residual_map(model, type = c("conditional","marginal","pearson",
                 "standardized","dharma"), flag = NULL, ...)
```

**Arguments**

Fitted model, residual type and optional flag overlay.

**Input classes / contract**

`afs_model` or supported upstream model adapter.

**Output classes / contract**

S3 `afs_map`/`ggplot`.

**Algorithm / scientific contract**

Extract residuals through backend adapter, join by stable plot ID and map. No residual type is silently substituted.

**Backends and validation tier**

Adapters for lme4/nlme/glmmTMB/SpATS/sommer/georob/INLA; DHARMa optional.

**Required validations**

Model must preserve plot IDs; unsupported residual type gives capability error.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Residual spatial diagnosis requires a valid design-aware baseline or an explicitly declared exploratory raw-data target.
- `AFS_E_COORDINATE_INVALID`: Spatial diagnostics require valid coordinates.
- `AFS_W_NO_SPATIAL_SIGNAL`: The diagnostic does not show material residual spatial structure under the declared rule.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. RCBD residual map.
2. SpATS residual map.
3. DHARMa spatial residual map for disease counts.

**Unit tests**

Adapter extraction, ID join, unsupported type.

**Numerical / golden tests**

Residual vectors identical to upstream backend on frozen models.

**Dependency policy stated in the function contract**

`ggplot2`; optional backends.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `ggplot2`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `DHARMa`, `SpATS`, `georob`, `glmmTMB`, `lme4`, `nlme`, `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 16. `afs_fit_classical()`

**Introduced:** 0.2.0  
**R file:** `R/fit-baseline.R`  
**Primary unit-test file:** `tests/testthat/test-fit-baseline.R`

**Purpose**

Fit a classical design-based fixed-effects baseline where scientifically appropriate.

**Signature**

```r
afs_fit_classical(formula, data, design = NULL,
                  error = NULL, contrasts = NULL, na.action = na.exclude, ...)
```

**Arguments**

Formula, canonical data/design, optional explicit error strata and contrasts.

**Input classes / contract**

`afs_data` + optional `AfsDesign`.

**Output classes / contract**

S3 `afs_model` wrapping `lm`/`aov` result.

**Algorithm / scientific contract**

Construct design-consistent fixed-effects model; classical error strata only when design semantics support them.

**Backends and validation tier**

`stats::lm`/`aov`.

**Required validations**

Warn when classical single-error model is inconsistent with declared hierarchy; rank deficiency reported.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The baseline model cannot be fitted before experimental-unit/randomization roles are defined.
- `AFS_E_BACKEND_MISSING`: The explicitly selected fitting backend is not installed.
- `AFS_W_BOUNDARY_ESTIMATE`: One or more variance/correlation parameters are on or near a boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. RCBD maize ANOVA baseline.
2. Row-column fixed-block baseline for teaching.
3. Augmented trial baseline used only for reconnaissance.

**Unit tests**

Formula, design warnings, rank deficiency, missing rows.

**Numerical / golden tests**

Match base R coefficients/ANOVA on frozen balanced datasets.

**Dependency policy stated in the function contract**

Base R.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: `stats`.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 17. `afs_fit_mixed()`

**Introduced:** 0.2.0  
**R file:** `R/fit-baseline.R`  
**Primary unit-test file:** `tests/testthat/test-fit-baseline.R`

**Purpose**

Fit a design-aware non-spatial linear mixed model baseline.

**Signature**

```r
afs_fit_mixed(formula, random = NULL, data, design = NULL,
              engine = c("auto","lme4","nlme","sommer"),
              REML = TRUE, control = list(), ...)
```

**Arguments**

Fixed formula, random specification, data/design, backend, REML/ML and control.

**Input classes / contract**

`afs_data` + `AfsDesign`.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Translate design roles to backend formula only when unambiguous. Preserve backend fit and standardized extracts.

**Backends and validation tier**

`lme4`, `nlme`, `sommer`; auto chooses validated lightest compatible route.

**Required validations**

Random effects must correspond to declared design/grouping; singularity/convergence retained; no spatial term inserted.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The baseline model cannot be fitted before experimental-unit/randomization roles are defined.
- `AFS_E_BACKEND_MISSING`: The explicitly selected fitting backend is not installed.
- `AFS_W_BOUNDARY_ESTIMATE`: One or more variance/correlation parameters are on or near a boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat genotype random, block random.
2. Maize treatment fixed, block random.
3. P-rep soybean with genotype random and check effects fixed.

**Unit tests**

Backend routing, singular fits, formula translation.

**Numerical / golden tests**

Cross-engine coefficient/variance agreement on simple Gaussian fixtures.

**Dependency policy stated in the function contract**

`lme4`, `nlme`, `sommer` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `lme4`, `nlme`, `sommer`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 18. `afs_fit_baseline()`

**Introduced:** 0.2.0  
**R file:** `R/fit-baseline.R`  
**Primary unit-test file:** `tests/testthat/test-fit-baseline.R`

**Purpose**

Provide the canonical baseline against which spatial candidates are compared.

**Signature**

```r
afs_fit_baseline(data, design, formula = NULL, genotype = c("auto","fixed","random"),
                 engine = "auto", REML = TRUE, ...)
```

**Arguments**

Canonical data/design, optional formula override, genotype role and backend.

**Input classes / contract**

`afs_data` + `AfsDesign`.

**Output classes / contract**

S3 `afs_model` with `role='baseline'`.

**Algorithm / scientific contract**

Build the minimum defensible design-aware model from the design object, then fit through `afs_fit_classical()` or `afs_fit_mixed()` as appropriate.

**Backends and validation tier**

Native router to classical/mixed engines.

**Required validations**

Ambiguous design roles stop; automatic formula is printed and stored.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The baseline model cannot be fitted before experimental-unit/randomization roles are defined.
- `AFS_E_BACKEND_MISSING`: The explicitly selected fitting backend is not installed.
- `AFS_W_BOUNDARY_ESTIMATE`: One or more variance/correlation parameters are on or near a boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Baseline for wheat genotype selection.
2. Baseline for fixed fungicide treatments in RCBD.
3. Baseline for augmented breeding trial.

**Unit tests**

Formula generation and exact routing log.

**Numerical / golden tests**

Baseline estimates match direct low-level fit.

**Dependency policy stated in the function contract**

Depends on selected baseline engine.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.3.0: Extensive variography, directional structure, anisotropy and model ranking


### 19. `afs_variogram()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-empirical.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-empirical.R`

**Purpose**

Estimate an empirical variogram with complete pair/lag metadata.

**Signature**

```r
afs_variogram(x, variable = NULL, model = NULL, coordinates = c("auto","xy","rowcol"),
              estimator = c("matheron","cressie","modulus","backend"),
              cutoff = NULL, width = NULL, n_lags = NULL, cloud = FALSE,
              directional = FALSE, alpha = c(0,45,90,135), tol.hor = 22.5,
              backend = c("auto","gstat","geoR","scikit-gstat"), ...)
```

**Arguments**

Data/model target, coordinates, estimator, lag geometry, directional settings and backend.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 `afs_variogram`.

**Algorithm / scientific contract**

Default target is baseline residuals. Build empirical semivariance and pair counts; retain all lag definitions. Auto lag choices use field extent and pair support, not arbitrary fixed bins.

**Backends and validation tier**

`gstat` Tier 1; `geoR` Tier 1; scikit-gstat Tier 3 optional.

**Required validations**

Minimum informative pairs per lag; constant targets; duplicated coordinates; raw-response use recorded.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat baseline residual variogram.
2. Cressie estimator after suspected harvest-strip anomaly.
3. Metric-coordinate variogram for irregular sugarcane field.

**Unit tests**

Lag bins, pair counts, estimator routing, duplicates.

**Numerical / golden tests**

Match upstream empirical variograms under identical settings.

**Dependency policy stated in the function contract**

`gstat`, `geoR` Suggests; `reticulate` optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`, `reticulate`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 20. `afs_variogram_directional()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-empirical.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-empirical.R`

**Purpose**

Estimate directional variograms for anisotropy screening.

**Signature**

```r
afs_variogram_directional(x, variable = NULL, model = NULL,
                          alpha = c(0,45,90,135), tol.hor = 22.5,
                          bandwidth = NULL, cutoff = NULL, width = NULL,
                          coordinates = "auto", backend = "auto", ...)
```

**Arguments**

Target, azimuths, angular tolerance/bandwidth and lag settings.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 `afs_variogram` with direction field.

**Algorithm / scientific contract**

Compute separate empirical semivariograms by direction with common support diagnostics.

**Backends and validation tier**

`gstat` Tier 1; `geoR` adapter.

**Required validations**

Directions with inadequate pair support are retained as unavailable, not silently pooled.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Along-row vs across-row wheat variation.
2. Irrigation-direction anisotropy in maize.
3. Slope-direction anisotropy in sugarcane.

**Unit tests**

Directional pair allocation, low-support warnings.

**Numerical / golden tests**

Recover simulated anisotropy direction within tolerance.

**Dependency policy stated in the function contract**

`gstat`, `geoR`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 21. `afs_variogram_cloud()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-empirical.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-empirical.R`

**Purpose**

Inspect pairwise semivariance cloud and influential pairs.

**Signature**

```r
afs_variogram_cloud(x, variable = NULL, model = NULL, cutoff = NULL,
                    max_pairs = Inf, sample_pairs = FALSE, seed = NULL,
                    backend = "gstat", ...)
```

**Arguments**

Target, cutoff, optional pair subsampling and seed.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 `afs_variogram` cloud.

**Algorithm / scientific contract**

Compute pair distance/semivariance with plot IDs; optional deterministic subsampling is for visualization only.

**Backends and validation tier**

`gstat` preferred; native pair calculation fallback for small datasets.

**Required validations**

Sampling cannot be used for formal fit unless explicitly passed later; seed recorded.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Identify one extreme plot pair in wheat.
2. Inspect short-distance discontinuity after missing plots.
3. Compare raw and baseline-residual clouds.

**Unit tests**

Pair IDs, cutoff, reproducible sampling.

**Numerical / golden tests**

Hand-check pair distances/semivariances on 4-point fixture.

**Dependency policy stated in the function contract**

`gstat`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 22. `afs_variogram_candidates()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-models.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-models.R`

**Purpose**

Generate only mathematically/backend-admissible candidate variogram families for the stated target.

**Signature**

```r
afs_variogram_candidates(x = NULL, target = c("fit","kriging","simulation"),
                         families = "recommended", nested = FALSE,
                         backend = "auto", tier_max = 2, include_expert = FALSE)
```

**Arguments**

Optional empirical variogram, target use, family set, nested flag, backend and validation tier.

**Input classes / contract**

`afs_variogram` or NULL.

**Output classes / contract**

List of S7 `AfsVariogramSpec` objects.

**Algorithm / scientific contract**

Query a registry of family parameterization, positive-definiteness/domain restrictions, kriging admissibility and backend support. `recommended` is conservative.

**Backends and validation tier**

`gstat`, `geoR`; optional GSTools/scikit-gstat.

**Required validations**

Do not offer unbounded/intrinsic models for covariance-based prediction unless explicitly supported; expert families excluded from auto by default.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Recommended candidates for wheat kriging.
2. Include Cauchy/generalized Cauchy for an expert soil-gradient analysis.
3. Nested nugget + short-range + long-range candidates.

**Unit tests**

Registry completeness, target filtering, tier filtering.

**Numerical / golden tests**

Candidate specs reproduce backend model names/parameterizations.

**Dependency policy stated in the function contract**

Core registry; optional engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 23. `afs_variogram_fit()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-fit.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-fit.R`

**Purpose**

Fit one or many theoretical variogram/covariance models while retaining convergence and parameterization metadata.

**Signature**

```r
afs_variogram_fit(vgm, candidates = NULL, family = NULL,
                  method = c("wls","ols","ml","reml"), start = NULL,
                  bounds = NULL, anisotropy = NULL, backend = "auto",
                  control = list(), ...)
```

**Arguments**

Empirical variogram, candidate specs/family, fit criterion, starting values/bounds, anisotropy and backend.

**Input classes / contract**

`afs_variogram`.

**Output classes / contract**

S3 `afs_vgm_fit` or list thereof.

**Algorithm / scientific contract**

WLS/OLS uses empirical variogram; ML/REML routes to likelihood-capable engine using original data/residual target. Never compare WLS SSE to likelihood as if same criterion.

**Backends and validation tier**

`gstat` WLS; `geoR` ML/REML; `georob` optional; Python Tier 3.

**Required validations**

Positive variance/range where required; singular/boundary fits flagged; failed candidates retained with status.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Fit spherical/exponential/Matérn to wheat residuals.
2. REML Matérn fit in irregular sugarcane field.
3. Anisotropic exponential fit after directional screening.

**Unit tests**

Start/bounds, failure retention, parameter conversions.

**Numerical / golden tests**

Recover known simulated parameters; cross-backend prediction equivalence rather than raw parameter equality when parameterizations differ.

**Dependency policy stated in the function contract**

`gstat`, `geoR`, `georob` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `georob`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 24. `afs_variogram_nested()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-models.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-models.R`

**Purpose**

Construct an explicit nested variogram specification.

**Signature**

```r
afs_variogram_nested(..., components, nugget = TRUE,
                     constraints = NULL, backend = "gstat")
```

**Arguments**

Component specifications, nugget policy and optional parameter constraints.

**Input classes / contract**

Variogram specs/components.

**Output classes / contract**

S7 `AfsVariogramSpec`.

**Algorithm / scientific contract**

Combine nested structures only when backend and target support them; retain component labels and interpretation.

**Backends and validation tier**

`gstat` Tier 2; `GSTools` Tier 3.

**Required validations**

At least one structured component; no duplicate unnamed components; constraints dimension checked.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Nugget + short-range wheel-track + long-range fertility gradient.
2. Two-scale soil moisture variation in sugarcane.
3. Expert nested model for a large multi-block breeding field.

**Unit tests**

Component construction, serialization, backend capability.

**Numerical / golden tests**

Simulated covariance positive semidefinite on test coordinates.

**Dependency policy stated in the function contract**

`gstat`; optional `reticulate`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`, `reticulate`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 25. `afs_anisotropy()`

**Introduced:** 0.3.0  
**R file:** `R/anisotropy.R`  
**Primary unit-test file:** `tests/testthat/test-anisotropy.R`

**Purpose**

Estimate or compare geometric anisotropy settings without assuming anisotropy is present.

**Signature**

```r
afs_anisotropy(x, method = c("directional","likelihood","cv"),
               angles = seq(0,165,15), ratios = c(1,1.5,2,3,4),
               model = NULL, backend = "auto", seed = NULL, ...)
```

**Arguments**

Empirical/directional variogram or model target, method, candidate angles/ratios and covariance family.

**Input classes / contract**

`afs_variogram`/`afs_model`.

**Output classes / contract**

S3 anisotropy result plus `AfsVariogramSpec` update.

**Algorithm / scientific contract**

Directional method uses range/sill contrasts; likelihood/CV methods compare rotated-scaled candidate fits. Isotropy remains a candidate.

**Backends and validation tier**

`gstat`, `geoR`; GSTools optional.

**Required validations**

Angle/ratio support; insufficient directional pairs; ratio >=1 by convention and reciprocal orientation normalized.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Directional pair support is insufficient to estimate anisotropy.
- `AFS_E_COORDINATE_UNITS`: Anisotropy fitting requires coherent coordinate units.
- `AFS_W_VARIOGRAM_UNSTABLE`: Anisotropy parameters are not stable across directions/resamples.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Cultivation-row anisotropy in wheat.
2. Irrigation-channel anisotropy in maize.
3. Confirm isotropy in randomized soybean trial.

**Unit tests**

Normalization, isotropic candidate, low support.

**Numerical / golden tests**

Recover simulated angle/ratio within predeclared tolerance.

**Dependency policy stated in the function contract**

`gstat`, `geoR`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 26. `afs_variogram_rank()`

**Introduced:** 0.3.0  
**R file:** `R/variogram-rank.R`  
**Primary unit-test file:** `tests/testthat/test-variogram-rank.R`

**Purpose**

Rank variogram candidates using multiple defensible criteria and preserve model-selection uncertainty.

**Signature**

```r
afs_variogram_rank(fits, data = NULL,
                   criteria = c("convergence","cv_rmse","cv_mae","bias",
                     "std_error","coverage","aicc","bic","residual_spatial",
                     "bootstrap_stability","complexity"),
                   selection = c("pareto","cv_first","likelihood_first","weighted"),
                   weights = NULL, tolerance = list(), return_all = TRUE, ...)
```

**Arguments**

Fitted candidates, optional original data, criteria, selection rule, user weights only for weighted mode and tolerances.

**Input classes / contract**

`afs_vgm_fit` list.

**Output classes / contract**

S3 `afs_vgm_rank`.

**Algorithm / scientific contract**

Filter failed/inadmissible models; compute criteria only when comparable; default Pareto set followed by CV and parsimony tie-breaks. No hidden weighted sum.

**Backends and validation tier**

Native orchestration; `gstat`/`geoR` CV as available.

**Required validations**

AIC/AICc/BIC only among fits with comparable likelihood/data; missing criterion is NA not worst rank; weighted mode requires explicit weights.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Choose among Matérn/stable/exponential in wheat.
2. Show equivalent spherical and exponential candidates in maize.
3. Rank anisotropic candidates with bootstrap stability.

**Unit tests**

Comparability guards, Pareto logic, explicit weights, tie handling.

**Numerical / golden tests**

Simulation study of family recovery and selection frequencies.

**Dependency policy stated in the function contract**

Depends on fitting/CV backends.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.4.0: Kriging and likelihood-based geostatistical prediction


### 27. `afs_krige()`

**Introduced:** 0.4.0  
**R file:** `R/kriging.R`  
**Primary unit-test file:** `tests/testthat/test-kriging.R`

**Purpose**

Perform point kriging with explicit separation between spatial-process prediction and treatment/genotype inference.

**Signature**

```r
afs_krige(x, model, newdata = NULL,
          type = c("ordinary","simple","universal"),
          target = c("spatial_process","residual","response"),
          trend = NULL, beta = NULL, nmax = Inf, maxdist = Inf,
          allow_response_kriging = FALSE, backend = "gstat", ...)
```

**Arguments**

Data/residual target, fitted variogram/covariance model, prediction locations, kriging type/target, trend and neighborhood restrictions.

**Input classes / contract**

`afs_data`/`afs_model` + `afs_vgm_fit`.

**Output classes / contract**

S3 `afs_kriging`.

**Algorithm / scientific contract**

Translate validated covariance model to backend, solve kriging system, return prediction and kriging variance. Raw-response kriging is blocked by default when design/treatment structure exists.

**Backends and validation tier**

`gstat` Tier 1; `geoR` Tier 1; GSTools/PyKrige Tier 3.

**Required validations**

Prediction coordinates valid; model admissible; simple kriging requires known mean/beta; response target requires explicit opt-in and warning.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Predict residual field between wheat plots.
2. Universal kriging with a measured elevation drift.
3. Expert response kriging for a non-experimental soil-property field embedded in trial metadata.

**Unit tests**

Target guard, simple-mean requirement, neighborhood settings.

**Numerical / golden tests**

Cross-backend predictions on textbook/frozen fixtures; kriging variance nonnegative.

**Dependency policy stated in the function contract**

`gstat`, `geoR`; Python optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 28. `afs_krige_cv()`

**Introduced:** 0.4.0  
**R file:** `R/kriging-cv.R`  
**Primary unit-test file:** `tests/testthat/test-kriging-cv.R`

**Purpose**

Cross-validate spatial predictions without relying on training-fit SSE.

**Signature**

```r
afs_krige_cv(x, model, folds = c("loo","kfold","spatial_block"),
             k = 5, block = NULL, seed = NULL,
             metrics = c("rmse","mae","bias","mspe","coverage","std_error"),
             backend = "auto", ...)
```

**Arguments**

Data, covariance model, fold strategy, k/block specification, seed and metrics.

**Input classes / contract**

`afs_data`/residual target + `afs_vgm_fit`.

**Output classes / contract**

S3 CV table.

**Algorithm / scientific contract**

LOO uses backend CV where exact; k-fold and spatial-block refit model as required. Return fold assignment to permit reproducibility.

**Backends and validation tier**

`gstat::krige.cv`, `geoR::xvalid`; native fold orchestration.

**Required validations**

Spatial block CV requires valid blocks; fold leakage checked; seed retained.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. LOO CV for wheat variogram families.
2. Spatial-block CV to avoid optimistic local interpolation.
3. K-fold CV in an irregular sugarcane field.

**Unit tests**

Fold reproducibility, metric formulas, leakage guard.

**Numerical / golden tests**

Known prediction errors and coverage on simulation fixtures.

**Dependency policy stated in the function contract**

`gstat`, `geoR`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 29. `afs_krige_surface()`

**Introduced:** 0.4.0  
**R file:** `R/kriging.R`  
**Primary unit-test file:** `tests/testthat/test-kriging.R`

**Purpose**

Create a prediction surface constrained to the field support.

**Signature**

```r
afs_krige_surface(x, model, grid = NULL, resolution = NULL, mask = "field",
                  type = "ordinary", target = "spatial_process",
                  extrapolate = FALSE, ...)
```

**Arguments**

Data/model, grid or resolution, mask, kriging type/target and extrapolation policy.

**Input classes / contract**

Canonical field + covariance fit.

**Output classes / contract**

S3 `afs_kriging` with grid/surface.

**Algorithm / scientific contract**

Generate prediction grid from field polygon/cells, call `afs_krige`, retain mask and uncertainty layer.

**Backends and validation tier**

`gstat`; optional `sf`/`terra` export.

**Required validations**

Extrapolation outside field disabled by default; resolution must be positive.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Smooth residual fertility surface in wheat field.
2. Kriged soil EC surface over maize trial.
3. Uncertainty map for an irregular sugarcane field.

**Unit tests**

Grid generation, mask, no extrapolation.

**Numerical / golden tests**

Surface values agree with direct point predictions at coincident locations.

**Dependency policy stated in the function contract**

`gstat`; `sf`, `terra` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`, `sf`, `terra`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 30. `afs_krige_block()`

**Introduced:** 0.4.0  
**R file:** `R/kriging.R`  
**Primary unit-test file:** `tests/testthat/test-kriging.R`

**Purpose**

Perform block kriging for plot/management-zone support rather than point support.

**Signature**

```r
afs_krige_block(x, model, blocks, discretization = NULL,
                type = c("ordinary","universal"), target = "spatial_process",
                backend = "gstat", ...)
```

**Arguments**

Data/model, block polygons or dimensions, discretization and kriging type.

**Input classes / contract**

Spatial target + covariance fit.

**Output classes / contract**

S3 `afs_kriging`.

**Algorithm / scientific contract**

Use backend block kriging with explicit support/discretization metadata.

**Backends and validation tier**

`gstat` Tier 2.

**Required validations**

Blocks valid/nonempty; target support documented; avoid interpreting block prediction as plot treatment effect.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Average residual fertility over future wheat blocks.
2. Block-predict soil property for irrigation zones.
3. Compare point vs plot-area prediction uncertainty.

**Unit tests**

Block geometry, discretization, support metadata.

**Numerical / golden tests**

Known regular-block fixture and variance monotonicity checks.

**Dependency policy stated in the function contract**

`gstat`; `sf` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`, `sf`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 31. `afs_regression_krige()`

**Introduced:** 0.4.0  
**R file:** `R/kriging.R`  
**Primary unit-test file:** `tests/testthat/test-kriging.R`

**Purpose**

Combine a mean/trend model with kriging of residual spatial structure.

**Signature**

```r
afs_regression_krige(formula, data, model = NULL, newdata,
                     residual_model = "auto", backend = "gstat",
                     return_components = TRUE, ...)
```

**Arguments**

Mean formula, data, optional fitted covariance model, prediction data and residual model policy.

**Input classes / contract**

`afs_data` and covariates.

**Output classes / contract**

S3 `afs_kriging` with mean + spatial components.

**Algorithm / scientific contract**

Fit or accept mean model, variogram residuals, krige residual component, then combine predictions. Treatment/genotype terms are never used as spatial covariates without explicit formula.

**Backends and validation tier**

`stats` + `gstat`; georob optional.

**Required validations**

Newdata must contain mean-model covariates; no treatment leakage.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Yield prediction using elevation covariate plus residual kriging.
2. Soil EC covariate adjustment in sugarcane.
3. Canopy-temperature covariate plus residual spatial trend in wheat.

**Unit tests**

Component sums, covariate checks, leakage guard.

**Numerical / golden tests**

Simulated trend + GP recovery and cross-validation.

**Dependency policy stated in the function contract**

`gstat`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: `stats`.
- Optional CRAN `Suggests`: `georob`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 32. `afs_cokrige()`

**Introduced:** 0.4.0  
**R file:** `R/cokriging.R`  
**Primary unit-test file:** `tests/testthat/test-cokriging.R`

**Purpose**

Support multivariable cokriging when cross-covariance information is scientifically meaningful.

**Signature**

```r
afs_cokrige(primary, secondary, coordinates, newdata, models = NULL,
            cross_variogram = "auto", fit_lmc = TRUE,
            backend = "gstat", ...)
```

**Arguments**

Primary/secondary variables, coordinates, prediction points, direct/cross variogram models and LMC fit policy.

**Input classes / contract**

Tabular/spatial data.

**Output classes / contract**

S3 `afs_kriging`.

**Algorithm / scientific contract**

Estimate direct/cross variograms and fit a linear model of coregionalization when requested; predict with full covariance structure.

**Backends and validation tier**

`gstat` Tier 2.

**Required validations**

Variables must be co-located or matching rules explicit; positive-definite LMC required.

**Primary stable conditions**

- `AFS_E_KRIGING_TARGET`: Raw-response kriging is disabled by default when it can remove treatment/genotype signal; use a residual/latent target or explicitly justify override.
- `AFS_E_VARIOGRAM_INVALID`: The fitted covariance/variogram is not admissible for the requested kriging operation.
- `AFS_W_EXTRAPOLATION`: Prediction locations extend materially beyond observed spatial support.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Yield with dense soil EC secondary variable.
2. Grain protein aided by canopy reflectance.
3. Soil moisture primary with elevation secondary variable.

**Unit tests**

Variable alignment, LMC validity, missingness.

**Numerical / golden tests**

Simulated bivariate GP cross-prediction benchmark.

**Dependency policy stated in the function contract**

`gstat`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 33. `afs_fit_geostat()`

**Introduced:** 0.4.0  
**R file:** `R/fit-geostat.R`  
**Primary unit-test file:** `tests/testthat/test-fit-geostat.R`

**Purpose**

Fit a joint mean/design model with continuous-space correlated residuals.

**Signature**

```r
afs_fit_geostat(formula, data, design = NULL,
                covariance = c("exponential","gaussian","spherical","matern","cauchy"),
                nugget = TRUE, anisotropy = NULL, method = c("reml","ml"),
                engine = c("auto","nlme","georob","geoR"), ...)
```

**Arguments**

Fixed formula, data/design, covariance family, nugget/anisotropy, likelihood method and engine.

**Input classes / contract**

`afs_data` + `AfsDesign`.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Fit fixed/design structure and spatial covariance jointly where backend permits. This is distinct from two-stage kriging.

**Backends and validation tier**

`nlme` Tier 1 for several correlations; `georob` Tier 2; `geoR` Tier 2.

**Required validations**

Coordinate uniqueness; comparable likelihood method; genotype random effects may require a backend with mixed-effect support or separate model family.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_INVALID`: The covariance family or parameterization is unsupported/invalid for likelihood fitting.
- `AFS_E_BACKEND_MISSING`: No requested geostatistical backend is available.
- `AFS_W_BOUNDARY_ESTIMATE`: A covariance parameter is on or near the admissible boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Fixed genotype effects + exponential residual covariance in wheat.
2. Treatment model + Gaussian covariance in maize.
3. Resistant georob sensitivity fit for sugarcane.

**Unit tests**

Backend family capability, ML/REML, anisotropy.

**Numerical / golden tests**

Cross-engine predictions/likelihood on simple Gaussian fixtures.

**Dependency policy stated in the function contract**

`nlme`, `georob`, `geoR` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `georob`, `nlme`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.5.0: Row-column, AR1×AR1, P-splines, SPDE and spatial GLMM models


### 34. `afs_fit_rowcol()`

**Introduced:** 0.5.0  
**R file:** `R/fit-rowcol.R`  
**Primary unit-test file:** `tests/testthat/test-fit-rowcol.R`

**Purpose**

Fit explicit row and column effects before escalating to correlated residuals.

**Signature**

```r
afs_fit_rowcol(formula, data, design = NULL,
               row = "row", col = "col",
               row_effect = c("random","fixed","none"),
               col_effect = c("random","fixed","none"),
               engine = c("auto","lme4","sommer"), ...)
```

**Arguments**

Model formula, data/design, row/column fields, effect roles and backend.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Add row/column terms as declared; preserve baseline terms. This tests structured extraneous variation without assuming smooth correlation.

**Backends and validation tier**

`lme4`, `sommer`.

**Required validations**

Row/column cannot duplicate block terms without an estimable parameterization; levels need support.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Random rows/columns in wheat breeding trial.
2. Fixed harvest strips plus random blocks in maize.
3. Compare row-only vs row+column in soybean.

**Unit tests**

Formula translation, confounding, sparse levels.

**Numerical / golden tests**

Variance recovery in simulated row/column effects.

**Dependency policy stated in the function contract**

`lme4`, `sommer` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `lme4`, `sommer`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 35. `afs_fit_ar1()`

**Introduced:** 0.5.0  
**R file:** `R/fit-ar1.R`  
**Primary unit-test file:** `tests/testthat/test-fit-ar1.R`

**Purpose**

Fit one-dimensional AR1 residual dependence along a declared field axis.

**Signature**

```r
afs_fit_ar1(formula, data, axis = c("row","col"), coordinate = NULL,
            group = NULL, rho = NULL, estimate_rho = TRUE,
            engine = c("auto","nlme","glmmTMB","INLA"), ...)
```

**Arguments**

Formula, axis/coordinate, optional grouping, fixed/estimated rho and engine.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Order observations along axis within grouping, fit AR1 covariance and retain spacing assumptions.

**Backends and validation tier**

`nlme` Tier 1; `glmmTMB` Tier 2; INLA Tier 2.

**Required validations**

Ordered discrete spacing required for AR1; irregular metric distance routes to continuous correlation rather than AR1.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Along-row correlation in wheat.
2. Across-column irrigation correlation in maize.
3. Separate AR1 within blocks in a long field.

**Unit tests**

Ordering, rho bounds, irregular-spacing guard.

**Numerical / golden tests**

Recover rho across simulation grid; match upstream engine.

**Dependency policy stated in the function contract**

`nlme`, `glmmTMB`, `INLA` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `glmmTMB`, `nlme`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 36. `afs_ar1xar1()`

**Introduced:** 0.5.0  
**R file:** `R/ar1xar1-spec.R`  
**Primary unit-test file:** `tests/testthat/test-ar1xar1-spec.R`

**Purpose**

Construct a formal separable AR1×AR1 model specification without fitting it.

**Signature**

```r
afs_ar1xar1(row = "row", col = "col", rho_row = NULL, rho_col = NULL,
            estimate = c("both","row","col","none"), nugget = TRUE,
            backend = c("auto","INLA","sommer_profile","asreml"))
```

**Arguments**

Row/column fields, starting/fixed correlations, estimation policy, nugget and backend.

**Input classes / contract**

Column names/settings.

**Output classes / contract**

S7 `AfsModelSpec`.

**Algorithm / scientific contract**

Create validated covariance spec with explicit row/column order and parameter bounds.

**Backends and validation tier**

INLA Tier 2; custom sommer-profile Tier 2 after validation; ASReml Tier 3 optional.

**Required validations**

Absolute rho < 1 for fixed values; backend availability checked at fit time.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. AR1×AR1 candidate for wheat grid.
2. Fix column rho from prior calibration and estimate row rho.
3. ASReml comparison spec for local validation.

**Unit tests**

Property validation, serialization, bounds.

**Numerical / golden tests**

Construct Kronecker correlation and eigenvalue positivity.

**Dependency policy stated in the function contract**

`S7`; optional engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: `S7`.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 37. `afs_fit_ar1xar1()`

**Introduced:** 0.5.0  
**R file:** `R/fit-ar1xar1.R`  
**Primary unit-test file:** `tests/testthat/test-fit-ar1xar1.R`

**Purpose**

Fit a separable row-by-column correlation model with design effects retained.

**Signature**

```r
afs_fit_ar1xar1(formula, data, design = NULL, spec = afs_ar1xar1(),
                 engine = NULL, method = c("reml","bayes"), control = list(), ...)
```

**Arguments**

Formula, data/design, AR1×AR1 spec, engine/method and controls.

**Input classes / contract**

`afs_data` + `AfsDesign` + `AfsModelSpec`.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Use validated engine. `sommer_profile` profiles rho parameters externally and refits variance components at each candidate; INLA uses its latent/correlation formulation; ASReml adapter is optional.

**Backends and validation tier**

INLA Tier 2; sommer-profile Tier 2; ASReml Tier 3.

**Required validations**

Complete ordered grid or explicit missing-cell representation; rho boundary and Hessian/profile diagnostics mandatory.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat breeding AR1×AR1 fit.
2. Compare AR1×AR1 with SpATS in maize.
3. Validate open-source fit against licensed ASReml locally.

**Unit tests**

Grid, missing cells, boundary rho, engine routing.

**Numerical / golden tests**

Parameter recovery and prediction/BLUP agreement on frozen simulations.

**Dependency policy stated in the function contract**

`sommer`, `INLA`; optional `asreml`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend); asreml (licensed optional expert backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 38. `afs_ar1xar1_profile()`

**Introduced:** 0.5.0  
**R file:** `R/fit-ar1xar1.R`  
**Primary unit-test file:** `tests/testthat/test-fit-ar1xar1.R`

**Purpose**

Profile the two AR1 correlation parameters for identifiability and numerical stability.

**Signature**

```r
afs_ar1xar1_profile(model_or_spec, data = NULL,
                    rho_row = seq(-0.9,0.9,0.1),
                    rho_col = seq(-0.9,0.9,0.1),
                    refine = TRUE, parallel = FALSE, ...)
```

**Arguments**

Fitted model/spec, candidate grids, refinement and parallel policy.

**Input classes / contract**

`afs_model` or `AfsModelSpec`.

**Output classes / contract**

S3 profile table/surface.

**Algorithm / scientific contract**

Evaluate profile objective over admissible rho grid, optionally refine near optimum; preserve failures.

**Backends and validation tier**

sommer-profile/native orchestration; future parallel optional.

**Required validations**

Do not interpret flat profiles as precise estimates; grid bounds recorded.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Diagnose weak row correlation in wheat.
2. Detect boundary column correlation after irrigation artifact.
3. Compare coarse and refined profiles.

**Unit tests**

Grid boundaries, failure retention, refinement.

**Numerical / golden tests**

Known synthetic profile minimum.

**Dependency policy stated in the function contract**

`sommer`; `future.apply` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `future`, `future.apply`, `sommer`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 39. `afs_ar1xar1_diagnose()`

**Introduced:** 0.5.0  
**R file:** `R/fit-ar1xar1.R`  
**Primary unit-test file:** `tests/testthat/test-fit-ar1xar1.R`

**Purpose**

Diagnose whether an AR1×AR1 fit is estimable and materially improves residual structure.

**Signature**

```r
afs_ar1xar1_diagnose(model, profile = NULL,
                     checks = c("boundary","profile","residual","conditioning","prediction"))
```

**Arguments**

Fitted model, optional profile and check set.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 diagnostic result.

**Algorithm / scientific contract**

Inspect rho boundaries, profile curvature, residual maps/variograms, conditioning and predictive metrics.

**Backends and validation tier**

Native + diagnostic adapters.

**Required validations**

Unsupported check returns capability warning; never silently declares success.

**Primary stable conditions**

- `AFS_E_AR1_GRID`: AR1/AR1×AR1 requires an ordered lattice with valid row/column spacing and an explicit missing-cell representation.
- `AFS_E_DESIGN_UNDEFINED`: The lattice residual structure cannot replace unmodeled design/randomization terms.
- `AFS_W_BOUNDARY_ESTIMATE`: An AR correlation estimate/profile optimum is at or near ±1 or another configured boundary.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Flat rho profile in a small wheat trial.
2. Residual row pattern after AR1×AR1 fit.
3. Compare conditioning with and without nugget.

**Unit tests**

Boundary thresholds, check outputs.

**Numerical / golden tests**

Simulation fixtures with identifiable and non-identifiable rho.

**Dependency policy stated in the function contract**

Depends on fit engine.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 40. `afs_fit_spats()`

**Introduced:** 0.5.0  
**R file:** `R/fit-spats.R`  
**Primary unit-test file:** `tests/testthat/test-fit-spats.R`

**Purpose**

Fit 2D penalized-spline field-trial models through SpATS.

**Signature**

```r
afs_fit_spats(response, genotype, data, design = NULL,
              genotype_as = c("fixed","random"), row = "row", col = "col",
              random = NULL, fixed = NULL, spatial = c("SAP","PSANOVA"),
              nseg = NULL, degree = 3, nest.div = 2, control = list(), ...)
```

**Arguments**

Response/genotype roles, data/design, fixed/random terms and SpATS spatial basis controls.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_model` wrapping SpATS fit.

**Algorithm / scientific contract**

Translate roles to `SpATS::SpATS`; preserve spatial surface, effective dimensions and genotype inference.

**Backends and validation tier**

`SpATS` Tier 1.

**Required validations**

Numeric row/column coordinates; genotype role explicit; basis settings validated against field dimensions.

**Primary stable conditions**

- `AFS_E_BACKEND_MISSING`: `SpATS` is required for this requested backend/result and is not installed.
- `AFS_E_COORDINATE_INVALID`: SpATS field modeling requires valid row/column or position variables.
- `AFS_W_SPATIAL_CONFOUNDING`: The fitted smooth may be difficult to distinguish from treatment/genotype layout.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Random-genotype wheat trial.
2. Fixed treatment maize spatial correction.
3. Large breeding field using PSANOVA decomposition.

**Unit tests**

Adapter formula/roles, coordinate types, extraction.

**Numerical / golden tests**

Compare fitted values/heritability/effective dimension to direct SpATS call.

**Dependency policy stated in the function contract**

`SpATS` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 41. `afs_spatial_trend()`

**Introduced:** 0.5.0  
**R file:** `R/extract-spatial.R`  
**Primary unit-test file:** `tests/testthat/test-extract-spatial.R`

**Purpose**

Extract fitted spatial trend components from supported spatial models.

**Signature**

```r
afs_spatial_trend(model, grid = NULL, component = c("total","smooth","row","col"),
                  se = FALSE, ...)
```

**Arguments**

Fitted model, grid/component and uncertainty flag.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_map`/surface table.

**Algorithm / scientific contract**

Backend-specific extractor standardizes coordinates and components without recomputation.

**Backends and validation tier**

SpATS Tier 1; INLA/geostat adapters as supported.

**Required validations**

Requested component must exist; uncertainty only when backend provides defensible values.

**Primary stable conditions**

- `AFS_E_BACKEND_MISSING`: `SpATS` is required for this requested backend/result and is not installed.
- `AFS_E_COORDINATE_INVALID`: SpATS field modeling requires valid row/column or position variables.
- `AFS_W_SPATIAL_CONFOUNDING`: The fitted smooth may be difficult to distinguish from treatment/genotype layout.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. SpATS total trend in wheat.
2. Row component in PSANOVA decomposition.
3. SPDE posterior mean surface.

**Unit tests**

Component mapping, grid.

**Numerical / golden tests**

Extracts equal upstream objects.

**Dependency policy stated in the function contract**

Selected backend.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 42. `afs_effective_dimension()`

**Introduced:** 0.5.0  
**R file:** `R/extract-spatial.R`  
**Primary unit-test file:** `tests/testthat/test-extract-spatial.R`

**Purpose**

Extract effective-dimension diagnostics from spline models.

**Signature**

```r
afs_effective_dimension(model, component = NULL, standardized = TRUE)
```

**Arguments**

Supported fitted model, optional component and scaling.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

Data frame.

**Algorithm / scientific contract**

Use upstream effective-dimension definitions; no generic substitute for models without such a quantity.

**Backends and validation tier**

`SpATS` Tier 1.

**Required validations**

Unsupported backend returns capability error rather than invented metric.

**Primary stable conditions**

- `AFS_E_BACKEND_MISSING`: `SpATS` is required for this requested backend/result and is not installed.
- `AFS_E_COORDINATE_INVALID`: SpATS field modeling requires valid row/column or position variables.
- `AFS_W_SPATIAL_CONFOUNDING`: The fitted smooth may be difficult to distinguish from treatment/genotype layout.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Genetic effective dimension in random-genotype wheat.
2. Spatial smooth ED to assess complexity.
3. Compare SAP and PSANOVA component ED.

**Unit tests**

Extractor availability and labels.

**Numerical / golden tests**

Exact agreement with SpATS.

**Dependency policy stated in the function contract**

`SpATS`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 43. `afs_fit_spde()`

**Introduced:** 0.5.0  
**R file:** `R/fit-spde.R`  
**Primary unit-test file:** `tests/testthat/test-fit-spde.R`

**Purpose**

Fit a continuous-space Matérn field via the SPDE/INLA framework.

**Signature**

```r
afs_fit_spde(formula, data, design = NULL, coordinates = c("x","y"),
             mesh = NULL, prior_range = NULL, prior_sigma = NULL,
             family = "gaussian", engine = "INLA", control = list(), ...)
```

**Arguments**

Formula, data/design, coordinates/mesh, PC-prior settings, response family and INLA controls.

**Input classes / contract**

`afs_data` + `AfsDesign`.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Construct or accept mesh, build SPDE Matérn latent field, include design/genotype effects, fit INLA and retain marginal posteriors/mesh diagnostics.

**Backends and validation tier**

`INLA` Tier 2.

**Required validations**

Coordinate CRS/scale documented; mesh quality; priors required/defaults explicit; response-family support capability-gated.

**Primary stable conditions**

- `AFS_E_BACKEND_MISSING`: The INLA backend is not installed/configured.
- `AFS_E_COORDINATE_INVALID`: SPDE construction requires valid coordinates and scale.
- `AFS_W_EXPERT_TIER`: SPDE fitting is an advanced validation-tier route and retains prior/mesh metadata.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Irregular wheat field with Matérn surface.
2. Large maize trial with metric coordinates.
3. Binomial disease incidence with spatial latent field.

**Unit tests**

Mesh construction, priors, family routing, coordinate scale.

**Numerical / golden tests**

Simulated Matérn parameter/prediction recovery and comparison to published INLA examples.

**Dependency policy stated in the function contract**

`INLA`, optional `sf`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `sf`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 44. `afs_fit_spatial_glmm()`

**Introduced:** 0.5.0  
**R file:** `R/fit-spatial-glmm.R`  
**Primary unit-test file:** `tests/testthat/test-fit-spatial-glmm.R`

**Purpose**

Extend spatial field analysis to counts, proportions and other non-Gaussian responses.

**Signature**

```r
afs_fit_spatial_glmm(formula, data, design = NULL, family,
                     spatial = c("exp","gau","mat","ar1","spde"),
                     coordinates = NULL, engine = c("auto","glmmTMB","INLA"),
                     control = list(), ...)
```

**Arguments**

Formula, data/design, response family, spatial structure, coordinates and engine.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_model`.

**Algorithm / scientific contract**

Route to supported covariance/family combination and retain link-scale and response-scale predictions.

**Backends and validation tier**

`glmmTMB` Tier 2; `INLA` Tier 2.

**Required validations**

Family/structure capability check; binomial denominators required; count nonnegativity; experimental features retained.

**Primary stable conditions**

- `AFS_E_BACKEND_CAPABILITY`: The requested response family × spatial covariance combination is unsupported.
- `AFS_E_BACKEND_MISSING`: No backend supporting the requested non-Gaussian spatial model is installed.
- `AFS_W_EXPERT_TIER`: Some backend covariance structures are experimental/advanced and are not eligible for default auto-selection.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Disease counts with Matérn-like correlation.
2. Binomial emergence across maize plots.
3. Pest counts with row AR1 structure.

**Unit tests**

Family validation, backend routing, residual adapter.

**Numerical / golden tests**

Simulation calibration, DHARMa or posterior predictive diagnostics as applicable.

**Dependency policy stated in the function contract**

`glmmTMB`, `INLA`; `DHARMa` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `DHARMa`, `glmmTMB`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.6.0: Model portfolio, precision gain, BLUE/BLUP, PEV/SED and heritability


### 45. `afs_compare()`

**Introduced:** 0.6.0  
**R file:** `R/compare.R`  
**Primary unit-test file:** `tests/testthat/test-compare.R`

**Purpose**

Compare classical, mixed and spatial paradigms without reducing the decision to one p-value or AIC.

**Signature**

```r
afs_compare(..., baseline = NULL,
            criteria = c("convergence","likelihood","aicc","bic","cv",
                         "residual_spatial","sed","pev","heritability","rank_stability"),
            mode = c("scientific","pareto","user_weighted"),
            weights = NULL, refit_ml = FALSE, bootstrap = NULL, ...)
```

**Arguments**

Named models, baseline, criteria, decision mode, optional explicit weights, ML refit policy and bootstrap stability results.

**Input classes / contract**

Two or more `afs_model` objects.

**Output classes / contract**

S3 `afs_comparison`.

**Algorithm / scientific contract**

Check comparability, assemble scorecard, exclude failed models, form Pareto/equivalence set, and apply documented tie-breaks. A single winner is returned only when the evidence rule is satisfied.

**Backends and validation tier**

Native orchestration over all adapters.

**Required validations**

REML likelihood criteria not used across differing fixed effects unless appropriately refit; non-Gaussian and Bayesian criteria kept on compatible scales.

**Primary stable conditions**

- `AFS_E_MODEL_COMPARISON`: The requested comparison criterion is invalid for models with incompatible likelihood/fixed-effect structures.
- `AFS_E_REPLICATION`: Cross-validation folds or resamples do not preserve the declared design structure.
- `AFS_W_MODEL_EQUIVALENCE`: Multiple candidates are practically/statistically equivalent under the declared tolerance.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Classical vs LMM vs SpATS in wheat.
2. LMM vs AR1×AR1 vs Matérn-SPDE in maize.
3. Show equivalent spatial models when precision gains are negligible.

**Unit tests**

Comparability, tie/equivalence, routing log, weights.

**Numerical / golden tests**

Simulation truth scenarios evaluate model-selection frequency and false spatial escalation.

**Dependency policy stated in the function contract**

Depends on fitted engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 46. `afs_precision_gain()`

**Introduced:** 0.6.0  
**R file:** `R/precision.R`  
**Primary unit-test file:** `tests/testthat/test-precision.R`

**Purpose**

Quantify several definitions of gain relative to a declared reference model.

**Signature**

```r
afs_precision_gain(model, reference,
                   metrics = c("sed","pev","cv_rmse","interval_width",
                               "heritability","residual_variance"),
                   by = NULL, uncertainty = NULL, ...)
```

**Arguments**

Candidate/reference models, metric set, grouping and optional bootstrap/Bayesian uncertainty.

**Input classes / contract**

`afs_model` pairs.

**Output classes / contract**

S3 `afs_precision`.

**Algorithm / scientific contract**

Compute metric-specific relative changes with direction-aware formulas; label residual variance separately; attach uncertainty when supplied.

**Backends and validation tier**

Native extractors.

**Required validations**

Metric must exist in both models; no division by zero; positive/negative gain interpretation documented.

**Primary stable conditions**

- `AFS_E_MODEL_COMPARISON`: Precision metrics are not defined on a comparable estimand/scale for the requested models.
- `AFS_E_POWER_TARGET`: Equivalent-replication gain requires an explicit validated variance/simulation definition.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. SpATS vs baseline average SED gain.
2. AR1×AR1 vs LMM CV-RMSE gain.
3. Equivalent-replication analysis from simulation for a future wheat design.

**Unit tests**

Metric alignment, sign convention, missing metrics.

**Numerical / golden tests**

Hand-calculated gain fixtures; bootstrap interval coverage in simulations.

**Dependency policy stated in the function contract**

Core plus model backends.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 47. `afs_blue()`

**Introduced:** 0.6.0  
**R file:** `R/genetic.R`  
**Primary unit-test file:** `tests/testthat/test-genetic.R`

**Purpose**

Extract adjusted fixed genotype/treatment estimates (BLUE-like estimands) consistently across backends.

**Signature**

```r
afs_blue(model, term = "genotype", vcov = TRUE, interval = TRUE,
         level = 0.95, transform = NULL, ...)
```

**Arguments**

Fitted model, term, covariance/interval settings and optional transform.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_genetic` table.

**Algorithm / scientific contract**

Use backend fixed-effect/emmeans adapter and preserve estimand scale.

**Backends and validation tier**

`emmeans` preferred where compatible; native coefficient adapters.

**Required validations**

Term must be fixed; transformed response-scale intervals require defined transform.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Fixed wheat genotype adjusted means.
2. Fungicide treatment BLUEs after spatial correction.
3. Irrigation treatment estimates from geostatistical model.

**Unit tests**

Fixed/random role guard, intervals, ordering.

**Numerical / golden tests**

Compare with direct backend/emmeans estimates.

**Dependency policy stated in the function contract**

`emmeans` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `emmeans`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 48. `afs_blup()`

**Introduced:** 0.6.0  
**R file:** `R/genetic.R`  
**Primary unit-test file:** `tests/testthat/test-genetic.R`

**Purpose**

Extract random-effect predictions and optional total genotype predictions.

**Signature**

```r
afs_blup(model, term = "genotype", include_fixed = TRUE,
         interval = FALSE, level = 0.95, reliability = TRUE, ...)
```

**Arguments**

Fitted model, random term, inclusion of fixed intercept/means, interval/reliability options.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_genetic`.

**Algorithm / scientific contract**

Standardize backend random-effect predictions and prediction-error information.

**Backends and validation tier**

lme4/sommer/SpATS/INLA adapters.

**Required validations**

Term must be random; reliability only when PEV/genetic variance are available.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat genotype BLUPs under SpATS.
2. Soybean genotype BLUPs under row-column model.
3. Posterior genotype predictions under INLA SPDE.

**Unit tests**

Role guard, fixed component inclusion, missing PEV.

**Numerical / golden tests**

Cross-backend BLUP agreement on simple LMM fixture.

**Dependency policy stated in the function contract**

Selected backend.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`, `lme4`, `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 49. `afs_pev()`

**Introduced:** 0.6.0  
**R file:** `R/genetic.R`  
**Primary unit-test file:** `tests/testthat/test-genetic.R`

**Purpose**

Extract prediction-error variance for random-effect predictions.

**Signature**

```r
afs_pev(model, term = "genotype", type = c("marginal","conditional"), ...)
```

**Arguments**

Model, random term and backend-supported PEV definition.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

Numeric vector/table.

**Algorithm / scientific contract**

Use backend prediction-error covariance when available; never approximate from random-effect variance alone.

**Backends and validation tier**

sommer, SpATS, INLA and compatible mixed engines.

**Required validations**

Capability error if backend cannot provide defensible PEV.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. PEV for wheat genotype BLUPs.
2. Compare PEV before/after spatial correction.
3. PEV distribution used in design evaluation.

**Unit tests**

Term mapping, NA handling.

**Numerical / golden tests**

Exact backend extraction.

**Dependency policy stated in the function contract**

Selected backend.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`, `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 50. `afs_sed()`

**Introduced:** 0.6.0  
**R file:** `R/genetic.R`  
**Primary unit-test file:** `tests/testthat/test-genetic.R`

**Purpose**

Compute standard errors of differences among adjusted genotype/treatment predictions.

**Signature**

```r
afs_sed(model, term = "genotype", pairs = NULL,
         summary = c("matrix","mean","median","quantiles"), ...)
```

**Arguments**

Model, term, optional pairs and summary mode.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

Matrix/table.

**Algorithm / scientific contract**

Derive pairwise variance of differences from prediction covariance: Var(a-b)=Var(a)+Var(b)-2Cov(a,b).

**Backends and validation tier**

Backend covariance adapters.

**Required validations**

Prediction covariance required; pairs valid.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Average genotype SED in wheat.
2. SED for selected check-vs-line pairs.
3. Compare SED distribution across spatial models.

**Unit tests**

Pair indexing, covariance formula, symmetry.

**Numerical / golden tests**

Hand-computed covariance fixture and upstream benchmark.

**Dependency policy stated in the function contract**

Selected backend.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 51. `afs_heritability()`

**Introduced:** 0.6.0  
**R file:** `R/heritability.R`  
**Primary unit-test file:** `tests/testthat/test-heritability.R`

**Purpose**

Compute a named heritability/selection-precision measure with explicit definition.

**Signature**

```r
afs_heritability(model, term = "genotype",
                  method = c("auto","cullis","spats_generalized","entry_mean","reliability"),
                  confidence = FALSE, uncertainty = NULL, ...)
```

**Arguments**

Model, genotype term, method and optional uncertainty object.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_genetic` scalar/table with formula metadata.

**Algorithm / scientific contract**

Auto selects only definitions valid for the backend/design. Cullis uses SED and genetic variance; SpATS generalized is delegated/validated against upstream implementation.

**Backends and validation tier**

Native Cullis; SpATS upstream; sommer adapters.

**Required validations**

Genotype must be random for variance-based definitions; negative/out-of-range estimates flagged rather than clipped silently.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Cullis heritability in wheat.
2. Generalized SpATS heritability.
3. Compare heritability sensitivity under non-spatial vs spatial models.

**Unit tests**

Method eligibility, bounds warnings, term mapping.

**Numerical / golden tests**

Exact SpATS benchmark; simulated variance-component fixtures.

**Dependency policy stated in the function contract**

`SpATS`, `sommer` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `SpATS`, `sommer`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 52. `afs_rank_stability()`

**Introduced:** 0.6.0  
**R file:** `R/rank-stability.R`  
**Primary unit-test file:** `tests/testthat/test-rank-stability.R`

**Purpose**

Quantify whether spatial modeling materially changes genotype ranking.

**Signature**

```r
afs_rank_stability(..., term = "genotype", reference = NULL,
                   metrics = c("spearman","kendall","top_k_overlap","rank_change"),
                   k = 10, uncertainty = NULL, ...)
```

**Arguments**

Named fitted models or genetic result tables, term, reference, metrics, top-k and optional resampling uncertainty.

**Input classes / contract**

Models/genetic tables.

**Output classes / contract**

S3 `afs_genetic`/rank table.

**Algorithm / scientific contract**

Align genotype IDs, compute rank concordance and changes; ties handled explicitly.

**Backends and validation tier**

Native.

**Required validations**

Common genotype support required; missing entries reported.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The treatment/genotype role and target estimand are not defined for this genetic/inferential summary.
- `AFS_E_BACKEND_CAPABILITY`: The fitted engine does not expose the covariance/prediction quantities required by this summary.
- `AFS_W_BOUNDARY_ESTIMATE`: A required genetic variance component is near zero/boundary, making derived metrics unstable.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat top-10 stability across LMM and SpATS.
2. Soybean rank changes after AR1×AR1 correction.
3. Bootstrap probability that each genotype is top 5.

**Unit tests**

Alignment, ties, k bounds.

**Numerical / golden tests**

Known ranking fixtures.

**Dependency policy stated in the function contract**

Core.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.7.0: Influence, local anomalies, resistant sensitivity and spatial bootstrap


### 53. `afs_influence()`

**Introduced:** 0.7.0  
**R file:** `R/influence.R`  
**Primary unit-test file:** `tests/testthat/test-influence.R`

**Purpose**

Assess how individual experimental units or clusters affect fitted results.

**Signature**

```r
afs_influence(model, unit = c("plot","block","genotype"),
               method = c("approx","delete_refit"), metrics = c("estimate","fit","rank"),
               max_refits = Inf, parallel = FALSE, ...)
```

**Arguments**

Model, deletion unit, approximation/exact refit and metrics.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_influence`.

**Algorithm / scientific contract**

Approximate diagnostics when mathematically available; exact route refits after deleting one unit/cluster while preserving design metadata.

**Backends and validation tier**

Native orchestration; backend-specific influence where available.

**Required validations**

Deletion must not create invalid design silently; failed refits retained.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Influence/residual interpretation requires a fitted model with preserved plot IDs and design roles.
- `AFS_E_BACKEND_CAPABILITY`: The selected model/backend does not support the requested diagnostic.
- `AFS_W_SPATIAL_CONFOUNDING`: A flagged observation may reflect a legitimate local spatial patch rather than a data error.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Influential harvest plot in wheat.
2. Block-level influence in maize RCBD.
3. Genotype deletion effect on spatial covariance fit.

**Unit tests**

Deletion IDs, failed refit status, no auto deletion.

**Numerical / golden tests**

Compare exact vs approximate on small Gaussian fixtures.

**Dependency policy stated in the function contract**

`future.apply` optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `future.apply`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 54. `afs_outlier()`

**Introduced:** 0.7.0  
**R file:** `R/influence.R`  
**Primary unit-test file:** `tests/testthat/test-influence.R`

**Purpose**

Flag unusual observations for review without deleting them.

**Signature**

```r
afs_outlier(model, method = c("standardized","studentized","simulation"),
             threshold = NULL, adjust = c("none","fdr"), action = "flag", ...)
```

**Arguments**

Model, residual method, threshold, multiplicity adjustment and action.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 flag table.

**Algorithm / scientific contract**

Standardized/studentized or simulation residual screen; `action` currently only `flag` in stable API.

**Backends and validation tier**

Native; `DHARMa` for GLMM simulation residuals.

**Required validations**

Deletion is not implemented through this function; provenance and raw values retained.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Influence/residual interpretation requires a fitted model with preserved plot IDs and design roles.
- `AFS_E_BACKEND_CAPABILITY`: The selected model/backend does not support the requested diagnostic.
- `AFS_W_SPATIAL_CONFOUNDING`: A flagged observation may reflect a legitimate local spatial patch rather than a data error.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Flag extreme wheat residual.
2. Simulation-residual screen for pest counts.
3. Review one plot after combine malfunction.

**Unit tests**

Thresholds, FDR, action guard.

**Numerical / golden tests**

False-positive rate on Gaussian simulation.

**Dependency policy stated in the function contract**

`DHARMa` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `DHARMa`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 55. `afs_local_anomaly()`

**Introduced:** 0.7.0  
**R file:** `R/local-anomaly.R`  
**Primary unit-test file:** `tests/testthat/test-local-anomaly.R`

**Purpose**

Distinguish local anomalies from broader spatial patches.

**Signature**

```r
afs_local_anomaly(x, model = NULL, neighbors = "rook",
                  statistic = c("neighbor_z","local_moran","conditional_residual"),
                  permutations = 999, seed = NULL, ...)
```

**Arguments**

Data/model, neighborhood, local statistic and permutation settings.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 anomaly table/map.

**Algorithm / scientific contract**

Compare each plot with local neighborhood or conditional spatial expectation; retain neighborhood size and edge status.

**Backends and validation tier**

Native; `spdep` local Moran optional.

**Required validations**

Small neighborhoods flagged; multiple testing not hidden.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Influence/residual interpretation requires a fitted model with preserved plot IDs and design roles.
- `AFS_E_BACKEND_CAPABILITY`: The selected model/backend does not support the requested diagnostic.
- `AFS_W_SPATIAL_CONFOUNDING`: A flagged observation may reflect a legitimate local spatial patch rather than a data error.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Single damaged wheat plot within smooth field.
2. Local disease hotspot in soybean.
3. Detect combine strip anomaly versus true spatial patch.

**Unit tests**

Edge plots, local neighbor counts, seed.

**Numerical / golden tests**

Known injected anomaly detection rates.

**Dependency policy stated in the function contract**

`spdep` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `spdep`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 56. `afs_spatial_residuals()`

**Introduced:** 0.7.0  
**R file:** `R/spatial-residuals.R`  
**Primary unit-test file:** `tests/testthat/test-spatial-residuals.R`

**Purpose**

Run a consistent residual-spatial diagnostic bundle across model families.

**Signature**

```r
afs_spatial_residuals(model, diagnostics = c("map","moran","variogram","rowcol"),
                      standardize = TRUE, ...)
```

**Arguments**

Fitted model, diagnostic set and standardization flag.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_spatial_signal` bundle.

**Algorithm / scientific contract**

Extract model-appropriate residuals and call map/Moran/variogram/rowcol diagnostics.

**Backends and validation tier**

Native adapters + gstat/spdep.

**Required validations**

Residual semantics are backend-specific and must be labeled.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Influence/residual interpretation requires a fitted model with preserved plot IDs and design roles.
- `AFS_E_BACKEND_CAPABILITY`: The selected model/backend does not support the requested diagnostic.
- `AFS_W_SPATIAL_CONFOUNDING`: A flagged observation may reflect a legitimate local spatial patch rather than a data error.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Check SpATS residual spatial signal.
2. Compare AR1×AR1 residuals with baseline.
3. Assess residual spatial pattern in spatial GLMM.

**Unit tests**

Adapter residual types and labeling.

**Numerical / golden tests**

Residual diagnostic simulations.

**Dependency policy stated in the function contract**

`gstat`, `spdep` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`, `spdep`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 57. `afs_robust_sensitivity()`

**Introduced:** 0.7.0  
**R file:** `R/robust.R`  
**Primary unit-test file:** `tests/testthat/test-robust.R`

**Purpose**

Fit a resistant or contamination-sensitivity counterpart and compare conclusions.

**Signature**

```r
afs_robust_sensitivity(formula = NULL, data = NULL, model = NULL,
                       engine = c("georob","refit"),
                       compare = c("fixed","variance","spatial","rank"),
                       ...)
```

**Arguments**

Either original formula/data or fitted model, engine and comparison domains.

**Input classes / contract**

`afs_data`/`afs_model`.

**Output classes / contract**

S3 sensitivity comparison.

**Algorithm / scientific contract**

Use georob for resistant spatial regression where compatible or controlled deletion/downweight refits; return differences, not a replacement declaration.

**Backends and validation tier**

`georob` Tier 2.

**Required validations**

Unsupported random-genetic structure is reported; no automatic replacement of primary model.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: Influence/residual interpretation requires a fitted model with preserved plot IDs and design roles.
- `AFS_E_BACKEND_CAPABILITY`: The selected model/backend does not support the requested diagnostic.
- `AFS_W_SPATIAL_CONFOUNDING`: A flagged observation may reflect a legitimate local spatial patch rather than a data error.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat with one extreme plot.
2. Soil-property covariate with heavy-tailed residuals.
3. Check genotype ranking sensitivity to flagged anomalies.

**Unit tests**

Engine compatibility, comparison metrics.

**Numerical / golden tests**

Contamination simulations and upstream georob benchmark.

**Dependency policy stated in the function contract**

`georob` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `georob`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 58. `afs_bootstrap()`

**Introduced:** 0.7.0  
**R file:** `R/bootstrap.R`  
**Primary unit-test file:** `tests/testthat/test-bootstrap.R`

**Purpose**

General design-aware/spatial resampling engine.

**Signature**

```r
afs_bootstrap(model = NULL, data = NULL, design = NULL,
              method = c("parametric","conditional_spatial","spatial_block","design_cluster"),
              B = 999, block = NULL, cluster = NULL, refit = TRUE,
              seed = NULL, parallel = FALSE, spec = NULL, ...)
```

**Arguments**

Model/data/design, resampling method, replication count, block/cluster definitions, refit policy, seed/parallel and optional `AfsBootstrapSpec`.

**Input classes / contract**

Model or canonical data/design.

**Output classes / contract**

S3 `afs_bootstrap`.

**Algorithm / scientific contract**

Generate resamples respecting method-specific dependence; preserve seeds for each replicate, failures and full analysis recipe.

**Backends and validation tier**

Native orchestration; `boot`, `gstat` simulation, backend simulate methods.

**Required validations**

IID plot bootstrap is not a default method; cluster/block definitions validated; B positive.

**Primary stable conditions**

- `AFS_E_REPLICATION`: The requested resampling unit/method does not preserve the experimental or spatial dependence structure.
- `AFS_E_BACKEND_CAPABILITY`: The fitted object cannot be simulated/refitted under the requested bootstrap route.
- `AFS_W_BOOTSTRAP_FAILURES`: One or more bootstrap replicates failed; failures remain recorded and are reported.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Parametric bootstrap of wheat SpATS model.
2. Spatial-block bootstrap of residual field.
3. Cluster bootstrap respecting whole blocks in maize.

**Unit tests**

Seed streams, failure retention, cluster integrity.

**Numerical / golden tests**

Coverage and Monte Carlo error in frozen simulation battery.

**Dependency policy stated in the function contract**

`boot`, `future.apply`, `gstat` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `boot`, `future.apply`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 59. `afs_variogram_boot()`

**Introduced:** 0.7.0  
**R file:** `R/bootstrap-variogram.R`  
**Primary unit-test file:** `tests/testthat/test-bootstrap-variogram.R`

**Purpose**

Quantify variogram-parameter and family-selection uncertainty.

**Signature**

```r
afs_variogram_boot(vgm_or_fit, data = NULL, method = c("parametric","spatial_block"),
                   B = 999, refit_candidates = TRUE, seed = NULL, ...)
```

**Arguments**

Empirical/fitted variogram, data, bootstrap method, B and whether to refit candidate set.

**Input classes / contract**

`afs_variogram`/`afs_vgm_fit`.

**Output classes / contract**

S3 `afs_bootstrap`.

**Algorithm / scientific contract**

Resample spatial process or blocks, recompute empirical variogram and fits, retain parameter/family selections.

**Backends and validation tier**

`gstat`, `geoR`; native orchestration.

**Required validations**

Failed fits retained; selection frequency denominators distinguish attempted vs successful.

**Primary stable conditions**

- `AFS_E_VARIOGRAM_PAIRS`: Too few valid spatial pairs are available for the requested lag/direction definition.
- `AFS_E_VARIOGRAM_INVALID`: The requested variogram family/parameters are invalid or not admissible for the downstream operation.
- `AFS_W_VARIOGRAM_UNSTABLE`: The fitted variogram is singular, weakly identified, boundary-constrained, or unstable under resampling.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Range uncertainty for wheat Matérn.
2. Nugget stability under block resampling.
3. Frequency of Matérn vs exponential selection.

**Unit tests**

Failure accounting, parameter alignment.

**Numerical / golden tests**

Coverage/family-recovery simulations.

**Dependency policy stated in the function contract**

`gstat`, `geoR`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `geoR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 60. `afs_model_boot()`

**Introduced:** 0.7.0  
**R file:** `R/bootstrap-model.R`  
**Primary unit-test file:** `tests/testthat/test-bootstrap-model.R`

**Purpose**

Repeat the full candidate-model workflow under bootstrap resamples.

**Signature**

```r
afs_model_boot(plan_or_models, data = NULL, B = 499,
               method = "parametric", compare = TRUE,
               seed = NULL, parallel = FALSE, ...)
```

**Arguments**

Plan or model set, data, B, method, compare flag and computational controls.

**Input classes / contract**

`AfsSpatialPlan` or model collection.

**Output classes / contract**

S3 `afs_bootstrap`.

**Algorithm / scientific contract**

For each resample, refit eligible models and optionally rerun `afs_compare`; record fit failures and winner/equivalence frequencies.

**Backends and validation tier**

Native orchestration.

**Required validations**

Heavy computation warning/precomputation policy; candidate set frozen.

**Primary stable conditions**

- `AFS_E_REPLICATION`: The requested resampling unit/method does not preserve the experimental or spatial dependence structure.
- `AFS_E_BACKEND_CAPABILITY`: The fitted object cannot be simulated/refitted under the requested bootstrap route.
- `AFS_W_BOOTSTRAP_FAILURES`: One or more bootstrap replicates failed; failures remain recorded and are reported.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Spatial model selection stability in wheat.
2. How often non-spatial baseline remains adequate.
3. Compare AR1×AR1 and SpATS selection frequencies.

**Unit tests**

Candidate freezing, failure counts, seed.

**Numerical / golden tests**

Simulation selection calibration.

**Dependency policy stated in the function contract**

`future.apply` optional plus model engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `future.apply`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 61. `afs_precision_boot()`

**Introduced:** 0.7.0  
**R file:** `R/bootstrap-precision.R`  
**Primary unit-test file:** `tests/testthat/test-bootstrap-precision.R`

**Purpose**

Attach uncertainty to precision-gain estimates.

**Signature**

```r
afs_precision_boot(model, reference, B = 999, method = "parametric",
                   metrics = c("sed","pev","cv_rmse"), seed = NULL, ...)
```

**Arguments**

Candidate/reference, B/method/metrics/seed.

**Input classes / contract**

Two `afs_model` objects.

**Output classes / contract**

S3 `afs_bootstrap` + `afs_precision` summary.

**Algorithm / scientific contract**

Refit both models on the same bootstrap replicate and compute paired gain, preserving dependence.

**Backends and validation tier**

Native orchestration.

**Required validations**

Same resamples required for candidate/reference; metric extraction availability checked.

**Primary stable conditions**

- `AFS_E_REPLICATION`: The requested resampling unit/method does not preserve the experimental or spatial dependence structure.
- `AFS_E_BACKEND_CAPABILITY`: The fitted object cannot be simulated/refitted under the requested bootstrap route.
- `AFS_W_BOOTSTRAP_FAILURES`: One or more bootstrap replicates failed; failures remain recorded and are reported.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Confidence interval for SED gain.
2. Uncertainty in CV-RMSE gain.
3. Probability spatial model improves precision by at least 10%.

**Unit tests**

Paired replicate alignment.

**Numerical / golden tests**

Coverage under simulated truth.

**Dependency policy stated in the function contract**

Model engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 62. `afs_rank_boot()`

**Introduced:** 0.7.0  
**R file:** `R/bootstrap-rank.R`  
**Primary unit-test file:** `tests/testthat/test-bootstrap-rank.R`

**Purpose**

Quantify uncertainty in genotype rankings and selection sets.

**Signature**

```r
afs_rank_boot(model, term = "genotype", B = 999,
              method = "parametric", top_k = c(5,10), seed = NULL, ...)
```

**Arguments**

Model, genotype term, B/method, top-k vector and seed.

**Input classes / contract**

`afs_model`.

**Output classes / contract**

S3 `afs_bootstrap`.

**Algorithm / scientific contract**

Refit and extract genotype predictions per replicate; compute rank distribution/top-k probabilities.

**Backends and validation tier**

Native + model backend.

**Required validations**

Genotype IDs fixed; failed refits reported.

**Primary stable conditions**

- `AFS_E_REPLICATION`: The requested resampling unit/method does not preserve the experimental or spatial dependence structure.
- `AFS_E_BACKEND_CAPABILITY`: The fitted object cannot be simulated/refitted under the requested bootstrap route.
- `AFS_W_BOOTSTRAP_FAILURES`: One or more bootstrap replicates failed; failures remain recorded and are reported.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Probability wheat line is top 10.
2. Rank interval for soybean genotypes.
3. Compare top-5 selection stability after spatial correction.

**Unit tests**

ID alignment, ties, failures.

**Numerical / golden tests**

Selection probability calibration in simulated genetic truth.

**Dependency policy stated in the function contract**

Model engines.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.8.0: Bayesian spatial layer


### 63. `afs_bayes_spde()`

**Introduced:** 0.8.0  
**R file:** `R/bayes-spde.R`  
**Primary unit-test file:** `tests/testthat/test-bayes-spde.R`

**Purpose**

Bayesian spatial field-trial model using INLA/SPDE with explicit priors.

**Signature**

```r
afs_bayes_spde(formula, data, design = NULL, coordinates = c("x","y"),
               family = "gaussian", prior_range, prior_sigma,
               genotype = c("auto","fixed","random"), mesh = NULL,
               control = list(), seed = NULL, ...)
```

**Arguments**

Formula/data/design, coordinates, family, PC priors, genotype role, mesh and controls.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_bayes` wrapping INLA result.

**Algorithm / scientific contract**

Construct SPDE latent Matérn model with prior metadata; return posterior marginals, summaries and prediction layers.

**Backends and validation tier**

`INLA` Tier 2.

**Required validations**

Priors required or explicit package defaults documented; coordinate units; mesh; posterior diagnostics.

**Primary stable conditions**

- `AFS_E_BAYES_PRIOR`: Explicit, valid priors are required for the requested Bayesian model components.
- `AFS_E_BACKEND_MISSING`: The requested Bayesian backend is not installed/configured.
- `AFS_W_EXPERT_TIER`: This Bayesian backend is optional and must pass convergence/predictive diagnostics before interpretation.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Bayesian wheat genotype selection with Matérn field.
2. Posterior spatial disease risk in soybean.
3. Prior sensitivity for Matérn range in maize.

**Unit tests**

Prior validation, mesh, extraction.

**Numerical / golden tests**

Posterior calibration and comparison to frequentist/simulated truth.

**Dependency policy stated in the function contract**

`INLA`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 64. `afs_bayes_ar1xar1()`

**Introduced:** 0.8.0  
**R file:** `R/bayes-ar1xar1.R`  
**Primary unit-test file:** `tests/testthat/test-bayes-ar1xar1.R`

**Purpose**

Bayesian separable lattice model for row-column correlation.

**Signature**

```r
afs_bayes_ar1xar1(formula, data, design = NULL,
                  row = "row", col = "col",
                  prior_rho_row = NULL, prior_rho_col = NULL,
                  prior_precision = NULL, family = "gaussian",
                  engine = "INLA", ...)
```

**Arguments**

Formula/data/design, row/column fields, correlation/precision priors and family.

**Input classes / contract**

`afs_data` + design.

**Output classes / contract**

S3 `afs_bayes`.

**Algorithm / scientific contract**

Fit supported separable/structured latent formulation with posterior correlation summaries; exact INLA construction is versioned and regression-tested.

**Backends and validation tier**

`INLA` Tier 2.

**Required validations**

Grid semantics; priors; unsupported family/structure blocked.

**Primary stable conditions**

- `AFS_E_BAYES_PRIOR`: Explicit, valid priors are required for the requested Bayesian model components.
- `AFS_E_BACKEND_MISSING`: The requested Bayesian backend is not installed/configured.
- `AFS_W_EXPERT_TIER`: This Bayesian backend is optional and must pass convergence/predictive diagnostics before interpretation.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Wheat AR1×AR1 posterior rho.
2. Compare posterior row and column correlation.
3. Bayesian sensitivity to correlation priors.

**Unit tests**

Grid/prior/routing.

**Numerical / golden tests**

Simulation posterior coverage and benchmark against validated INLA script.

**Dependency policy stated in the function contract**

`INLA`.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 65. `afs_bayes_mcmc()`

**Introduced:** 0.8.0  
**R file:** `R/bayes-mcmc.R`  
**Primary unit-test file:** `tests/testthat/test-bayes-mcmc.R`

**Purpose**

Optional MCMC/NNGP route for continuous-space Bayesian sensitivity or large point-referenced datasets.

**Signature**

```r
afs_bayes_mcmc(formula, data, design = NULL,
               covariance = "matern", coordinates = c("x","y"),
               engine = c("spBayes","spNNGP","pymc"),
               priors, chains = 4, iter = 4000, warmup = 1000,
               seed = NULL, ...)
```

**Arguments**

Formula/data/design, covariance, coordinates, engine, explicit priors and sampler controls.

**Input classes / contract**

`afs_data` + design-compatible mean structure.

**Output classes / contract**

S3 `afs_bayes`.

**Algorithm / scientific contract**

Adapter-based fitting; spNNGP route reserved for scale regimes where appropriate; PyMC via reticulate is Tier 3.

**Backends and validation tier**

`spBayes` Tier 2/3; `spNNGP` Tier 2/3; PyMC Tier 3.

**Required validations**

Explicit priors required; chain diagnostics; design random effects only if adapter supports them.

**Primary stable conditions**

- `AFS_E_BAYES_PRIOR`: Explicit, valid priors are required for the requested Bayesian model components.
- `AFS_E_BACKEND_MISSING`: The requested Bayesian backend is not installed/configured.
- `AFS_W_EXPERT_TIER`: This Bayesian backend is optional and must pass convergence/predictive diagnostics before interpretation.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. MCMC Matérn sensitivity for wheat.
2. Large-plot spatial regression using NNGP.
3. PyMC cross-language benchmark on a small Gaussian field.

**Unit tests**

Prior requirement, sampler metadata, backend capability.

**Numerical / golden tests**

Simulation calibration, R-hat/ESS where relevant, cross-engine prediction checks.

**Dependency policy stated in the function contract**

`spBayes`, `spNNGP`; `reticulate`/PyMC optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `reticulate`, `spBayes`, `spNNGP`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



# Release 0.9.0: Simulation, power, future design, integrated workflow and reporting


### 66. `afs_simulate()`

**Introduced:** 0.9.0  
**R file:** `R/simulate.R`  
**Primary unit-test file:** `tests/testthat/test-simulate.R`

**Purpose**

Master simulator that combines design, treatment/genetic truth and spatial error processes.

**Signature**

```r
afs_simulate(design, truth, spatial = NULL, genetic = NULL,
             response = list(family = "gaussian"), n = 1,
             seed = NULL, backend = "auto", return_truth = TRUE, ...)
```

**Arguments**

Design, truth specifications, spatial/genetic components, response family, number of experiments and seed.

**Input classes / contract**

`AfsDesign` + simulation specs.

**Output classes / contract**

S3 `afs_simulation`.

**Algorithm / scientific contract**

Generate latent truth, spatial process, extraneous components and observation noise separately, then combine. Return all truth components.

**Backends and validation tier**

Native + FieldSimR/gstat/GSTools adapters.

**Required validations**

Truth parameters explicit; no hidden rescaling; seed streams retained.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: The simulation layout/field geometry is invalid for the requested spatial truth.
- `AFS_E_VARIOGRAM_INVALID`: The requested covariance/spatial parameters do not define a valid simulated process.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Simulate wheat breeding trials with Matérn residuals.
2. Simulate maize RCBD with AR1×AR1 errors.
3. Simulate binomial disease field with latent spatial effect.

**Unit tests**

Seed, truth retention, family generation.

**Numerical / golden tests**

Moment/covariance recovery and exact reproducibility.

**Dependency policy stated in the function contract**

`FieldSimR`, `gstat` Suggests; Python optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FieldSimR`, `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 67. `afs_simulate_field()`

**Introduced:** 0.9.0  
**R file:** `R/simulate-field.R`  
**Primary unit-test file:** `tests/testthat/test-simulate-field.R`

**Purpose**

Generate realistic field-error components for teaching and validation.

**Signature**

```r
afs_simulate_field(layout, spatial_trend = NULL, noise = NULL,
                   extraneous = NULL, ratio = NULL,
                   n = 1, seed = NULL, engine = c("auto","FieldSimR","native"), ...)
```

**Arguments**

Layout, trend/noise/extraneous specs, component ratio, replicate count and engine.

**Input classes / contract**

`AfsField`.

**Output classes / contract**

S3 `afs_simulation`.

**Algorithm / scientific contract**

Delegate realistic plot-error generation to FieldSimR where compatible or use transparent native components; components remain separable in output.

**Backends and validation tier**

`FieldSimR` Tier 1 for its domain; native basic.

**Required validations**

Component ratio valid; field geometry compatible.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: The simulation layout/field geometry is invalid for the requested spatial truth.
- `AFS_E_VARIOGRAM_INVALID`: The requested covariance/spatial parameters do not define a valid simulated process.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Global fertility trend plus noise in wheat.
2. Harvest-strip extraneous variation in maize.
3. Patchy error surface for soybean teaching.

**Unit tests**

Component sums, ratios, seed.

**Numerical / golden tests**

Variance ratio recovery and FieldSimR adapter benchmark.

**Dependency policy stated in the function contract**

`FieldSimR` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FieldSimR`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 68. `afs_simulate_spatial()`

**Introduced:** 0.9.0  
**R file:** `R/simulate-spatial.R`  
**Primary unit-test file:** `tests/testthat/test-simulate-spatial.R`

**Purpose**

Simulate continuous/lattice spatial processes independently of treatment effects.

**Signature**

```r
afs_simulate_spatial(layout, model = "matern", variance = 1,
                     range = NULL, nugget = 0, anisotropy = NULL,
                     conditional = FALSE, data = NULL,
                     n = 1, seed = NULL, engine = c("gstat","GSTools","native"), ...)
```

**Arguments**

Layout, covariance family/parameters, anisotropy, conditional flag/data, n/seed and engine.

**Input classes / contract**

`AfsField`.

**Output classes / contract**

S3 `afs_simulation`.

**Algorithm / scientific contract**

Generate Gaussian field using validated covariance parameterization; conditional simulation if supported.

**Backends and validation tier**

`gstat` Tier 1; GSTools Tier 3; native small Gaussian covariance.

**Required validations**

Covariance must be positive definite on coordinates; parameter conversion retained.

**Primary stable conditions**

- `AFS_E_COORDINATE_INVALID`: The simulation layout/field geometry is invalid for the requested spatial truth.
- `AFS_E_VARIOGRAM_INVALID`: The requested covariance/spatial parameters do not define a valid simulated process.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Matérn wheat residual field.
2. Anisotropic irrigation field.
3. Conditional simulation given observed residuals.

**Unit tests**

Parameter validation, seed, anisotropy.

**Numerical / golden tests**

Empirical covariance over many replicates and cross-engine moments.

**Dependency policy stated in the function contract**

`gstat`; Python optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `gstat`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 69. `afs_simulate_design()`

**Introduced:** 0.9.0  
**R file:** `R/simulate-design.R`  
**Primary unit-test file:** `tests/testthat/test-simulate-design.R`

**Purpose**

Generate candidate experimental layouts for simulation and future-design evaluation without inventing a response.

**Signature**

```r
afs_simulate_design(design = c("rcbd","row_column","alpha_lattice","augmented","p_rep"), treatments, field = NULL, blocks = NULL, reps = NULL, checks = NULL, seed = NULL, backend = c("auto","FielDHub","native"), ...)
```

**Arguments**

`design`: design family; `treatments`: treatment/genotype IDs or count; `field`: optional field capacity/geometry; `blocks`, `reps`, `checks`: design controls; `seed`: reproducible randomization; `backend`: generator.

**Input classes / contract**

Scalars/lists, optional `AfsField`.

**Output classes / contract**

S7 `AfsDesign` linked to an `AfsField` candidate; no response values are created.

**Algorithm / scientific contract**

Route to a validated design generator, standardize plot IDs/row-column coordinates, preserve randomization seed and incidence matrices, and attach design provenance. Native support is limited to simple CRD/RCBD; more specialized designs route to `FielDHub` when installed.

**Backends and validation tier**

`FielDHub` Tier 1 optional backend; native core for simple CRD/RCBD.

**Required validations**

Positive treatment/replication counts; design must fit available field capacity; checks cannot exceed treatment set; row-column layouts require unique cells; all randomized assignments retain the seed.

**Primary stable conditions**

- `AFS_E_DESIGN_CAPACITY`: The requested treatment/replication/block structure does not fit the declared field capacity.
- `AFS_E_DESIGN_INCONSISTENT`: Generated/declared design constraints are mutually incompatible.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Generate an RCBD for a maize nitrogen experiment.
2. Generate an alpha-lattice candidate for 120 wheat genotypes.
3. Generate a p-rep soybean breeding trial with repeated checks.

**Unit tests**

Treatment counts, unique plot IDs/cells, reproducible randomization, role mapping and failure on impossible capacity.

**Numerical / golden tests**

Compare incidence matrices and replication counts against frozen `FielDHub` fixtures; verify exact recovery of design constraints across repeated seeds.

**Dependency policy stated in the function contract**

`FielDHub` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FielDHub`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 70. `afs_power()`

**Introduced:** 0.9.0  
**R file:** `R/power.R`  
**Primary unit-test file:** `tests/testthat/test-power.R`

**Purpose**

Estimate design-aware spatial operating characteristics by simulation.

**Signature**

```r
afs_power(design, truth, analysis = "recommended", effect = NULL, n_sim = 1000, alpha = 0.05, target = c("test","selection","prediction"), seed = NULL, parallel = FALSE, ...)
```

**Arguments**

`design`: candidate design; `truth`: `afs_simulation_spec` or fitted spatial uncertainty distribution; `analysis`: analysis rule; `effect`: target treatment/genotype contrast where needed; `n_sim`; `alpha`; `target`: inferential goal; `seed`; `parallel`.

**Input classes / contract**

`AfsDesign` plus simulation truth specification.

**Output classes / contract**

S3 `afs_power` with power/type-I error, bias, RMSE, coverage, PEV/SED and selection accuracy as applicable.

**Algorithm / scientific contract**

For each frozen truth draw, simulate responses under the declared randomization and spatial process, fit the same analysis rule that would be used in practice, store convergence/failure diagnostics, and summarize operating characteristics with Monte Carlo standard errors.

**Backends and validation tier**

Native orchestrator; `FieldSimR`, `gstat`, `SpATS`, `sommer`, `INLA` or other analysis backends only as declared.

**Required validations**

The target estimand/test must be explicit; `n_sim` positive; seeds reproducible; failures are counted rather than silently removed; type-I error simulations use a true null; parallel streams use reproducible RNG.

**Primary stable conditions**

- `AFS_E_POWER_TARGET`: Power/selection/prediction target and estimand must be explicit and compatible with the analysis rule.
- `AFS_E_REPLICATION`: `n_sim` and simulation/resampling structure are insufficient or invalid.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Power to detect a 0.4 t/ha wheat genotype contrast under anisotropic Matérn field variation.
2. Probability of correctly selecting the top five soybean genotypes.
3. Coverage and mean SED for competing row-column versus RCBD designs.

**Unit tests**

Null/effect routing, failure accounting, seed reproducibility, Monte Carlo SE computation and parallel RNG invariance.

**Numerical / golden tests**

Known binomial Monte Carlo limits; recovery under iid special case; simulation-based comparison against analytical power for a simple balanced Gaussian design.

**Dependency policy stated in the function contract**

`FieldSimR`, `gstat`, `future`, `future.apply` Suggests; fitted-engine packages remain optional.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FieldSimR`, `SpATS`, `future`, `future.apply`, `gstat`, `sommer`.
- External/licensed capability: INLA (Suggests + Additional_repositories / optional external backend).

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 71. `afs_design_candidates()`

**Introduced:** 0.9.0  
**R file:** `R/design-candidates.R`  
**Primary unit-test file:** `tests/testthat/test-design-candidates.R`

**Purpose**

Generate a reproducible, auditable set of feasible future experimental designs.

**Signature**

```r
afs_design_candidates(field, treatments, designs = c("rcbd","row_column","alpha_lattice","p_rep"), constraints = list(), n_candidates = 20, seed = NULL, backend = "auto", ...)
```

**Arguments**

`field`: field geometry/capacity; `treatments`; requested `designs`; logistical `constraints`; `n_candidates`; `seed`; `backend`.

**Input classes / contract**

`AfsField` plus treatment set and constraints.

**Output classes / contract**

S3 `afs_design_candidates` containing linked `AfsDesign` objects, feasibility diagnostics and generation metadata.

**Algorithm / scientific contract**

Generate multiple randomized candidate layouts per requested family, reject only candidates violating explicit constraints, and retain the reason for every rejected candidate.

**Backends and validation tier**

`FielDHub` preferred optional generator; native simple designs.

**Required validations**

Capacity, treatment counts, check placement rules, block size and field geometry must be feasible; candidate IDs unique.

**Primary stable conditions**

- `AFS_E_DESIGN_CAPACITY`: The requested treatment/replication/block structure does not fit the declared field capacity.
- `AFS_E_DESIGN_INCONSISTENT`: Generated/declared design constraints are mutually incompatible.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Candidate wheat alpha-lattice and row-column designs for a known rectangular field.
2. Candidate augmented maize designs with fixed repeated checks.
3. Candidate p-rep soybean layouts subject to a maximum block length.

**Unit tests**

Feasibility filters, deterministic seed behavior, rejected-candidate audit and design-role integrity.

**Numerical / golden tests**

Frozen candidate incidence matrices and distribution of replication/block sizes against upstream generator fixtures.

**Dependency policy stated in the function contract**

`FielDHub` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FielDHub`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 72. `afs_design_evaluate()`

**Introduced:** 0.9.0  
**R file:** `R/design-evaluate.R`  
**Primary unit-test file:** `tests/testthat/test-design-evaluate.R`

**Purpose**

Evaluate future designs across a distribution of plausible spatial fields rather than a single fitted map.

**Signature**

```r
afs_design_evaluate(candidates, spatial_uncertainty, analysis = "recommended", metrics = c("power","pev","sed","coverage","rank_accuracy"), n_sim = 1000, seed = NULL, paired_truth = TRUE, parallel = FALSE, ...)
```

**Arguments**

`candidates`; `spatial_uncertainty`: bootstrap/posterior/plausible parameter distribution; `analysis`; `metrics`; `n_sim`; `seed`; `paired_truth` uses identical truth draws across designs.

**Input classes / contract**

`afs_design_candidates` plus `afs_bootstrap`, `afs_bayes` or simulation specification.

**Output classes / contract**

S3 `afs_design_evaluation` with candidate-level distributions, Monte Carlo uncertainty, failures and Pareto-ready metrics.

**Algorithm / scientific contract**

Draw plausible spatial truth states, use paired truth draws across candidates when possible, simulate each design, fit the specified analysis, compute metrics and retain full replicate identifiers for paired comparisons.

**Backends and validation tier**

Native orchestrator over `afs_power()` and design/model backends.

**Required validations**

At least two feasible candidates; uncertainty object must describe a valid spatial process; metrics must be estimable for the requested analysis; failures remain in denominators/reports.

**Primary stable conditions**

- `AFS_E_DESIGN_CAPACITY`: At least two feasible candidate designs are required for comparative evaluation.
- `AFS_E_POWER_TARGET`: Requested metrics cannot be evaluated under the supplied truth/analysis specification.
- `AFS_W_BOOTSTRAP_FAILURES`: Failed simulations/fits differ across candidates and are retained in the evaluation.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Compare RCBD, alpha-lattice and row-column wheat designs under bootstrap Matérn uncertainty.
2. Compare soybean p-rep alternatives for top-genotype selection accuracy.
3. Compare maize layouts under strong row-direction AR1 and weak column correlation.

**Unit tests**

Paired truth IDs, metric completeness, failed-fit accounting and no candidate-specific favorable resampling.

**Numerical / golden tests**

Known dominance fixture; identical-design equality; Monte Carlo convergence with increasing `n_sim`.

**Dependency policy stated in the function contract**

`FielDHub`, `FieldSimR`, `future`, `future.apply` Suggests plus model backends.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `FielDHub`, `FieldSimR`, `future`, `future.apply`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 73. `afs_design_recommend()`

**Introduced:** 0.9.0  
**R file:** `R/design-recommend.R`  
**Primary unit-test file:** `tests/testthat/test-design-recommend.R`

**Purpose**

Turn a design-evaluation object into a transparent recommendation without hiding value judgments.

**Signature**

```r
afs_design_recommend(x, rule = c("pareto","minimax","weighted"), weights = NULL, constraints = list(), practical_tolerance = NULL, ...)
```

**Arguments**

`x`: `afs_design_evaluation`; `rule`: Pareto, minimax or explicit weighted utility; `weights` required for weighted mode; `constraints`; `practical_tolerance`.

**Input classes / contract**

`afs_design_evaluation`.

**Output classes / contract**

S3 `afs_design_recommendation` containing selected set/design, alternatives, rationale and routing log.

**Algorithm / scientific contract**

Apply feasibility constraints first. Default to the Pareto-efficient set; minimax uses declared worst-case metric; weighted utility is computed only when the user supplies normalized interpretable weights. Retain near-equivalent designs.

**Backends and validation tier**

Native.

**Required validations**

Weighted mode without weights errors; metric directions (larger/smaller better) must be known; recommendation cannot discard uncertainty or failed-fit rates.

**Primary stable conditions**

- `AFS_E_POWER_TARGET`: Weighted recommendation requires explicit user-supplied weights and metric directions.
- `AFS_E_DESIGN_CAPACITY`: No candidate remains feasible after applying the declared constraints.
- `AFS_W_MODEL_EQUIVALENCE`: Several designs remain Pareto/practically equivalent; return the set rather than forcing one winner.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Return the Pareto set for wheat power, PEV and cost.
2. Use minimax power to choose a drought-prone field layout.
3. Apply researcher-supplied weights to precision, cost and top-genotype selection.

**Unit tests**

Pareto dominance, minimax direction, weight validation, tolerance/equivalence and audit-log stability.

**Numerical / golden tests**

Hand-computed Pareto/minimax fixtures; recommendation invariance to row order and positive affine rescaling where appropriate.

**Dependency policy stated in the function contract**

Core only.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 74. `afs_workflow()`

**Introduced:** 0.9.0  
**R file:** `R/workflow.R`  
**Primary unit-test file:** `tests/testthat/test-workflow.R`

**Purpose**

Run the complete design-aware spatial field-trial workflow while exposing every automatic routing decision.

**Signature**

```r
afs_workflow(data, response, design = NULL, field = NULL, genotype = NULL, genotype_role = c("fixed","random"), spatial = c("auto","none","recommended","full"), variogram = c("auto","none"), uncertainty = c("none","bootstrap","bayes"), compare = TRUE, seed = NULL, strict = TRUE, ...)
```

**Arguments**

`data`, `response`; optional design/field specs; genotype role; spatial/variogram policies; uncertainty route; `compare`; `seed`; `strict`; documented backend options.

**Input classes / contract**

Raw data or `afs_data`, optional S7 specifications.

**Output classes / contract**

S3 `afs_workflow` bundling validated data, baseline, diagnostics, variograms, candidate fits, comparison, selected/equivalent models, genetic outputs, uncertainty, figures/tables metadata and `routing_log`.

**Algorithm / scientific contract**

Construct/validate data and design, fit design-based baseline, diagnose residual spatial structure, build admissible candidate set, fit only supported models, compare with guarded criteria, optionally quantify uncertainty, and return either the non-spatial baseline or spatial model/equivalence set. No new estimator is implemented inside this wrapper.

**Backends and validation tier**

Native orchestrator; all analytical engines capability-gated through `afs_capabilities()`.

**Required validations**

No automatic spatial adjustment before design validation; weak spatial evidence may retain baseline; likelihood criteria are compared only where mathematically comparable; user overrides are logged; missing optional backends never cause silent substitution with a scientifically different method.

**Primary stable conditions**

- `AFS_E_DESIGN_UNDEFINED`: The integrated workflow stops before spatial analysis when design semantics are invalid.
- `AFS_E_BACKEND_CAPABILITY`: No scientifically admissible backend/candidate exists for an explicitly required route.
- `AFS_W_NO_SPATIAL_SIGNAL`: The design-based baseline is retained because spatial extensions do not show material benefit.
- `AFS_W_MODEL_EQUIVALENCE`: The workflow returns an equivalent model set instead of a forced single winner.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. End-to-end wheat breeding trial with random genotype and SpATS/Matérn candidates.
2. Maize RCBD where diagnostics support retaining the non-spatial mixed baseline.
3. Irregular horticultural field trial using geostatistical candidates and bootstrap stability.

**Unit tests**

Routing branches, override logging, missing-backend behavior, baseline-retention branch, class composition and deterministic seed.

**Numerical / golden tests**

Golden end-to-end fixtures for iid, AR1×AR1 and Matérn truth; cross-check selected candidate metrics with direct low-level calls.

**Dependency policy stated in the function contract**

Core orchestration; all model packages remain Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: none specifically.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



### 75. `afs_report()`

**Introduced:** 0.9.0  
**R file:** `R/report.R`  
**Primary unit-test file:** `tests/testthat/test-report.R`

**Purpose**

Generate a reproducible scientific report skeleton from an existing analysis object without recomputing estimates.

**Signature**

```r
afs_report(x, file = NULL, format = c("md","html","docx"), sections = "recommended", include_code = TRUE, include_routing = TRUE, include_session = TRUE, ...)
```

**Arguments**

`x`: workflow/model/comparison object; output `file`/`format`; section controls; code/routing/session flags.

**Input classes / contract**

`afs_workflow`, `afs_comparison`, `afs_model`, `afs_design_evaluation`.

**Output classes / contract**

Path/invisible report manifest; Markdown is dependency-light authoritative source.

**Algorithm / scientific contract**

Extract already-computed numerical objects, diagnostics, assumptions, model-comparison rationale, uncertainty and provenance; render them into a report template. Heavy analyses are never rerun merely to render documentation.

**Backends and validation tier**

Native Markdown; `rmarkdown`, `knitr`, `flextable` optional for rich formats.

**Required validations**

Missing inferential components are labeled unavailable rather than invented; report must identify simulation/teaching data; session/backend versions retained when requested.

**Primary stable conditions**

- `AFS_E_BACKEND_CAPABILITY`: The requested rich output format requires an optional reporting package that is not installed.
- `AFS_E_MODEL_COMPARISON`: The source object does not contain the requested report component; it will not be invented.

Backend-native error text is always retained in `backend_diagnostics`, but the package should raise the stable `AFS_*` condition first whenever the violation can be diagnosed before the backend call.

**Three agronomic examples**

1. Create a Markdown report for a wheat spatial-analysis workflow.
2. Create an HTML model-comparison report with the routing log.
3. Create a Word-ready report for a future-design evaluation.

**Unit tests**

No recomputation, deterministic extraction, missing-component labels, file-extension handling and session metadata.

**Numerical / golden tests**

Table values exactly match source objects; stored heavy-object hashes unchanged after rendering.

**Dependency policy stated in the function contract**

`knitr`, `rmarkdown`, `flextable` Suggests.

**`DESCRIPTION` impact**

- Core `Imports` used directly by this function: none beyond package core.
- Base/recommended packages used directly: none specifically.
- Optional CRAN `Suggests`: `flextable`, `knitr`, `rmarkdown`.
- External/licensed capability: none.

**Documentation requirement**

The roxygen topic must contain three pedagogically distinct examples. At least one example must be a normal teaching case, one must expose a limitation or diagnostic issue where scientifically relevant, and one must show integration with another `agriFieldSpatial` function. Expensive numerical examples may be shown but not executed during routine checks; the corresponding real result must be generated by the developer-side precomputation workflow.



---

## 12. Release 1.0.0: consolidated scientific release

Version 1.0.0 introduces no estimator merely to increase the function count. It freezes the scientific API and requires the following gates.

### 12.1 Numerical validation matrix

At minimum, frozen scenarios must cross:

```text
true spatial structure:
  iid
  row-only
  column-only
  AR1
  AR1×AR1
  spherical
  exponential
  gaussian
  Matérn
  anisotropic Matérn
  smooth P-spline-like trend
  patchy / deliberately misspecified nonstationary structure

spatial-to-noise ratio:
  low
  medium
  high

genetic/treatment signal:
  low
  medium
  high

layout:
  balanced rectangular
  missing plots
  irregular coordinates
  augmented/check design
  partially replicated design

data challenge:
  none
  5% missing
  15% missing
  local anomaly
  gross contamination
```

Evaluation targets:

```text
bias
RMSE
confidence/credible interval coverage
Type-I error where relevant
power
PEV
SED
heritability
rank correlation / top-k selection
variogram-family recovery
anisotropy recovery
model-selection/equivalence frequency
convergence/failure rate
runtime and memory
```

### 12.2 Cross-engine golden tests

Where two engines implement the same mathematical model, use tolerance-based tests on frozen small datasets. Required high-value comparisons include:

- empirical variogram values against `gstat`;
- ML/REML geostatistical parameters against `geoR` where parameterizations can be aligned;
- SpATS fitted values/effective dimension/heritability against `SpATS`;
- selected mixed-model estimates against `sommer` or `lme4` where mathematically equivalent;
- AR1×AR1 profile route against INLA and, when licensed and available, ASReml-R;
- kriging means/variances against `gstat` and selected Python golden fixtures;
- Bayesian posterior summaries against direct backend calls.

Cross-engine disagreement beyond tolerance is a validation failure until explained. Parameterization differences must be converted explicitly rather than compared naively.

### 12.3 Monte Carlo validation metadata

Every frozen simulation experiment stores:

```text
scenario_id
truth
seed
n_requested
n_success
n_failed
failure_reasons
R_version
backend_versions
package_commit
input_hash
runtime
Monte_Carlo_SE
```

### 12.4 Heavy-vignette precomputation

Bootstrap, Bayesian, large simulation, power and design-optimization examples follow the Scientific Package Builder precomputation protocol:

1. complete scientific code remains visible;
2. heavy computation is executed by a developer script;
3. results are stored as package resources;
4. resource metadata includes seed, settings, versions, runtime, failures and hash;
5. the distributed vignette loads the frozen object rather than forcing the user to recompute it;
6. figures/tables are rendered from the scientific object rather than from screenshots;
7. the final built source tarball is inspected for the prebuilt vignette outputs.

---

## 13. Frozen agronomic teaching datasets

Recommended package datasets:

| Dataset | Scientific role |
|---|---|
| `afs_wheat_grid` | randomized breeding trial on regular row-column grid |
| `afs_maize_rcbd` | RCBD with a clear fertility gradient |
| `afs_soy_augmented` | augmented/check trial with missing cells |
| `afs_cotton_anisotropy` | row-direction irrigation anisotropy |
| `afs_horticulture_irregular` | irregularly spaced plot centers |
| `afs_no_spatial_signal` | teaching case where baseline should be retained |
| `afs_ar1xar1_truth` | simulated known lattice correlation |
| `afs_matern_truth` | simulated known continuous-space covariance |
| `afs_influence_case` | legitimate spatial patch plus one artificial bad measurement |
| `afs_design_history` | previous-trial spatial uncertainty used for future-design examples |

All simulated datasets must be explicitly labelled as teaching/simulation data rather than field evidence.

---

## 14. Test file organization

```text
tests/testthat/
  test-data.R
  test-layout.R
  test-design.R
  test-validation.R
  test-diagnostics.R
  test-variogram.R
  test-anisotropy.R
  test-kriging.R
  test-geostat.R
  test-rowcol.R
  test-ar1xar1.R
  test-spats.R
  test-spde.R
  test-spatial-glmm.R
  test-comparison.R
  test-genetics.R
  test-influence.R
  test-bootstrap.R
  test-bayes.R
  test-simulation.R
  test-power.R
  test-design-recommendation.R
  test-workflow.R
  test-report.R
  test-capabilities.R
```

Tags/skips should distinguish:

```text
core
backend-gstat
backend-geoR
backend-SpATS
backend-sommer
backend-INLA
backend-glmmTMB
backend-georob
backend-spBayes
backend-spNNGP
backend-python
slow
monte-carlo
licensed
```

A missing optional backend is `skip`, not a false `PASS`.

---

## 15. Documentation architecture

The central integrative vignette follows the pedagogical density and progression of the supplied foundations-to-advanced example. It should be approximately the same overall length and instructional depth, while each focused vignette should target **50–60% of the central vignette length** and avoid duplicating entire sections.

### Central vignette

`v00-foundations-to-advanced-tutorial.Rmd`

**Title**

> agriFieldSpatial: From Field Layout and Experimental Design to Advanced Spatial Field-Trial Workflows

Required progression:

```text
why spatial field analysis becomes difficult
learning objectives
package map
frozen teaching datasets
fieldbook and layout semantics
design audit
raw maps
design-based baseline
residual spatial diagnostics
variogram foundations
directional structure and anisotropy
kriging
row/column and AR1×AR1
SpATS / 2D P-splines
geostatistical / SPDE models
model comparison
BLUE/BLUP/PEV/SED/heritability
precision gain
influence and resistant sensitivity
bootstrap model uncertainty
Bayesian spatial analysis
simulation
power
future-design recommendation
integrated workflows
common mistakes
function-selection guide
reporting checklist
full API registry
starter script
```

### Focused vignettes

1. `v01-field-data-layout-design-semantics.Rmd`
2. `v02-exploratory-spatial-diagnostics.Rmd`
3. `v03-variography-from-basic-to-advanced.Rmd`
4. `v04-directional-variograms-anisotropy-nested-models.Rmd`
5. `v05-kriging-and-geostatistical-prediction.Rmd`
6. `v06-design-aware-baselines-and-row-column-models.Rmd`
7. `v07-ar1-ar1-field-models.Rmd`
8. `v08-spats-p-splines-and-spatial-smoothers.Rmd`
9. `v09-geostatistical-spde-and-spatial-glmm.Rmd`
10. `v10-model-comparison-and-precision-gain.Rmd`
11. `v11-blue-blup-heritability-and-selection.Rmd`
12. `v12-influence-local-anomalies-and-resistant-sensitivity.Rmd`
13. `v13-spatial-bootstrap-and-model-selection-uncertainty.Rmd`
14. `v14-bayesian-spatial-field-trials.Rmd`
15. `v15-simulation-power-and-future-design.Rmd`
16. `v16-reporting-reproducibility-and-validation.Rmd`
17. `v17-state-of-the-art-and-backend-crosswalk.Rmd`

The central vignette is panoramic; focused vignettes are deeper in their assigned block rather than copies of the central text.

---

## 16. Reference/metadata policy

Every reference used in package prose, vignettes, README, state-of-the-art document or future software paper must enter through a reference-audit table containing:

```text
citation_key
authors
year
title
journal/book/software
volume
issue
pages/article_number
DOI
source_1
source_2
verification_date
status
notes
```

Rules:

1. DOI must resolve to the same title/authors/year as the cited item.
2. A second independent or authoritative metadata source must agree on the bibliographic identity.
3. If an older publication has no verified DOI, the DOI field remains empty.
4. CRAN package DOI (`10.32614/CRAN.package.*`) is not substituted for the DOI of a methodological paper.
5. Package versions are date-stamped snapshots and are refreshed at each formal release.
6. References with unresolved conflicts are marked `PENDING`, not silently normalized.

See the companion `agriFieldSpatial_REFERENCE_VERIFICATION_2026-08-31.md`.

---

## 17. Package capability registry

`afs_capabilities()` is the authoritative runtime crosswalk.

Minimum columns:

```text
feature
scientific_family
backend
R_or_Python_package
minimum_version_policy
installed
installed_version
supports_regular_grid
supports_irregular_coordinates
supports_fixed_genotype
supports_random_genotype
supports_anisotropy
supports_kriging
supports_bootstrap
supports_bayesian
supports_non_gaussian
supports_prediction
supports_heritability
automatic_selection_allowed
validation_tier
notes
```

The package never interprets “installed” as “scientifically validated.”

---

## 18. CRAN/release gates

A release candidate must:

1. regenerate roxygen documentation;
2. run all core and available optional-backend tests;
3. execute all ordinary examples;
4. validate frozen heavy results and their metadata;
5. build with `R CMD build`;
6. freeze the generated source tarball;
7. run `R CMD check --as-cran` on that exact tarball;
8. inspect `00check.log` completely;
9. rebuild and recheck after every source change;
10. archive the tarball, check log, SHA-256 hashes, reference audit and Windows local-validation instructions.

Static checks alone must be labelled static checks.

---

## 19. Acceptance criteria for 1.0.0

The consolidated release is acceptable only if:

- every export has a formal contract and at least three pedagogically distinct examples;
- the capability registry matches implemented adapters;
- no automatic route can silently change the inferential target;
- baseline retention works and is covered by tests;
- variogram parameterization conversions are tested;
- model comparisons block invalid likelihood comparisons;
- all spatial resampling schemes preserve their declared dependence/design semantics;
- Bayesian routes retain priors and diagnostics;
- future-design recommendations integrate spatial uncertainty rather than one fitted surface;
- reference metadata have current double-verification status;
- documentation and numerical validation agree on assumptions and outputs;
- runtime release checks are executed on the exact final tarball or the build remains explicitly a development candidate.

---

## 20. Implementation order

The engineering order should follow the version map. In particular, do not implement automated model selection before the data/design contracts, baseline models, variogram registry and diagnostics are stable.

Recommended internal construction sequence:

```text
0.1 scientific objects and role semantics
      ↓
0.2 baseline and diagnostic objects
      ↓
0.3 variogram registry + converters
      ↓
0.4 prediction/kriging adapters
      ↓
0.5 spatial model adapters
      ↓
0.6 comparable metrics/genetic outputs
      ↓
0.7 uncertainty/resistant layer
      ↓
0.8 Bayesian layer
      ↓
0.9 simulation/design optimization/workflow
      ↓
1.0 frozen validation and documentation release
```

This sequence prevents the high-level workflow from becoming an unstable wrapper around immature low-level contracts.
