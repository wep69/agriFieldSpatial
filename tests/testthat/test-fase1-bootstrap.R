# Fase 1 bootstrap regressions: known-truth scenarios for the DGP symmetry,
# conditional simulation, faithful refits, failure denominators, MCSE and
# variogram bounds/pipeline corrections. Truth: exponential field
# psill = 2, range = 3, nugget = 0.5 on an 8 x 10 grid.

.afs_fase1_truth <- function() {
  set.seed(20261225)
  nr <- 8; nc <- 10; n <- nr * nc
  row <- rep(1:nr, each = nc); col <- rep(1:nc, nr)
  genotype <- sample(rep(paste0("G", 1:8), length.out = n))
  block <- rep(1:4, each = 2 * nc)
  D <- as.matrix(dist(cbind(col, row)))
  C <- 2 * exp(-D / 3); diag(C) <- diag(C) + 0.5
  field <- as.numeric(t(chol(C)) %*% rnorm(n))
  geff <- setNames(seq(-1.75, 1.75, length.out = 8), paste0("G", 1:8))
  y <- 10 + geff[genotype] + c(0, 0.4, -0.3, 0.2)[block] + field
  dat <- data.frame(plot_id = paste0("P", 1:n), row = row, col = col,
                    block = block, genotype = genotype, yield = y)
  x <- afs_data(dat, "yield", "plot_id", row = "row", col = "col",
                block = "block", genotype = "genotype")
  list(dat = dat, x = x,
       design = afs_design(x, "rcbd", block = "block", genotype = "genotype",
                           fixed = "genotype", random = "block"))
}
.afs_fase1 <- .afs_fase1_truth()
.afs_fase1_m0 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), .afs_fase1$x)
.afs_fase1_m1 <- afs_fit_geostat(yield ~ factor(block) + factor(genotype), .afs_fase1$x,
                                engine = "native", method = "ml")
.afs_collect_warnings <- function(expr) {
  warns <- character()
  value <- withCallingHandlers(expr, warning = function(w) {
    warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning")
  })
  list(value = value, warnings = warns)
}

test_that("model_boot DGP is symmetric: selection matrix, order-invariant, MCSE", {
  mb <- suppressWarnings(afs_model_boot(
    list(classical = .afs_fase1_m0, geostat = .afs_fase1_m1),
    B = 10, seed = 42, criteria = "aicc"))
  f <- mb$frequencies
  expect_equal(mb$B_total, 20)
  expect_true(all(f$attempted == 10))
  expect_equal(sort(unique(f$dgp)), c("classical", "geostat"))
  sel <- function(dgp, cand) f$selection_frequency[f$dgp == dgp & f$candidate == cand]
  # Known truth is spatial: geostat is re-selected far more often under its
  # own DGP than under the classical DGP (the old first-candidate DGP made
  # this a function of list order instead).
  expect_gt(sel("geostat", "geostat"), sel("classical", "geostat"))
  expect_gte(sel("classical", "classical"), 0.8)
  # MCSE is the plug-in binomial MCSE on the compared denominator.
  p <- f$selection_frequency; n <- f$compared
  expect_equal(f$selection_mcse, sqrt(p * (1 - p) / n))
  expect_true(all(f$selection_frequency_attempted <= f$selection_frequency + 1e-12))
  # Permuting the candidate list with the same seed reproduces the matrix.
  mb2 <- suppressWarnings(afs_model_boot(
    list(geostat = .afs_fase1_m1, classical = .afs_fase1_m0),
    B = 10, seed = 42, criteria = "aicc"))
  f1 <- as.data.frame(f[order(f$dgp, f$candidate), ])
  f2 <- as.data.frame(mb2$frequencies[order(mb2$frequencies$dgp, mb2$frequencies$candidate), ])
  rownames(f1) <- rownames(f2) <- NULL
  expect_equal(f1, f2)
  # Declared mixture: weight 1 on classical means every DGP is classical.
  mix <- suppressWarnings(afs_model_boot(
    list(classical = .afs_fase1_m0, geostat = .afs_fase1_m1),
    B = 4, seed = 42, criteria = "aicc", dgp = "mixture",
    dgp_weights = c(classical = 1, geostat = 0)))
  expect_true(all(mix$status$dgp == "classical"))
  expect_equal(mix$frequencies$attempted[mix$frequencies$dgp == "mixture"], c(4, 4))
})

test_that("comparison failures stay in the attempted denominator", {
  m_alt <- afs_fit_classical(yield ~ factor(genotype), .afs_fase1$x)
  # criteria = "cv" is unavailable for both candidates, so every comparison
  # fails; frequencies must show attempted B with NA conditional frequency.
  mb <- suppressWarnings(afs_model_boot(
    list(full = .afs_fase1_m0, reduced = m_alt),
    B = 4, seed = 3, criteria = "cv"))
  expect_true(all(mb$status$comparison_status == "failed"))
  expect_true(all(mb$frequencies$attempted == 4))
  expect_true(all(mb$frequencies$compared == 0))
  expect_true(all(is.na(mb$frequencies$selection_frequency)))
  expect_true(all(mb$frequencies$selection_frequency_attempted == 0))
  expect_equal(mb$n_compared, 0)
})

test_that("precision_boot DGP is declared and candidate/reference differ", {
  pb <- suppressWarnings(afs_precision_boot(
    .afs_fase1_m1, .afs_fase1_m0, B = 10, metrics = "residual_variance",
    seed = 42, dgp = "both"))
  expect_equal(pb$B_total, 20)
  expect_equal(sort(pb$summary$dgp), c("candidate", "reference"))
  med <- function(d) pb$summary$median[pb$summary$dgp == d]
  # Under the spatial candidate as truth the conditional-variance gain is
  # much larger than under the classical reference (null-like) DGP.
  expect_gt(med("candidate"), med("reference"))
  expect_true(all(pb$summary$attempted == 10))
  expect_true(all(is.finite(pb$summary$probability_gain_positive_mcse)))
  # Default is the candidate DGP, never silently the reference.
  pb1 <- suppressWarnings(afs_precision_boot(
    .afs_fase1_m1, .afs_fase1_m0, B = 3, metrics = "residual_variance", seed = 42))
  expect_equal(pb1$dgp, "candidate")
  expect_true(all(pb1$summary$dgp == "candidate"))
})

test_that("conditional_spatial truly conditions on the observed field", {
  bc <- suppressWarnings(afs_bootstrap(.afs_fase1_m1, method = "conditional_spatial",
                                       B = 200, seed = 7, refit = FALSE))
  bp <- suppressWarnings(afs_bootstrap(.afs_fase1_m1, method = "parametric",
                                       B = 200, seed = 7, refit = FALSE))
  Yc <- sapply(bc$replicates, function(z) z$response)
  Yp <- sapply(bp$replicates, function(z) z$response)
  y <- .afs_fase1$x$yield
  expect_false(identical(Yc[, 1], Yp[, 1]))
  # Conditional replicates track the realised field and have smaller
  # marginal variance than unconditional parametric replicates.
  expect_gt(cor(rowMeans(Yc), y), 0.9)
  expect_gt(cor(rowMeans(Yc), y), cor(rowMeans(Yp), y))
  expect_lt(mean(apply(Yc, 1, var)), 0.65 * mean(apply(Yp, 1, var)))
  # Non-native engines refuse rather than silently simulating parametrically.
  expect_error(suppressWarnings(afs_bootstrap(.afs_fase1_m0, method = "conditional_spatial",
                                              B = 2, seed = 1, refit = FALSE)),
               "conditional_spatial")
})

test_that("refits preserve rowcol, nlme AR1/GLS, AR1xAR1 rho and ML/REML", {
  skip_if_not_installed("lme4"); skip_if_not_installed("nlme")
  x <- .afs_fase1$x; d <- .afs_fase1$design
  refit_on_sim <- function(model) {
    set.seed(2)
    yy <- agriFieldSpatial:::afs_simulate_model_response(model, "parametric")
    agriFieldSpatial:::afs_refit_model_template(model, agriFieldSpatial:::afs_recanonicalize_response(model$data, yy))
  }
  # Row-column: full (1|block)+(1|row)+(1|col) structure survives.
  rc <- afs_fit_rowcol(yield ~ factor(genotype), x, d)
  rf <- refit_on_sim(rc)
  expect_equal(rf$engine, "lme4"); expect_equal(rf$role, "row_column")
  expect_equal(deparse(rf$formula), deparse(rc$formula))
  expect_equal(rf$spatial_structure, "row_column")
  # Mixed baseline ML stays ML.
  mm <- afs_fit_mixed(yield ~ factor(genotype), random = ~1 | block,
                      data = x, design = d, engine = "lme4", REML = FALSE)
  expect_false(refit_on_sim(mm)$REML)
  # nlme lme ML: simulation (no simulate.lme method exists) and refit.
  mn <- afs_fit_mixed(yield ~ factor(genotype), random = ~1 | block,
                      data = x, design = d, engine = "nlme", REML = FALSE)
  rf <- refit_on_sim(mn)
  expect_equal(rf$engine, "nlme"); expect_false(rf$REML)
  expect_true(inherits(rf$fit, "lme"))
  # nlme AR1: fixed rho stays fixed at the declared value; estimated rho is
  # re-estimated (fixed flag FALSE), correlation structure never dropped.
  a_fixed <- suppressWarnings(afs_fit_ar1(yield ~ factor(block) + factor(genotype), x,
                                          axis = "col", group = "row", rho = 0.4,
                                          estimate_rho = FALSE, engine = "nlme"))
  rf <- refit_on_sim(a_fixed)
  expect_equal(rf$rho, 0.4)
  expect_true(isTRUE(attr(rf$fit$modelStruct$corStruct, "fixed")))
  a_est <- suppressWarnings(afs_fit_ar1(yield ~ factor(block) + factor(genotype), x,
                                        axis = "col", group = "row", rho = 0.4,
                                        estimate_rho = TRUE, engine = "nlme"))
  rf <- refit_on_sim(a_est)
  expect_false(isTRUE(attr(rf$fit$modelStruct$corStruct, "fixed")))
  expect_true(inherits(rf$fit$modelStruct$corStruct, "corAR1"))
  # nlme geostatistical GLS template (constructed directly because the
  # public nlme geostat fitter is outside this front): corExp + nugget + ML
  # must survive simulation and refit.
  dd <- as.data.frame(x); dd$.afs_x <- dd$col; dd$.afs_y <- dd$row
  gls_fit <- nlme::gls(yield ~ factor(block) + factor(genotype), data = dd,
                       correlation = nlme::corExp(form = ~.afs_x + .afs_y, nugget = TRUE),
                       method = "ML", na.action = stats::na.exclude)
  ng <- agriFieldSpatial:::afs_model_bundle(gls_fit, x, NULL, yield ~ factor(block) + factor(genotype),
                         engine = "nlme", role = "geostatistical_likelihood", REML = FALSE,
                         backend_diagnostics = list(covariance = "exponential"))
  ng$covariance_family <- "exponential"
  rf <- refit_on_sim(ng)
  expect_equal(rf$engine, "nlme"); expect_false(rf$REML)
  expect_true(inherits(rf$fit$modelStruct$corStruct, "corExp"))
  expect_true(isTRUE(attr(rf$fit$modelStruct$corStruct, "nugget")))
  # AR1xAR1: fixed rho stays fixed; partially estimated rho keeps the fixed
  # component; an ML template refits under ML, not silently REML.
  ax <- afs_fit_ar1xar1(yield ~ factor(genotype), x, d,
                        spec = afs_ar1xar1(rho_row = 0.5, rho_col = 0.3,
                                           estimate = "none", nugget = TRUE))
  rf <- refit_on_sim(ax)
  expect_equal(c(rf$rho_row, rf$rho_col), c(0.5, 0.3))
  ax_ml <- ax; ax_ml$REML <- FALSE
  set.seed(2)
  yy <- agriFieldSpatial:::afs_simulate_model_response(ax, "parametric")
  rf_ml <- agriFieldSpatial:::afs_refit_model_template(ax_ml, agriFieldSpatial:::afs_recanonicalize_response(ax$data, yy))
  expect_false(rf_ml$REML); expect_false(rf_ml$fit$REML)
  ax_row <- afs_fit_ar1xar1(yield ~ factor(genotype), x, d,
                            spec = afs_ar1xar1(rho_col = 0.3, estimate = "row",
                                               nugget = TRUE))
  expect_equal(refit_on_sim(ax_row)$rho_col, 0.3)
})

test_that("cluster degeneracy warns and spatial-block replicates vary", {
  x <- .afs_fase1$x
  # Unique cluster sizes: every cluster's only same-size donor is itself.
  sizes <- c(2, 3, 4, 6, 10, 15, 40)
  labels <- rep(paste0("C", seq_along(sizes)), times = sizes)
  got <- .afs_collect_warnings(afs_bootstrap(
    .afs_fase1_m0, method = "design_cluster", cluster = labels,
    B = 5, seed = 1, refit = FALSE))
  expect_true(any(grepl("AFS_W_BOOTSTRAP_DEGENERATE", got$warnings)))
  resps <- sapply(got$value$replicates, function(z) z$response)
  expect_true(all(apply(resps, 1, function(r) length(unique(r)) == 1L)))
  # Moving spatial blocks produce genuinely varying replicates.
  bsb <- suppressWarnings(afs_bootstrap(.afs_fase1_m0, method = "spatial_block",
                                        B = 10, seed = 1, refit = FALSE))
  resps <- sapply(bsb$replicates, function(z) z$response)
  expect_gt(mean(apply(resps, 1, sd)), 0)
  expect_true(grepl("moving-block", bsb$semantics))
})

test_that("rank bootstrap declares estimand and keeps attempted denominator", {
  skip_if_not_installed("lme4")
  x <- .afs_fase1$x
  d_rand <- afs_design(x, "rcbd", block = "block", genotype = "genotype",
                       random = c("block", "genotype"))
  mr <- afs_fit_mixed(yield ~ 1, random = ~(1 | genotype) + (1 | block),
                      data = x, design = d_rand, engine = "lme4")
  got <- .afs_collect_warnings(afs_rank_boot(mr, B = 8, top_k = 2, seed = 5))
  rb <- got$value
  expect_true(any(grepl("AFS_W_BOOTSTRAP_ESTIMAND", got$warnings)))
  expect_equal(rb$role, "random")
  expect_gt(rb$n_success, 0)
  expect_true(all(rb$top_k$attempted == 8))
  expect_true(all(rb$top_k$probability_top_k_attempted <=
                  rb$top_k$probability_top_k + 1e-12))
  expect_true(all(is.finite(rb$top_k$probability_top_k_mcse)))
})

test_that("variogram bootstrap refits the pipeline under bounds, by DGP family", {
  v <- afs_variogram(.afs_fase1_m0, n_lags = 6)
  fl <- suppressWarnings(afs_variogram_fit(
    v, candidates = afs_variogram_candidates(v, families = c("exponential", "spherical"))))
  vb <- suppressWarnings(afs_variogram_boot(fl, B = 4, seed = 9))
  expect_true(grepl("baseline-refit", vb$pipeline))
  expect_equal(sort(unique(vb$selection_frequency$dgp_family)),
               c("exponential", "spherical"))
  expect_true(all(vb$selection_frequency$attempted == 4))
  # No exploded parameters: every draw respects the declared bounds.
  expect_true(all(vb$draws$range <= vb$bounds$exponential$range[2] * (1 + 1e-6),
                  na.rm = TRUE))
  expect_true(all(vb$draws$psill <= vb$bounds$exponential$psill[2] * (1 + 1e-6),
                  na.rm = TRUE))
  expect_true("boundary" %in% names(vb$draws))
  expect_true(all(c("selection_mcse_attempted", "boundary_fraction") %in%
                  names(vb$selection_frequency)))
  expect_true(nrow(vb$parameter_summary) > 0)
  # The replicate variogram comes from a refitted baseline on generated
  # data, not from inserting a zero-mean field as the raw response.
  rep1 <- vb$replicates[[1]]
  expect_true(isTRUE(rep1$vgm$adjusted))
  expect_false(identical(rep1$vgm$source_model$data_hash, .afs_fase1_m0$data_hash))
  # Moving spatial-block variogram replicates are not degenerate rotations.
  vb2 <- suppressWarnings(afs_variogram_boot(fl[[1]], method = "spatial_block",
                                             B = 6, seed = 9))
  expect_true(all(vb2$selection_frequency$attempted == 6))
  expect_gt(sd(vb2$draws$psill, na.rm = TRUE), 0)
})

test_that("small B warns and quantile MCSE is calibrated on known truth", {
  expect_warning(afs_bootstrap(.afs_fase1_m0, B = 5, seed = 1, refit = FALSE),
                 "AFS_W_BOOTSTRAP_SMALL_B")
  set.seed(11)
  z <- rnorm(2000)
  # True MCSE of the sample median of N(0,1) at n = 2000 is
  # sqrt(0.25/2000)/dnorm(0) ~ 0.028; spacing estimate must be close.
  mcse <- agriFieldSpatial:::afs_boot_quantile_mcse(z, 0.5)
  expect_gt(mcse, 0.015); expect_lt(mcse, 0.05)
})
