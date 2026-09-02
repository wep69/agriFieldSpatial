# Heavy-vignette precomputation protocol — agriFieldSpatial 1.0.0

Heavy examples involving bootstrap, Bayesian models, simulation-based power or large model portfolios must be computed explicitly by a developer and stored as derived artifacts. Vignette rendering must not trigger these analyses invisibly.

1. Validate the required optional backend locally.
2. Fix data fixture, seed, model specification, backend version and requested replication count.
3. Run `tools/precompute_heavy_vignettes.R` or an equivalent audited script.
4. Save a compact RDS result plus a sidecar metadata record containing seed, input SHA-256, requested/successful/failed replication counts, runtime, R version and backend versions.
5. Vignette code may load the precomputed object but must label it as precomputed and must not present teaching simulations as field evidence.
6. Any change to data, model specification, backend version or inference settings requires regeneration and a new hash.
7. The assembly environment for the 1.0.0 source snapshot did not contain R, so no new heavy result is claimed as executed there.
