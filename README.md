# agriFieldSpatial

**Design-aware spatial workflows for agricultural field experiments.**

`agriFieldSpatial` is an R-first framework that keeps the experimental
design — experimental unit, randomization, blocks, rows and columns —
explicit at every step of a spatial analysis, instead of treating the
field as an anonymous point cloud. Its scientific grammar is:

**experimental unit / randomization -> baseline -> residual spatial
diagnosis -> variography / kriging -> joint spatial model ->
comparison / precision -> sensitivity / uncertainty -> simulation /
power -> future-design decision.**

Row/column effects, AR1, separable AR1 x AR1, SpATS P-splines, Matérn
SPDE fields and spatial GLMMs are kept as *distinct* scientific
representations of field heterogeneity, not aliases for one generic
"spatial correction". Uncertainty is labelled by source throughout:
bootstrap frequencies are never renamed posterior probabilities, priors
are never defaulted, and failed replicates stay in the denominator.

> **Status.** Version 1.1.0 (92 exports: 84 functions + 8 S7
> specification classes). Not on CRAN. The examples below were executed and proved in isolated clean sessions (8/8). The numbers in the example text
> and tables were
> computed by the script that generated this README, not typed by hand
> (calibration-study and validation figures are cited from the declared
> runs named in those sections).

## Installation

Full install, with suggested packages (optional backends such as INLA,
SpATS and glmmTMB) and vignettes:

```r
# Installation (not executed in the example proof)
remotes::install_github(
  "wep69/agriFieldSpatial",
  dependencies = TRUE,
  build_vignettes = TRUE,
  upgrade = "ask",
  force = FALSE
)
```

The same full install with `pak`:

```r
# Installation (not executed in the example proof)
pak::pak("wep69/agriFieldSpatial", dependencies = TRUE)
```

Quick install (required dependencies only; optional backends can be
added later and are never installed automatically by the package):

```r
# Installation (not executed in the example proof)
remotes::install_github("wep69/agriFieldSpatial", dependencies = FALSE)
# or
pak::pak("wep69/agriFieldSpatial")
```

`dependencies = TRUE` also pulls the `Suggests` list, which is large
and includes INLA from its own repository
(`Additional_repositories` in `DESCRIPTION`); expect a long install and
possible platform-specific failures in optional backends. The package
itself installs and runs its native routes without any of them. Use
`afs_capabilities()` and `afs_doctor()` to see which backends are
available on your machine.

## A first look at a field trial

All examples use `afs_wheat_grid`, one of ten frozen **simulated**
teaching datasets: 216 plots, 30 genotypes in 6 blocks, response
(`yield`, units undeclared in the teaching data — the package never
guesses units) ranging from 57.32 to 76.13 with mean 67.59. Simulated data
demonstrate the workflow; they are not evidence about any real cultivar.

```r
library(agriFieldSpatial)
data(afs_wheat_grid)

wheat <- afs_data(
  afs_wheat_grid,
  response = "yield", plot_id = "plot_id",
  row = "row", col = "col", block = "block", genotype = "genotype"
)
design <- afs_design(wheat, type = "rcbd", block = "block",
                     genotype = "genotype", fixed = c("block", "genotype"))

afs_validate(wheat, design = design)  # identity, geometry, design, support, ...
afs_heatmap(wheat)                    # field map of the response
```

Validation passes 8 of 8 checks (unique plot IDs, usable geometry,
declared design, genotype support, no missing responses, regular
spacing, estimability, no complete row/column confounding). The heatmap
is the first diagnostic, not decoration: patches and gradients visible
here are what the residual diagnostics below must explain *after* the
design terms are fitted.

![Field heatmap of simulated wheat yield](figs/heatmap-wheat.png)

## Baseline first, then residual spatial diagnosis

The design-based baseline is fitted before any spatial model, and
spatial evidence is assessed on its residuals — a spatial term must
earn its place against the randomization-based analysis.

```r
library(agriFieldSpatial)
data(afs_wheat_grid)
wheat <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row",
                  col = "col", block = "block", genotype = "genotype")
design <- afs_design(wheat, "rcbd", block = "block", genotype = "genotype",
                     fixed = c("block", "genotype"))

baseline <- afs_fit_classical(yield ~ factor(block) + factor(genotype),
                              wheat, design)
set.seed(1)
afs_moran(baseline)           # rook-neighbour Moran's I, permutation p-value
afs_spatial_signal(baseline)  # combined residual evidence

v <- afs_variogram(baseline, n_lags = 8)
vf <- afs_variogram_fit(v, family = "exponential", backend = "native")
tidy(vf)
autoplot(vf)
```

Moran's I of the baseline residuals is 0.119 against an expectation of -0.005
under no spatial correlation (permutation p = 0.014, 999 permutations,
rook weights), and the combined signal assessment flags material
residual spatial structure. The empirical semivariogram rises from
3.45 at lag 1.00 to about 3.82 at larger lags; the fitted exponential model
has nugget 3.31, partial sill 0.46 and range 2.48 plot units, i.e. only about
12% of the modelled sill is spatially structured at this scale. That
modest structured share is exactly why the comparison in the next
section — not the variogram alone — decides whether a spatial model
helps genotype comparison.

![Empirical variogram of baseline residuals with fitted exponential model](figs/variogram-wheat.png)

## Does the spatial model improve genotype comparison?

Likelihood criteria are only compared between models fitted by the same
method to the same data: here both candidates use ML. (Comparing a REML
spatial fit with an ML baseline by AICc is refused by construction —
those criteria are set to `NA`, never silently compared.)

```r
library(agriFieldSpatial)
data(afs_wheat_grid)
wheat <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row",
                  col = "col", block = "block", genotype = "genotype")
design <- afs_design(wheat, "rcbd", block = "block", genotype = "genotype",
                     fixed = c("block", "genotype"))

baseline <- afs_fit_classical(yield ~ factor(block) + factor(genotype),
                              wheat, design)
geostat <- afs_fit_geostat(yield ~ factor(block) + factor(genotype),
                           wheat, design, engine = "native", method = "ml")

tidy(afs_compare(classical = baseline, geostat = geostat,
                 criteria = c("aicc", "bic", "residual_variance", "sed")))
tidy(afs_precision_gain(geostat, baseline,
                        metrics = c("sed", "residual_variance")))
afs_sed(baseline, "genotype", summary = "mean")
afs_sed(geostat, "genotype", summary = "mean")
head(tidy(afs_blue(geostat, "genotype"))[
  order(-tidy(afs_blue(geostat, "genotype"))$estimate), ], 5)
autoplot(afs_blue(geostat, "genotype"))
```

| Criterion | Classical | Geostatistical (ML) | Delta vs classical |
|---|---|---|---|
| AICc | 990.10 | 986.02 | -4.07 |
| BIC | 1096.72 | 1097.54 | 0.81 |
| Residual variance | 4.57 | 3.19 | -1.38 |
| Mean SED | 1.15 | 1.01 | -0.15 |

The geostatistical model lowers AICc by 4.07 and the mean standard error
of a genotype difference (SED) from 1.15 to 1.01 — a 12.65% precision gain —
while BIC, which penalises the extra covariance parameters harder,
slightly prefers the baseline. `afs_compare()` therefore keeps both
candidates as non-dominated instead of forcing a single winner: with
evidence this close, reporting the equivalent set is the honest answer,
and the SED gain is the agronomically relevant quantity either way.

Top genotype BLUEs under the geostatistical model (full forest plot
below; intervals are labelled by level, type and source in `tidy()`
output):

| Genotype | BLUE | SE | 95% interval |
|---|---|---|---|
| G10 | 74.76 | 1.02 | [72.77, 76.76] |
| G25 | 72.00 | 0.94 | [70.16, 73.85] |
| G19 | 71.07 | 0.93 | [69.24, 72.89] |
| G29 | 70.24 | 0.93 | [68.42, 72.07] |
| G20 | 70.24 | 0.96 | [68.35, 72.13] |

![Genotype BLUEs with 95% intervals under the geostatistical model](figs/blue-genotype.png)

## Kriging: predicting the residual surface

Kriging here predicts the *residual* field of the fitted model at new
locations, with its prediction standard deviation — it does not invent
a yield for an unobserved plot, and the variogram must come from the
same model whose residuals are kriged (a mismatch is an error, not a
warning).

```r
library(agriFieldSpatial)
data(afs_wheat_grid)
wheat <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row",
                  col = "col", block = "block", genotype = "genotype")
design <- afs_design(wheat, "rcbd", block = "block", genotype = "genotype",
                     fixed = c("block", "genotype"))
baseline <- afs_fit_classical(yield ~ factor(block) + factor(genotype),
                              wheat, design)
vf <- afs_variogram_fit(afs_variogram(baseline, n_lags = 8),
                        family = "exponential", backend = "native")

tidy(afs_krige(baseline, vf,
               data.frame(row = c(6.5, 3.5), col = c(9.5, 4.5)),
               backend = "native"))
kr <- afs_krige(baseline, vf,
                expand.grid(row = seq(1, 12, by = 0.5),
                            col = seq(1, 18, by = 0.5)),
                backend = "native")
autoplot(kr)  # prediction and kriging SD maps, separate scales
```

| Row | Col | Residual prediction | Kriging SD | 95% plug-in interval |
|---|---|---|---|---|
| 6.5 | 9.5 | -0.231 | 0.529 | [-1.27, 0.81] |
| 3.5 | 4.5 | -0.167 | 0.531 | [-1.21, 0.87] |

Both predictions are close to zero with kriging SD around 0.53: between
observed plots, the fitted residual surface adds little beyond the
design terms — consistent with the small structured share of the sill
above. The interval is a labelled normal plug-in interval; it does not
propagate variogram-parameter uncertainty.

![Kriging residual prediction and kriging standard deviation maps over the field grid](figs/kriging-residual.png)

## Bootstrap rank stability (frequencies, not probabilities)

Selection decisions need rank uncertainty. The parametric bootstrap
refits the model on simulated responses and reports how *often* each
genotype lands in the top 5 — a bootstrap frequency with a Monte Carlo
standard error and an attempted-replicate denominator, explicitly not a
posterior probability.

```r
library(agriFieldSpatial)
data(afs_wheat_grid)
wheat <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row",
                  col = "col", block = "block", genotype = "genotype")
design <- afs_design(wheat, "rcbd", block = "block", genotype = "genotype",
                     fixed = c("block", "genotype"))
baseline <- afs_fit_classical(yield ~ factor(block) + factor(genotype),
                              wheat, design)

rb <- afs_rank_boot(baseline, term = "genotype", B = 199, top_k = 5,
                    seed = 42)
rb$top_k[order(-rb$top_k$frequency_top_k), ][1:5, ]
autoplot(rb)
```

| Genotype | Mean rank | frequency_top_5 | MCSE |
|---|---|---|---|
| G10 | 1.03 | 1.000 | 0.000 |
| G25 | 2.26 | 0.990 | 0.007 |
| G19 | 3.47 | 0.920 | 0.019 |
| G20 | 5.16 | 0.643 | 0.034 |
| G29 | 5.58 | 0.588 | 0.035 |

All 199 attempted replicates succeeded. The leading genotype is in the
top 5 in essentially every replicate and the runner-up nearly so,
while the fourth and fifth places are contested (frequencies whose
MCSEs overlap) — the table supports "two clear leaders, a contested
chasing group", not a strict 1-to-5 ordering. Increase `B` (999 or more) before using frequencies for
selection decisions; `B = 199` is a demonstration size.

![Bootstrap rank distributions by genotype](figs/rank-boot.png)

## Bayesian routes and posterior summaries

Bayesian spatial fits (`afs_bayes_ar1xar1()`, `afs_bayes_spde()`,
`afs_bayes_mcmc()`) require explicit priors — there is no default prior
anywhere in the package — and the optional INLA backend. Posterior
summaries (`afs_posterior_summary()`: HDI, equal-tail credible
interval, probability of direction and ROPE only for declared
thresholds), decisions under a declared loss plan
(`afs_posterior_decision()`) and prior-sensitivity comparisons
(`afs_bayes_prior_sensitivity()`) operate on retained posterior
distributions only; bootstrap objects and unlabelled numeric vectors
are refused, so an HDI can never be computed from a bootstrap
frequency. The guarded snippet below runs only where INLA is installed:

```r
library(agriFieldSpatial)
data(afs_wheat_grid)
wheat <- afs_data(afs_wheat_grid, "yield", "plot_id", row = "row",
                  col = "col", block = "block", genotype = "genotype")
design <- afs_design(wheat, "rcbd", block = "block", genotype = "genotype",
                     fixed = "genotype", random = "block")

if (requireNamespace("INLA", quietly = TRUE)) {
  fit <- afs_bayes_ar1xar1(
    yield ~ genotype, wheat, design,
    prior_rho_row = c(0, 0.75), prior_rho_col = c(0, 0.75),
    prior_precision = c(5, 0.05)
  )
  afs_posterior_summary(fit, threshold = 0, rope = 0.1)
} else {
  message("INLA not installed: Bayesian AR1 x AR1 route skipped.")
}
```

## Calibration: checking coverage against known truth

`afs_calibration()` runs a known-truth simulation (declared `n_sim`,
`B`, level, truth and prior; MCSE on every metric; failures counted in
the attempted denominator) so coverage claims can be checked instead of
assumed. This small run takes under a minute:

```r
library(agriFieldSpatial)
cal <- afs_calibration(
  n_sim = 20, B = 99, seed = 11,
  truth = list(genotype_effects = c(A = 0, B = 0.4, C = 0.8, D = 1.2)),
  prior = list(mean = 0, sd = 5)
)
tidy(cal)
```

| Metric | Estimate | MCSE |
|---|---|---|
| Bootstrap percentile coverage | 0.900 | 0.069 |
| Posterior HDI coverage | 0.900 | 0.069 |
| Bootstrap interval width | 2.408 | 0.136 |
| Posterior HDI width | 2.492 | 0.136 |
| Contrast bias | 0.043 | 0.149 |
| Brier score (P > 0) | 0.023 | 0.013 |
| Top-1 accuracy | 0.750 | 0.099 |
| Spearman rank correlation | 0.720 | 0.066 |

With `n_sim = 20` the MCSE of a coverage estimate near 0.95 is about
0.07, so this run can only rule out gross miscalibration. The declared
calibration study for this version (`n_sim = 100`, `B = 199`,
same truth) found: nominal coverage for both the bootstrap percentile
interval and the posterior HDI under independent errors (0.950 each,
MCSE 0.022); bootstrap coverage dropping to 0.880 (MCSE 0.033, flagged
as significant under-coverage) when a strong AR1 x AR1 field
(sd = 1.5, rho = 0.7/0.7) was present but the classical analysis
ignored it; and HDI coverage collapsing to 0.500 under a sceptical
prior N(0, 0.5^2) against a true contrast of 1.2, while the bootstrap
was unaffected — the executable case for mandatory prior-sensitivity
analysis. Under-coverage is warned and flagged, never hidden or
adjusted away.

**Calibration limitations, stated plainly.** The posterior calibrated
here is the conjugate Normal contrast posterior with a plug-in standard
error, labelled as such — it is *not* a calibration of a full Bayesian
spatial fit (INLA/MCMC), which needs its own study per backend. The
spatial scenario measures the cost of *ignoring* correlation in the
classical analysis and plug-in parametric bootstrap, not the coverage
of a correctly specified spatial model. `n_sim = 100` gives a coverage
MCSE of about 0.022 at the nominal level: enough to flag gross
under-coverage (0.88, 0.50), not to distinguish 0.94 from 0.95.
![Calibration coverage for bootstrap percentile and posterior HDI intervals against nominal 0.95](figs/calibration-coverage.png)

Increasing `n_sim` is the remedy, at a declared cost of roughly
2.3 s per replicate with `B = 199`.

## Simulation-based power for the next trial

```r
library(agriFieldSpatial)
design <- afs_simulate_design("rcbd", c("A", "B"), reps = 4, seed = 1)
truth <- list(intercept = 10, treatment_effects = c(A = 0, B = 0.8),
              response = list(family = "gaussian", sd = 1))
pw <- afs_power(design, truth, effect = c("A", "B"), n_sim = 100,
                target = "test", seed = 2)
tidy(pw)
autoplot(pw)
```

For a true difference of 0.8 with residual sd 1 and only 4 replicates,
estimated power is 0.120 (MCSE 0.032, 100/100 simulations successful): this
design would usually miss an effect of that size, which is the kind of
conclusion to reach *before* planting. `afs_design_candidates()`,
`afs_design_evaluate()` and `afs_design_recommend()` extend this to
comparing candidate future designs, returning the Pareto-efficient set
by default rather than forcing one winner.

![Simulation-based power estimate with Monte Carlo uncertainty](figs/power-simulation.png)

## What else is in the package

- **Design and layout:** `afs_data()`, `afs_design()`, `afs_roles()`,
  `afs_validate()`, `afs_plan()`, `afs_layout()`, field maps and
  heatmaps with a declared colourblind-safe palette (`afs_palettes()`,
  `theme_afs()`).
- **Diagnostics:** Moran's I, spatial trend, residual maps, directional
  and nested variograms, anisotropy, influence/local-anomaly and
  robust-sensitivity analyses.
- **Models:** classical and mixed baselines, row-column, AR1,
  AR1 x AR1 (native profile engine), geostatistical, SpATS P-splines,
  SPDE and spatial GLMM routes via optional backends (`lme4`, `nlme`,
  `SpATS`, `glmmTMB`, `INLA`, `sommer`, `spBayes`, `spNNGP`); no
  backend is installed automatically, and Tier-2 (expert/experimental)
  routes are labelled and excluded from automatic selection.
- **Estimands and precision:** BLUE/BLUP, PEV, SED, heritability, rank
  stability, precision gain against a declared reference.
- **Uncertainty:** dependence-aware bootstrap (model, precision, rank,
  variogram), Bayesian fits with explicit priors, posterior
  HDI/pd/ROPE summaries, loss-based decisions, prior sensitivity and
  known-truth calibration.
- **Presentation:** `tidy()`/`glance()` tables with intervals labelled
  by level, type and source; `autoplot()`/`plot()` figures carrying
  plot data, alt text and palette attributes; `afs_report()` for
  Markdown/HTML/DOCX reports that warn when the data are teaching or
  simulated data.
- **Teaching data:** ten frozen simulated datasets
  (`afs_wheat_grid`, `afs_maize_rcbd`, `afs_soy_augmented`,
  `afs_cotton_anisotropy`, `afs_horticulture_irregular`,
  `afs_no_spatial_signal`, `afs_ar1xar1_truth`, `afs_matern_truth`,
  `afs_influence_case`, `afs_design_history`) and 18 vignettes
  (v00–v17) from foundations to backend crosswalks.

## Safeguards and limitations

- Spatial covariance never substitutes for undefined design or
  randomization terms; random roles cannot silently become fixed terms.
- Discrete AR1 assumes ordered, equally spaced axes; missing lattice
  cells must be represented explicitly before AR1 x AR1 fitting;
  boundary estimates and failed profile cells are flagged and retained.
- The HDI is the shortest *connected* interval with the declared mass;
  a disjoint HDI for a multimodal posterior is not fabricated.
- SPDE hyperparameters are summarised on INLA's internal scale
  (declared in the output); transforming them is the user's job.
- Kriging intervals are normal plug-in intervals and do not propagate
  variogram-parameter uncertainty; response units are not propagated to
  every figure (undeclared units are shown as undeclared).
- Calibration limits are stated in the calibration section above; in
  particular, no full Bayesian spatial fit is calibrated by
  `afs_calibration()`.

## Validation status

Version 1.1.0 (documentation-only successor of 1.1.0,
no R code change): full test suite on Windows against the exact 1.1.0
tarball, 830 PASS / 0 FAIL / 2 SKIP / 36 WARN (211 tests; the skips are
tests conditional on INLA being present, the warnings are the package's
declared `AFS_W_*` warnings); `R CMD check --as-cran --no-manual` on
1.1.0 reported 0 ERROR / 2 WARNING / 5 NOTE, both WARNINGs in Rd
documentation (undocumented arguments and S3 usage markup), fixed in
1.1.0; the re-run on the exact 1.1.0 tarball reports
0 ERROR / 0 WARNING / 5 NOTE (declared NOTEs: new-submission/development
version/INLA repository/URLs not yet public, one non-standard top-level
file, global-binding notes, Rd line widths, and three examples over 5 s). The examples in this README are
proved in isolated clean R sessions (`EXAMPLE_OK 8/8` against 1.1.0;
the INLA route is skipped by the example's own guard where the backend is
absent); installation snippets are shown, not executed, in that proof.

## Citation and licence

MIT licence. If you use `agriFieldSpatial` in published work, please
cite the package (`citation("agriFieldSpatial")`) and the version used.

