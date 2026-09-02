# agriFieldSpatial 1.0.0 — Consolidated reference and metadata verification

**Verification date:** 2026-09-01  
**Release:** 1.0.0 Consolidated Scientific Release

## Scope and policy

No new methodological citation is introduced solely to label the 1.0.0 freeze. The release inherits the verified methodological literature accumulated during 0.1.0–0.9.0, while this ledger rechecks internal consistency and refreshes the current software-backend metadata used by the package documentation. Article DOI and CRAN package DOI are treated as different identifiers. A DOI is never inferred from title similarity. The historical `geoR` R News article remains without an asserted DOI because the authoritative source used by this project does not provide one.

The files `agriFieldSpatial_verified.bib` and `agriFieldSpatial_verified.ris` contain the same methodological/software citation set. Earlier release-specific ledgers remain provenance records rather than being overwritten.

## Current backend metadata, independently cross-checked

| Package | Version verified | Publication/date | Package DOI | Verification A | Verification B |
|---|---:|---|---|---|---|
| SpATS | 1.0-20 | 2026-05-17 | 10.32614/CRAN.package.SpATS | CRAN package index | independent CRAN mirror/reference manual |
| gstat | 2.1-6 | 2026-03-30 | 10.32614/CRAN.package.gstat | CRAN package index | independent CRAN mirror |
| sommer | 4.4.6 | 2026-07-09 | 10.32614/CRAN.package.sommer | CRAN package index | independent CRAN mirror |
| FieldSimR | 1.4.0 | 2024-08-30 | 10.32614/CRAN.package.FieldSimR | CRAN package index | independent CRAN mirror / project NEWS |
| FielDHub | 1.5.0 | 2026-02-27 | 10.32614/CRAN.package.FielDHub | CRAN package index | independent CRAN mirror |
| spBayes | 0.4-9 | 2026-05-28 | 10.32614/CRAN.package.spBayes | CRAN package index | CRAN reference manual/citation page |
| spNNGP | 1.0.2 | 2026-05-28 | 10.32614/CRAN.package.spNNGP | CRAN package index | independent CRAN reference manual |
| DHARMa | 0.5.0 | 2026-06-01 | 10.32614/CRAN.package.DHARMa | CRAN package index | independent CRAN mirror/project NEWS |
| spdep | 1.4-2 | 2026-02-13 | 10.32614/CRAN.package.spdep | CRAN package index | prior 0.7.0 double-verification ledger |
| georob | 0.3-23 | 2025-01-28 | 10.32614/CRAN.package.georob | CRAN package index | prior 0.7.0 double-verification ledger |
| boot | 1.3-32 | 2025-08-29 | 10.32614/CRAN.package.boot | CRAN package index | prior 0.7.0 double-verification ledger |

Canonical package pages are of the form `https://CRAN.R-project.org/package=<package>`. The frozen source does not assume that these versions will remain current after 2026-09-01; runtime validation records the locally installed backend versions.

## Core methodological records retained after verification

The consolidated bibliography retains, among others, the SpATS field-trial methodology (Rodríguez-Álvarez et al.), gstat methodology (Pebesma), geoR software article (Ribeiro Jr. and Diggle), sommer methodology (Covarrubias-Pazaran), FieldSimR (Werner et al.), FielDHub (Murillo et al.), Bayesian field-trial analysis (Selle et al.), generalized heritability (Oakey et al.), Cullis-type trial precision (Cullis, Smith and Coombes), local indicators of spatial association (Anselin), and the spBayes/spNNGP methodological software papers.

Important inherited corrections remain enforced:

1. The first author of the 2019 field-trial INLA paper is **Maria Lie Selle**.
2. The `geoR` R News article does not receive an invented DOI.
3. CRAN package DOI and methodological-article DOI remain separate records.
4. Package-version metadata are snapshots and do not replace the scientific article metadata.

## Release conclusion

The 1.0.0 bibliography contains no deliberately invented author, title, page range, DOI, package version, or publication date. Backend versions above were refreshed on 2026-09-01. Runtime validation must still record the versions actually installed on the validation machine.
