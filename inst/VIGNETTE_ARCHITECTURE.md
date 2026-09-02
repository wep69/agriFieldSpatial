# `agriFieldSpatial`
## Vignette architecture and pedagogical length standard

**Date:** 2026-08-31  
**Reference style:** the supplied `mixedFlowR: From Experimental Design to Advanced Mixed-Model Workflows` foundations-to-advanced tutorial.  
**Central rule:** one long integrative vignette establishes the complete mental model; focused vignettes deepen non-overlapping blocks and should target approximately **50–60% of the central vignette's length**.

## 1. Central vignette

### File

`v00-foundations-to-advanced-tutorial.Rmd`

### Title

**agriFieldSpatial: From Field Layout and Experimental Design to Advanced Spatial Field-Trial Workflows**

### Required editorial structure

1. Why this tutorial exists
2. Learning objectives
3. The package in one map
4. Teaching datasets
5. Start with field layout and experimental units
6. Design audit before spatial analysis
7. Raw field maps and neighborhood structure
8. Fit the design-based baseline
9. Diagnose residual spatial dependence
10. Variogram foundations
11. Directional variograms and anisotropy
12. Candidate variogram families and admissibility
13. Variogram selection beyond SSE
14. Kriging as prediction of the spatial process
15. Row/column random effects
16. AR1 and AR1×AR1
17. SpATS and 2D P-splines
18. Continuous-space geostatistical models
19. SPDE/Matérn and Bayesian structured fields
20. Non-Gaussian spatial field responses
21. Automatic candidate portfolio with safeguards
22. BLUEs, BLUPs, PEV, SED and heritability
23. Quantifying precision gain
24. Influence, local anomalies and resistant sensitivity
25. Spatial/bootstrap model uncertainty
26. Bayesian uncertainty
27. Simulation with known truth
28. Power and selection accuracy
29. Recommending a future experimental design
30. Basic integrated workflow
31. Advanced integrated workflow
32. Common mistakes and corresponding functions
33. Compact function-selection guide
34. Minimum reporting checklist
35. Suggested next vignettes
36. Complete API registry
37. Single starter script

### Pedagogical style

The central tutorial should mirror the supplied example by combining:

- code;
- compact tables;
- explicit interpretation immediately after model calls;
- statements about what **not** to infer;
- progressive escalation from simple to advanced;
- realistic frozen agronomic examples;
- clear distinction between observed summaries and inferential estimates;
- integrated workflows rather than isolated functions;
- a final function-selection guide and reporting checklist.

Heavy bootstrap/Bayesian/simulation results are precomputed by developer scripts and loaded as auditable scientific objects.

## 2. Focused vignettes

Each focused vignette should be approximately 50–60% of the central vignette's length, but deeper within its assigned subject and without copying the entire foundations material.

| File | Primary responsibility |
|---|---|
| `v01-field-data-layout-design-semantics.Rmd` | fieldbook import, coordinates, plot identity, randomization roles, checks, missing cells, pseudoreplication risks |
| `v02-design-aware-baselines-and-spatial-diagnostics.Rmd` | classical/mixed baselines, raw/residual maps, neighborhood summaries, trends, Moran diagnostics, when not to escalate |
| `v03-extensive-variography-anisotropy-model-selection.Rmd` | empirical estimators, lag design, pair clouds, model registry, fit methods, directional variograms, geometric anisotropy, nested specifications, multi-criterion ranking |
| `v04-directional-variograms-anisotropy-nested-models.Rmd` | deeper treatment of directional support, anisotropy parameterization, nested structures, backend parameterization and diagnostic sensitivity; it extends rather than duplicates the integrative 0.3.0 vignette |
| `v05-kriging-and-geostatistical-prediction.Rmd` | ordinary/simple/universal/block/regression kriging, CV, uncertainty, treatment-signal safeguard |
| `v06-design-aware-baselines-and-row-column-models.Rmd` | classical/mixed baselines, random row/column, design semantics, comparability |
| `v07-ar1-ar1-field-models.Rmd` | lattice correlation, Kronecker structure, profile REML, boundaries, missing cells, validation |
| `v08-spats-p-splines-and-spatial-smoothers.Rmd` | SAP/PSANOVA logic, effective dimension, spatial trend, generalized heritability |
| `v09-geostatistical-spde-and-spatial-glmm.Rmd` | likelihood geostatistics, Matérn/SPDE, irregular coordinates, non-Gaussian extensions |
| `v10-model-portfolios-and-precision-gain.Rmd` | guarded likelihood criteria, spatial CV, equivalence/Pareto set, SED/PEV/CV gains |
| `v11-blue-blup-pev-sed-heritability-rank-stability.Rmd` | fixed/random genotype, BLUE/BLUP, PEV, SED, reliability, rank stability |
| `v12-influence-local-anomalies-and-resistant-sensitivity.Rmd` | plot influence, local patch vs bad record, georob/resistant sensitivity, no automatic deletion |
| `v13-spatial-bootstrap-and-model-selection-uncertainty.Rmd` | parametric/conditional/block bootstrap, model-selection frequencies, failure accounting |
| `v14-bayesian-spatial-field-trials.Rmd` | priors, INLA/SPDE, Bayesian AR1×AR1, MCMC/NNGP, posterior predictive checks |
| `v15-simulation-power-and-future-design.Rmd` | known truth, FieldSimR/native simulation, operating characteristics, candidate designs, uncertainty-aware recommendation |
| `v16-reporting-reproducibility-and-validation.Rmd` | tables/figures/report, seeds/hashes/session, heavy-vignette resources, local validation |
| `v17-state-of-the-art-and-backend-crosswalk.Rmd` | R/Python ecosystem, capability registry, parameterization differences, method selection boundaries |

## 3. Length and overlap rules

If the rendered central vignette contains \(L_0\) words, a focused vignette should normally target:

```text
0.50 × L0 ≤ Lfocused ≤ 0.60 × L0
```

This is an editorial target, not a reason to add filler.

A focused vignette may exceed 60% only when:

- a mathematical derivation would otherwise be incomplete;
- a major backend requires a distinct diagnostic workflow;
- numerical validation needs substantial interpretation;
- the user explicitly requests a monographic treatment.

Repeated package setup, generic reporting text and full dataset descriptions should be referenced rather than recopied.

## 4. Three-example rule

Every exported function must appear in at least three pedagogically distinct examples across manuals and/or vignette collection. The preferred pattern is:

1. standard agronomic case;
2. challenging/diagnostic case;
3. integrated workflow case.

The central tutorial does not have to reproduce all three examples for all 75 functions; the complete coverage is distributed across focused vignettes and manuals.

## 5. Heavy-computation rule

The following focused vignettes are expected to contain developer-side precomputed objects:

```text
v07 AR1×AR1 profile/benchmark where expensive
v10 large model portfolios/CV
v13 bootstrap
v14 Bayesian
v15 simulation/power/design optimization
v17 extensive benchmark tables
```

Each stored result includes seed, number of iterations/resamples, backend versions, input hash, package commit/snapshot, runtime and failed-fit counts.

## 6. Final navigation sequence

Recommended reading order:

1. `v00-foundations-to-advanced-tutorial.Rmd`
2. `v01-field-data-layout-design-semantics.Rmd`
3. `v02-design-aware-baselines-and-spatial-diagnostics.Rmd`
4. `v03-extensive-variography-anisotropy-model-selection.Rmd`
5. `v04-directional-variograms-anisotropy-nested-models.Rmd`
6. `v05-kriging-and-geostatistical-prediction.Rmd`
7. `v06-design-aware-baselines-and-row-column-models.Rmd`
8. `v07-ar1-ar1-field-models.Rmd`
9. `v08-spats-p-splines-and-spatial-smoothers.Rmd`
10. `v09-geostatistical-spde-and-spatial-glmm.Rmd`
11. `v10-model-portfolios-and-precision-gain.Rmd`
12. `v11-blue-blup-pev-sed-heritability-rank-stability.Rmd`
13. `v12-influence-local-anomalies-and-resistant-sensitivity.Rmd`
14. `v13-spatial-bootstrap-and-model-selection-uncertainty.Rmd`
15. `v14-bayesian-spatial-field-trials.Rmd`
16. `v15-simulation-power-and-future-design.Rmd`
17. `v16-reporting-reproducibility-and-validation.Rmd`
18. `v17-state-of-the-art-and-backend-crosswalk.Rmd`

The sequence deliberately places design and residual diagnosis before geostatistical sophistication.
