# `agriFieldSpatial`
## Reference and software-metadata verification audit

**Audit date:** 2026-08-31  
**Rule:** key references are checked against two independent or authoritative metadata sources whenever possible.  
**Status:** this is a dated audit snapshot. Package versions must be refreshed before every formal release and manuscript submission.

## 1. Methodological and software-paper references

| Key | Verified citation | DOI | Source 1 | Source 2 | Status |
|---|---|---|---|---|---|
| Oakey2006 | Oakey, H.; Verbyla, A.; Pitchford, W.; Cullis, B.; Kuchel, H. (2006). Joint modeling of additive and non-additive genetic line effects in single field trials. *Theoretical and Applied Genetics*, 113(5), 809–819. | 10.1007/s00122-006-0333-z | PubMed PMID 16896718 | Springer/independent DOI metadata | VERIFIED 2026-09-01 |
| Cullis2006 | Cullis, B. R.; Smith, A. B.; Coombes, N. E. (2006). On the design of early generation variety trials with correlated data. *Journal of Agricultural, Biological, and Environmental Statistics*, 11(4), 381–393. | 10.1198/108571106X154443 | INIST-CNRS bibliographic record | Crossref/OpenAIRE metadata | VERIFIED 2026-09-01 |
| RodriguezAlvarez2018 | Rodríguez-Álvarez, M. X.; Boer, M. P.; van Eeuwijk, F. A.; Eilers, P. H. C. (2018). Correcting for spatial heterogeneity in plant breeding experiments with P-splines. *Spatial Statistics*, 23, 52–71. | 10.1016/j.spasta.2017.10.003 | Elsevier/ScienceDirect article record | SpATS citation/documentation and repository metadata | VERIFIED |
| Pebesma2004 | Pebesma, E. J. (2004). Multivariable geostatistics in S: the gstat package. *Computers & Geosciences*, 30, 683–691. | 10.1016/j.cageo.2004.03.012 | Elsevier/ScienceDirect | official `gstat` CITATION page | VERIFIED |
| RibeiroDiggle2001 | Ribeiro Jr., P. J.; Diggle, P. J. (2001). geoR: A package for geostatistical analysis. *R News*, 1(2), 14–18. | — | R Journal historical article page | R News 1/2 table of contents | VERIFIED; NO DOI ASSERTED |
| CovarrubiasPazaran2016 | Covarrubias-Pazaran, G. (2016). Genome-Assisted Prediction of Quantitative Traits Using the R Package sommer. *PLOS ONE*, 11(6), e0156744. | 10.1371/journal.pone.0156744 | PLOS ONE | PubMed Central | VERIFIED |
| Werner2024 | Werner, C. R.; Gemenet, D. C.; Tolhurst, D. J. (2024). FieldSimR: an R package for simulating plot data in multi-environment field trials. *Frontiers in Plant Science*, 15, 1330574. | 10.3389/fpls.2024.1330574 | Frontiers | PubMed Central | VERIFIED |
| Murillo2021 | Murillo, Didier A.; Gezan, Salvador A.; Heilman, Ana M.; Walk, Thomas C.; Aparicio, Johan S.; Horsley, Richard D. (2021). FielDHub: A Shiny App for Design of Experiments in Life Sciences. *Journal of Open Source Software*, 6(61), 3122. | 10.21105/joss.03122 | JOSS | project/package metadata | VERIFIED |
| Gilmour1997 | Gilmour, A. R.; Cullis, B. R.; Verbyla, A. P. (1997). Accounting for Natural and Extraneous Variation in the Analysis of Field Experiments. *Journal of Agricultural, Biological, and Environmental Statistics*, 2(3), 269–293. | 10.2307/1400446 | bibliographic repository record | independent metadata record/stable DOI record | VERIFIED |
| Selle2019 | Selle, M. L.; Steinsland, I.; Hickey, J. M.; Gorjanc, G. (2019). Flexible modelling of spatial variation in agricultural field trials with the R package INLA. *Theoretical and Applied Genetics*, 132, 3277–3293. | 10.1007/s00122-019-03424-y | Springer Nature | PubMed Central | VERIFIED |
| FinleyBanerjeeCarlin2007 | Finley, A. O.; Banerjee, S.; Carlin, B. P. (2007). spBayes: An R Package for Univariate and Multivariate Hierarchical Point-referenced Spatial Models. *Journal of Statistical Software*, 19(4), 1–24. | 10.18637/jss.v019.i04 | JSS | PubMed Central | VERIFIED |
| FinleyDattaBanerjee2022 | Finley, A. O.; Datta, A.; Banerjee, S. (2022). spNNGP R Package for Nearest Neighbor Gaussian Process Models. *Journal of Statistical Software*, 103(5), 1–40. | 10.18637/jss.v103.i05 | JSS | package citation/metadata | VERIFIED |
| Muller2022 | Müller, S.; Schüler, L.; Zech, A.; Heße, F. (2022). GSTools v1.3: a toolbox for geostatistical modelling in Python. *Geoscientific Model Development*, 15, 3161–3182. | 10.5194/gmd-15-3161-2022 | Copernicus GMD article | GMD citation metadata | VERIFIED |

### Important bibliographic note

The classic `geoR` article is retained with journal/volume/issue/pages and **without a DOI**, because the authoritative R News/R Journal historical records inspected do not provide one. A DOI must not be invented or replaced by the CRAN package DOI.

## 2. Current R software metadata snapshot

| Package | Version checked | Publication date | Package DOI / source status | Intended role |
|---|---:|---|---|---|
| S7 | 0.2.2 | 2026-04-22 | 10.32614/CRAN.package.S7 | formal specification classes |
| gstat | 2.1-6 | 2026-03-30 | 10.32614/CRAN.package.gstat | variography, kriging, simulation |
| SpATS | 1.0-20 | 2026-05-17 | 10.32614/CRAN.package.SpATS | 2D P-spline field-trial backend |
| statgenSTA | 1.0.15 | 2025-06-24 | 10.32614/CRAN.package.statgenSTA | benchmark/interoperability |
| geoR | 1.9-6 | 2025-08-29 | 10.32614/CRAN.package.geoR | likelihood/Bayesian geostatistics |
| sommer | 4.4.6 | 2026-07-09 | 10.32614/CRAN.package.sommer | mixed/genetic/spatial models |
| FielDHub | 1.5.0 | 2026-02-27 | 10.32614/CRAN.package.FielDHub | future design generation |
| FieldSimR | 1.4.0 on CRAN mirrors consulted; 1.4.2 on project/R-universe build consulted 2026-09-01 | version source differs across repositories; do not conflate the records | 10.32614/CRAN.package.FieldSimR | field-error simulation |
| desplot | 1.11 | 2026-08-21 | 10.32614/CRAN.package.desplot | field-plan visualization |
| georob | 0.3-23 | 2025-01-28 | 10.32614/CRAN.package.georob | resistant geostatistics |
| glmmTMB | 1.1.14 | 2026 | 10.32614/CRAN.package.glmmTMB | non-Gaussian spatial covariance |
| spBayes | 0.4-9 | 2026-05-28 | 10.32614/CRAN.package.spBayes | Bayesian MCMC spatial models |
| spNNGP | 1.0.2 | 2026-05-28 | 10.32614/CRAN.package.spNNGP | scalable Bayesian NNGP |
| INLA | stable repository snapshot 26.08.07 | 2026-08-07 | official R-INLA repository, not CRAN | SPDE/Matérn and structured Bayes |

These are audit-date versions, not hard-coded minimum versions. `afs_capabilities()` should inspect the installed runtime version and adapters should declare explicit minimum-version policies only after numerical validation.

## 3. Python optional-backend snapshot

| Package | Version/source snapshot checked | Intended role |
|---|---:|---|
| PyMC | 6.3.1 (PyPI, 2026-08-16) | expert custom Bayesian GP |
| scikit-gstat | 1.0.23 (PyPI, 2026-01-15) | independent variogram/cross-validation checks |
| PyKrige | 1.7.3 (2025-10-16 release metadata) | kriging cross-checks |
| GSTools | 1.7.0 package line checked; core components may version separately | covariance families, random fields and kriging cross-checks |

Python is optional. No Python package is required to install or use the R-first core.

## 4. Double-verification procedure for future releases

For every new bibliographic item:

1. retrieve publisher/journal metadata or official software citation;
2. retrieve Crossref, PubMed, JOSS, R Journal, CRAN CITATION, repository metadata, or another authoritative independent record;
3. compare title, authors, year, venue, volume, issue, pages/article number and DOI;
4. resolve the DOI and confirm it represents that exact item;
5. store the audit date and both source identifiers;
6. mark unresolved conflicts `PENDING`;
7. generate BibTeX/RIS only from verified fields.

For package versions:

1. check canonical CRAN or official repository;
2. cross-check documentation/CITATION/second mirror when practical;
3. record the date because package versions are time-sensitive;
4. do not cite a mirror's stale version when the canonical/current source differs.

## 5. Sources inspected in this audit

Primary/current sources include canonical CRAN package pages, R package documentation/CITATION pages, Elsevier/ScienceDirect, Springer Nature, PLOS ONE, Frontiers in Plant Science, Journal of Statistical Software, Journal of Open Source Software, PubMed Central, the R Journal historical archive, Copernicus Geoscientific Model Development and the official R-INLA repository.

This audit deliberately distinguishes a **package DOI** such as `10.32614/CRAN.package.gstat` from the DOI of the associated methodological publication.
