#' Design-aware and spatial bootstrap engine
#'
#' Resampling is explicit about the dependence unit and about the
#' data-generating process (DGP). Independent plot bootstrap is intentionally
#' not offered as a default method for field experiments.
#'
#' @details
#' DGP semantics by `method` (all plug-in: fitted fixed effects and
#' covariance/variance parameters are treated as known truth, so parameter
#' uncertainty of the template fit itself is not propagated):
#' * `parametric`: new response from the fitted model with NEW latent
#'   effects (random effects / spatial field drawn unconditionally).
#' * `conditional_spatial`: native geostatistical/AR1xAR1 models only. The
#'   latent spatial/random field is drawn from its Gaussian conditional
#'   distribution given the observed response, plus fresh nugget noise. This
#'   is a conditional (posterior-predictive-style) replicate at the same
#'   plots, not an unconditional field; with a zero nugget it degenerates to
#'   the observed response and a warning is issued.
#' * `spatial_block`: moving-block bootstrap of (leverage-scaled, for
#'   classical fits) residuals over contiguous blocks of the complete
#'   row/column grid, added to fitted values; with explicit `block` labels,
#'   whole labelled blocks of residuals are transplanted between same-size
#'   blocks, aligned by genotype/treatment and relative position when the
#'   design structure matches.
#' * `design_cluster`: whole-cluster residual transplant between same-size
#'   clusters (aligned as above). Degenerate support (clusters whose only
#'   same-size donor is themselves, fewer distinct donor combinations than
#'   `B`, or fewer than five clusters) triggers an explicit warning because
#'   replicates then repeat and bootstrap variance is understated.
#'
#' Failed replicates remain in the attempted denominator; the object reports
#' the failure rate with its Monte Carlo standard error (MCSE). `B` below
#' 199 triggers a small-B warning: percentile intervals and frequencies at
#' that size are smoke tests, not inference. Parametric/conditional draws
#' for the classical, lme4, nlme and native spatial engines are generated in
#' canonical `plot_id` order, so the same seed gives the same per-plot
#' realisation whatever order the input rows were supplied in.
#'
#' @param model Optional fitted `afs_model` used for simulation/refitting.
#' @param data Optional canonical data when a model is not required by the route.
#' @param design Optional `AfsDesign`.
#' @param method Parametric, conditional-spatial, spatial-block, or design-cluster bootstrap.
#' @param B Number of bootstrap replicates.
#' @param block Spatial-block definition; a column name or vector aligned to plots.
#' @param cluster Experimental cluster definition; defaults to declared block when available.
#' @param refit Refit the model on every resampled response.
#' @param seed Reproducibility seed.
#' @param parallel Use optional `future.apply`.
#' @param spec Optional `AfsBootstrapSpec`.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_bootstrap` retaining per-replicate seeds, failures, recipes,
#'   DGP declaration, failure-rate MCSE, and optional refits.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_bootstrap(m,method="parametric",B=5,seed=7,refit=FALSE)
#' afs_bootstrap(m,method="design_cluster",B=5,cluster="block",seed=7,refit=FALSE)
#' \dontrun{afs_bootstrap(m,method="spatial_block",B=999,seed=7,refit=TRUE)}
#' @export
afs_bootstrap <- function(model = NULL, data = NULL, design = NULL,
                          method = c("parametric","conditional_spatial","spatial_block","design_cluster"),
                          B = 999, block = NULL, cluster = NULL, refit = TRUE,
                          seed = NULL, parallel = FALSE, spec = NULL, ...) {
  method_missing <- missing(method); B_missing <- missing(B)
  seed_missing <- missing(seed); parallel_missing <- missing(parallel)
  if (!is.null(spec)) {
    if (!afs_is_s7(spec, AfsBootstrapSpec)) afs_abort("AFS_E_ARGUMENT", "`spec` must be an `AfsBootstrapSpec`.")
    if (method_missing && !is.null(afs_prop(spec, "method"))) method <- afs_prop(spec, "method")
    if (B_missing && !is.null(afs_prop(spec, "B"))) B <- afs_prop(spec, "B")
    if (seed_missing && !is.null(afs_prop(spec, "seed"))) seed <- afs_prop(spec, "seed")
    if (parallel_missing && !is.null(afs_prop(spec, "parallel"))) parallel <- afs_prop(spec, "parallel")
    ru <- afs_prop(spec, "resampling_unit")
    if (is.null(block) && identical(method, "spatial_block")) block <- ru
    if (is.null(cluster) && identical(method, "design_cluster")) cluster <- ru
  }
  method <- afs_match(method, c("parametric","conditional_spatial","spatial_block","design_cluster"), "method")
  afs_assert_flag(refit, "refit"); afs_assert_flag(parallel, "parallel")
  if (is.null(model) || !afs_is_model(model)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The general bootstrap engine requires a fitted `afs_model` so the response-generating process and refit recipe are explicit.")
  }
  if (!is.null(data) && !identical(attr(afs_get_data(data), "afs_hash", exact = TRUE), model$data_hash)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "Explicit `data` must match the fitted model data state.")
  }
  if (!is.null(design) && !identical(afs_prop(design, "metadata")$data_hash, model$data_hash)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "Explicit `design` does not match the fitted model data state.")
  }
  seeds <- afs_seed_stream(B, seed)
  afs_boot_warn_small_B(B, "afs_bootstrap")

  # Pre-flight degeneracy / semantics checks, warned once (not per replicate).
  degeneracy <- NULL
  if (method == "design_cluster") {
    labels <- afs_group_labels(model, cluster, "cluster")
    degeneracy <- afs_boot_warn_cluster_degeneracy(labels, B, "design_cluster")
  } else if (method == "spatial_block" && !is.null(block)) {
    labels <- afs_group_labels(model, block, "block")
    degeneracy <- afs_boot_warn_cluster_degeneracy(labels, B, "spatial_block (labelled blocks)")
  } else if (method == "conditional_spatial" &&
             !model$engine %in% c("native_geostat", "native_ar1xar1", "sommer_profile")) {
    # Explicitly requested conditioning on a latent field this backend does
    # not retain: fail upfront, never as B silent parametric replicates.
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
      "`conditional_spatial` requires a fitted native geostatistical or AR1xAR1 covariance model ",
      "(latent field conditioned on the observed response); backend `", model$engine,
      "` has no validated conditional latent-field route. Use `parametric` for its unconditional plug-in DGP."))
  } else if (method == "conditional_spatial") {
    nugget <- afs_boot_native_covariance(model)$nugget
    if (!is.finite(nugget) || nugget <= 0) {
      afs_warn("AFS_W_BOOTSTRAP_DEGENERATE", paste0(
        "`conditional_spatial` with a zero fitted nugget conditions on the latent field ",
        "that equals the observed response, so every replicate is (numerically) the observed ",
        "response itself. Use `parametric` for unconditional field replicates."))
    }
  }
  semantics <- switch(method,
    parametric = "plug-in parametric DGP: fitted model as truth, latent effects drawn new (unconditional)",
    conditional_spatial = "plug-in conditional DGP: latent spatial/random field drawn given the observed response, plus fresh nugget noise",
    spatial_block = if (!is.null(block)) "labelled spatial-block residual transplant between same-size blocks, aligned by design position when possible"
                    else "moving-block bootstrap of residuals over contiguous grid blocks, added to fitted values",
    design_cluster = "whole-cluster residual transplant between same-size clusters, aligned by design position when possible")

  one <- function(s) {
    res <- afs_boot_try(afs_with_seed(s, {
      yy <- afs_simulate_model_response(model, method, block = block, cluster = cluster)
      bd <- afs_recanonicalize_response(model$data, yy,
                                        metadata_note = paste0("bootstrap method=", method, " seed=", s))
      rf <- if (refit) afs_refit_model_template(model, bd) else NULL
      list(status = "ok", seed = as.integer(s),
           data_hash = attr(bd, "afs_hash", exact = TRUE),
           response = yy, refit = rf, message = NA_character_)
    }))
    if (res$ok) {
      out <- res$value; out$warnings <- res$warnings; out
    } else {
      list(status = "failed", seed = as.integer(s), data_hash = NA_character_,
           response = NULL, refit = NULL, message = res$error, warnings = res$warnings)
    }
  }
  reps <- if (parallel) {
    if (!requireNamespace("future.apply", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "`parallel=TRUE` requires optional package `future.apply`.")
    future.apply::future_lapply(seeds, one, future.seed = TRUE)
  } else lapply(seeds, one)

  stat <- tibble::tibble(
    replicate = seq_along(reps),
    seed = vapply(reps, `[[`, integer(1), "seed"),
    status = vapply(reps, `[[`, character(1), "status"),
    message = vapply(reps, function(z) z$message %||% NA_character_, character(1)),
    warnings = vapply(reps, function(z) paste(z$warnings %||% character(), collapse = " | "), character(1))
  )
  fail <- stat[stat$status != "ok", , drop = FALSE]
  n_success <- sum(stat$status == "ok")
  failure_rate <- if (length(reps)) nrow(fail) / length(reps) else NA_real_
  if (nrow(fail)) {
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      nrow(fail), " of ", B, " bootstrap replicates failed and remain in the attempted denominator. ",
      "First failure: ", fail$message[[1L]]))
  }
  structure(
    list(method = method, B = as.integer(B), B_total = as.integer(B), seed = seed, seeds = seeds,
         replicates = reps, status = stat, failures = fail,
         n_attempted = as.integer(B), n_success = n_success, n_failed = nrow(fail),
         failure_rate = failure_rate,
         failure_rate_mcse = afs_boot_mcse_prop(failure_rate, B),
         summary = tibble::tibble(attempted = as.integer(B), successful = n_success,
                                  failed = nrow(fail), failure_rate = failure_rate,
                                  failure_rate_mcse = afs_boot_mcse_prop(failure_rate, B)),
         refit = refit, model_hash = model$model_hash, data_hash = model$data_hash,
         dgp = afs_boot_dgp_declaration(list(model), model$engine %||% "model"),
         semantics = semantics, degeneracy = degeneracy, spec = spec,
         routing_log = tibble::tibble(step = "bootstrap", method = method, B = as.integer(B),
                                      success = n_success, failed = nrow(fail),
                                      rule = semantics)),
    class = "afs_bootstrap")
}
