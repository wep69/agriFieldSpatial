test_that("1.0.0 analytical API is frozen; Fase 2/3 add only declared exports", {
  expected_functions <- c(
    "afs_anisotropy",
    "afs_ar1xar1",
    "afs_ar1xar1_diagnose",
    "afs_ar1xar1_profile",
    "afs_bayes_ar1xar1",
    "afs_bayes_mcmc",
    "afs_bayes_spde",
    "afs_blue",
    "afs_blup",
    "afs_bootstrap",
    "afs_capabilities",
    "afs_cokrige",
    "afs_compare",
    "afs_data",
    "afs_design",
    "afs_design_candidates",
    "afs_design_evaluate",
    "afs_design_recommend",
    "afs_doctor",
    "afs_effective_dimension",
    "afs_field_map",
    "afs_fit_ar1",
    "afs_fit_ar1xar1",
    "afs_fit_baseline",
    "afs_fit_classical",
    "afs_fit_geostat",
    "afs_fit_mixed",
    "afs_fit_rowcol",
    "afs_fit_spatial_glmm",
    "afs_fit_spats",
    "afs_fit_spde",
    "afs_heatmap",
    "afs_heritability",
    "afs_influence",
    "afs_krige",
    "afs_krige_block",
    "afs_krige_cv",
    "afs_krige_surface",
    "afs_layout",
    "afs_local_anomaly",
    "afs_model_boot",
    "afs_moran",
    "afs_neighbor_map",
    "afs_outlier",
    "afs_pev",
    "afs_plan",
    "afs_power",
    "afs_precision_boot",
    "afs_precision_gain",
    "afs_rank_boot",
    "afs_rank_stability",
    "afs_regression_krige",
    "afs_report",
    "afs_residual_map",
    "afs_robust_sensitivity",
    "afs_roles",
    "afs_sed",
    "afs_simulate",
    "afs_simulate_design",
    "afs_simulate_field",
    "afs_simulate_spatial",
    "afs_spatial_residuals",
    "afs_spatial_signal",
    "afs_spatial_trend",
    "afs_trend",
    "afs_validate",
    "afs_variogram",
    "afs_variogram_boot",
    "afs_variogram_candidates",
    "afs_variogram_cloud",
    "afs_variogram_directional",
    "afs_variogram_fit",
    "afs_variogram_nested",
    "afs_variogram_rank",
    "afs_workflow",
    # Fase 2 presentation layer (no new analytical estimator):
    "afs_palettes", "theme_afs", "tidy", "glance", "autoplot",
    # Fase 3 uncertainty/calibration layer:
    "afs_posterior_summary", "afs_posterior_decision",
    "afs_bayes_prior_sensitivity", "afs_calibration"
  )
  expected_classes <- c("AfsField", "AfsDesign", "AfsSpatialPlan", "AfsVariogramSpec", "AfsModelSpec", "AfsBootstrapSpec", "AfsBayesSpec", "AfsDesignTarget")
  ns <- getNamespaceExports("agriFieldSpatial")
  expect_setequal(ns, c(expected_functions, expected_classes))
  expect_length(expected_functions, 84L) # 75 analytical + 5 presentation + 4 Fase 3
  expect_length(expected_classes, 8L)
  for (nm in expected_functions) expect_true(is.function(getExportedValue("agriFieldSpatial", nm)), info = nm)
})

test_that("1.0.0 teaching fixtures are distributed as exact extdata resources", {
  expected_rows <- c(
    afs_wheat_grid = 216L,
    afs_maize_rcbd = 20L,
    afs_soy_augmented = 36L,
    afs_cotton_anisotropy = 140L,
    afs_horticulture_irregular = 80L,
    afs_no_spatial_signal = 96L,
    afs_ar1xar1_truth = 120L,
    afs_matern_truth = 100L,
    afs_influence_case = 144L,
    afs_design_history = 60L
  )
  for (nm in names(expected_rows)) {
    f <- system.file("extdata", paste0(nm, ".csv"), package = "agriFieldSpatial")
    expect_true(nzchar(f), info = nm)
    expect_equal(nrow(utils::read.csv(f, check.names = FALSE)), unname(expected_rows[[nm]]), info = nm)
  }
})

test_that("1.0.0 plans identify the consolidated release", {
  d <- data.frame(
    plot = paste0("P", 1:8), row = rep(1:2, each = 4), col = rep(1:4, 2),
    block = rep(1:2, each = 4), trt = rep(LETTERS[1:4], 2), y = seq_len(8)
  )
  x <- afs_data(d, "y", "plot", row = "row", col = "col", block = "block", treatment = "trt")
  des <- afs_design(x, "rcbd", block = "block", treatment = "trt", fixed = "treatment", random = "block")
  p <- afs_plan(x, des, goal = "inference", spatial = "screen", strict = FALSE)
  expect_identical(S7::prop(p, "metadata")$release, "1.0.0")
})
