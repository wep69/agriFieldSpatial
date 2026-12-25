#' Bootstrap model-selection and equivalence uncertainty
#'
#' Refits a frozen candidate set on the same generated response in every
#' replicate and reports how often each candidate is selected / remains in
#' the equivalent (Pareto) set. The data-generating process (DGP) is declared
#' and symmetric in the candidates: list order never determines the DGP.
#'
#' @details
#' `dgp = "each_candidate"` (default) simulates `B` replicates under EACH
#' candidate as plug-in truth (new latent effects), refits every candidate to
#' each generated response, and returns the full selection matrix: rows are
#' the DGP candidate, columns the selected candidate. Diagonal entries are
#' re-selection frequencies when that candidate is true; off-diagonal entries
#' are confusion frequencies. Total replicates are `B * length(candidates)`.
#' Per-DGP seed streams are attached to candidate identity, so permuting the
#' candidate list with the same `seed` reproduces the same matrix.
#'
#' `dgp = "mixture"` simulates `B` replicates in total, drawing the DGP
#' candidate per replicate with declared `dgp_weights` (equal by default;
#' supply e.g. AIC/Bayes weights explicitly if that is the intended mixture).
#' Frequencies are then conditional on that mixture, and the realised DGP of
#' every replicate is retained.
#'
#' Selection means membership in the set returned by `afs_compare()` (the
#' non-dominated/equivalent set under the requested criteria), not a forced
#' unique winner; frequencies can therefore sum to more than one within a
#' DGP row. Failed refits and failed comparisons stay in the attempted
#' denominator: `selection_frequency` is conditional on replicates where a
#' comparison was actually computed, `selection_frequency_attempted` uses all
#' attempted replicates, and both carry Monte Carlo standard errors (MCSE).
#' `B` below 199 per DGP triggers a small-B warning.
#'
#' @param plan_or_models A list of fitted `afs_model` candidates, or an object
#'   containing a `$models` list of fitted candidates.
#' @param data Optional canonical data. The data state must match all models.
#' @param B Number of bootstrap replicates per DGP candidate
#'   (`dgp = "each_candidate"`) or in total (`dgp = "mixture"`).
#' @param method Parametric bootstrap (plug-in DGP per candidate).
#' @param compare Run `afs_compare()` on every successfully refitted candidate set.
#' @param seed Reproducibility seed.
#' @param parallel Use optional `future.apply`.
#' @param dgp `"each_candidate"` (selection matrix, default) or `"mixture"`.
#' @param dgp_weights Mixture weights, named by candidate or in candidate
#'   order; only used with `dgp = "mixture"`. Equal weights by default.
#' @param ... Passed to `afs_compare()` (e.g. `criteria = "aicc"`).
#' @return S3 `afs_model_bootstrap` with the DGP declaration, per-replicate
#'   status (including comparison failures), selection/equivalence
#'   frequencies by DGP with attempted/compared denominators and MCSE, and
#'   retained comparison objects.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,engine="native",method="ml")
#' afs_model_boot(list(classical=m0,geostat=m1),B=5,seed=17,criteria="aicc")
#' afs_model_boot(list(classical=m0,geostat=m1),B=5,seed=17,compare=FALSE)
#' \dontrun{afs_model_boot(list(classical=m0,geostat=m1),B=499,seed=260901,criteria="aicc")}
#' @export
afs_model_boot <- function(plan_or_models, data = NULL, B = 499,
                           method = "parametric", compare = TRUE,
                           seed = NULL, parallel = FALSE,
                           dgp = c("each_candidate", "mixture"),
                           dgp_weights = NULL, ...) {
  afs_assert_flag(compare, "compare")
  afs_assert_flag(parallel, "parallel")
  dgp <- afs_match(dgp, c("each_candidate", "mixture"), "dgp")
  if (!identical(method, "parametric")) {
    afs_abort("AFS_E_ARGUMENT", "`afs_model_boot()` validates `method='parametric'` (plug-in DGP under each candidate / declared mixture); use `afs_bootstrap()` explicitly for other dependence-aware resampling recipes.")
  }
  models <- if (is.list(plan_or_models) && !is.null(plan_or_models$models)) plan_or_models$models else plan_or_models
  if (!is.list(models) || length(models) < 2L || !all(vapply(models, afs_is_model, logical(1)))) {
    afs_abort("AFS_E_MODEL_COMPARISON", "`plan_or_models` must provide at least two fitted `afs_model` candidates.")
  }
  nm <- names(models)
  if (is.null(nm)) nm <- rep("", length(models))
  nm[!nzchar(nm)] <- paste0("candidate_", which(!nzchar(nm)))
  names(models) <- make.unique(nm)
  labels <- names(models)
  hashes <- unique(vapply(models, function(z) z$data_hash %||% "", character(1)))
  if (length(hashes) != 1L) afs_abort("AFS_E_MODEL_COMPARISON", "All bootstrap candidates must refer to the same frozen data state.")
  if (!is.null(data) && !identical(attr(afs_get_data(data), "afs_hash", exact = TRUE), hashes[[1L]])) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "Explicit `data` does not match the candidate data state.")
  }
  seeds_check <- afs_seed_stream(B, seed)  # validates B
  afs_boot_warn_small_B(B, "afs_model_boot", per_dgp = identical(dgp, "each_candidate"))

  weights <- NULL
  tasks <- list()
  if (identical(dgp, "each_candidate")) {
    if (!is.null(dgp_weights)) {
      afs_abort("AFS_E_ARGUMENT", "`dgp_weights` only applies to `dgp = 'mixture'`; with `dgp = 'each_candidate'` every candidate is simulated as DGP with the same B.")
    }
    for (lab in labels) {
      s <- afs_boot_stream_seeds(B, seed, afs_boot_model_key(models[[lab]]))
      for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp = lab, replicate_within_dgp = i, seed = s[[i]])
    }
    B_per_dgp <- as.integer(B)
  } else {
    weights <- afs_boot_validate_weights(dgp_weights, labels)
    mix <- afs_boot_mixture_tasks(B, seed, labels, weights)
    for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp = mix$dgp[[i]], replicate_within_dgp = i, seed = mix$seeds[[i]])
    B_per_dgp <- NA_integer_
  }

  dots <- list(...)
  one <- function(task) {
    s <- task$seed; dgp_lab <- task$dgp
    generator <- models[[dgp_lab]]
    res <- afs_boot_try(afs_with_seed(s, {
      yy <- afs_simulate_model_response(generator, "parametric")
      bd <- afs_recanonicalize_response(generator$data, yy,
                                        metadata_note = paste0("model bootstrap dgp=", dgp_lab, " seed=", s))
      refit_res <- lapply(models, function(m) afs_boot_try(afs_refit_model_template(m, bd)))
      refits <- lapply(refit_res, function(z) {
        if (z$ok) z$value else structure(list(message = z$error), class = "afs_failed_refit")
      })
      ok <- vapply(refit_res, `[[`, logical(1), "ok")
      names(ok) <- labels
      cmp <- NULL; selected <- character(); equivalent <- character()
      comparison_status <- if (!compare) "not_requested" else "not_compared"
      comparison_message <- NA_character_
      cmp_warnings <- character()
      if (compare && sum(ok) >= 2L) {
        cmp_res <- afs_boot_try(do.call(afs_compare, c(refits[ok], dots)))
        cmp_warnings <- cmp_res$warnings
        if (cmp_res$ok) {
          cmp <- cmp_res$value
          selected <- cmp$selected %||% character()
          equivalent <- cmp$equivalent %||% cmp$pareto %||% character()
          comparison_status <- "ok"
        } else {
          comparison_status <- "failed"
          comparison_message <- cmp_res$error
        }
      } else if (compare) {
        comparison_message <- "fewer than two candidates refitted successfully"
      }
      list(dgp = dgp_lab, replicate_within_dgp = task$replicate_within_dgp,
           status = if (all(ok) && comparison_status %in% c("ok", "not_requested")) "ok"
                    else if (sum(ok) >= 2L) "partial" else "failed",
           seed = as.integer(s), refits = refits, candidate_ok = ok,
           comparison = cmp, comparison_status = comparison_status,
           comparison_message = comparison_message,
           selected = selected, equivalent = equivalent,
           messages = vapply(refit_res, function(z) if (z$ok) NA_character_ else z$error, character(1)),
           refit_warnings = lapply(refit_res, `[[`, "warnings"),
           comparison_warnings = cmp_warnings)
    }))
    if (res$ok) {
      out <- res$value; out$warnings <- res$warnings; out
    } else {
      list(dgp = dgp_lab, replicate_within_dgp = task$replicate_within_dgp,
           status = "failed", seed = as.integer(s), refits = NULL,
           candidate_ok = stats::setNames(rep(FALSE, length(models)), labels),
           comparison = NULL, comparison_status = if (compare) "failed" else "not_requested",
           comparison_message = res$error, selected = character(), equivalent = character(),
           messages = stats::setNames(rep(res$error, length(models)), labels),
           refit_warnings = list(), comparison_warnings = character(),
           warnings = res$warnings)
    }
  }
  reps <- if (parallel) {
    if (!requireNamespace("future.apply", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "`parallel=TRUE` requires optional package `future.apply`.")
    future.apply::future_lapply(tasks, one, future.seed = TRUE)
  } else lapply(tasks, one)

  status <- tibble::tibble(
    replicate = seq_along(reps),
    dgp = vapply(reps, `[[`, character(1), "dgp"),
    replicate_within_dgp = vapply(reps, function(z) as.integer(z$replicate_within_dgp), integer(1)),
    seed = vapply(reps, `[[`, integer(1), "seed"),
    status = vapply(reps, `[[`, character(1), "status"),
    comparison_status = vapply(reps, `[[`, character(1), "comparison_status"),
    message = vapply(reps, function(z) z$comparison_message %||% NA_character_, character(1))
  )

  freq_rows <- list()
  dgp_levels <- if (identical(dgp, "mixture")) c("mixture", labels) else labels
  for (dl in dgp_levels) {
    sub <- if (identical(dl, "mixture")) reps else Filter(function(z) identical(z$dgp, dl), reps)
    attempted <- length(sub)
    compared <- sum(vapply(sub, function(z) identical(z$comparison_status, "ok"), logical(1)))
    for (lab in labels) {
      successful <- sum(vapply(sub, function(z) isTRUE(z$candidate_ok[[lab]]), logical(1)))
      sel <- sum(vapply(sub, function(z) lab %in% z$selected, logical(1)))
      eq <- sum(vapply(sub, function(z) lab %in% z$equivalent, logical(1)))
      p_sel <- if (compared > 0L) sel / compared else NA_real_
      p_eq <- if (compared > 0L) eq / compared else NA_real_
      p_sel_att <- if (attempted > 0L) sel / attempted else NA_real_
      p_eq_att <- if (attempted > 0L) eq / attempted else NA_real_
      freq_rows[[length(freq_rows) + 1L]] <- data.frame(
        dgp = dl, candidate = lab,
        attempted = attempted, successful = successful, compared = compared,
        failed = attempted - compared,
        selected = sel, equivalent = eq,
        selection_frequency = p_sel,
        selection_mcse = afs_boot_mcse_prop(p_sel, compared),
        selection_frequency_attempted = p_sel_att,
        selection_mcse_attempted = afs_boot_mcse_prop(p_sel_att, attempted),
        equivalence_frequency = p_eq,
        equivalence_mcse = afs_boot_mcse_prop(p_eq, compared),
        equivalence_frequency_attempted = p_eq_att,
        equivalence_mcse_attempted = afs_boot_mcse_prop(p_eq_att, attempted),
        stringsAsFactors = FALSE)
    }
  }
  freq <- tibble::as_tibble(do.call(rbind, freq_rows))
  n_compared <- sum(status$comparison_status == "ok")
  n_failed <- sum(status$status != "ok")
  if (n_failed > 0L) {
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      n_failed, " of ", length(reps), " model-bootstrap replicates had candidate refit or comparison failures; ",
      "they remain in the attempted denominator (`selection_frequency_attempted`) and are excluded only from ",
      "the compared denominator (`selection_frequency`). Per-replicate messages are retained in `status`/`replicates`."))
  }
  semantics <- paste0(
    "Selection = membership in the afs_compare() non-dominated/equivalent set under the requested criteria, ",
    "not a forced unique winner; frequencies within a DGP row can sum to more than one. ",
    if (identical(dgp, "each_candidate"))
      "Each row simulates B replicates under that candidate as plug-in truth (selection matrix)."
    else
      "Rows labelled 'mixture' pool replicates whose DGP candidate was drawn with the declared dgp_weights; other rows condition on the realised DGP.")
  structure(
    list(method = method, dgp = dgp, dgp_weights = weights,
         B = as.integer(B), B_per_dgp = B_per_dgp, B_total = length(reps),
         seeds = status$seed, candidates = labels,
         replicates = reps, status = status, frequencies = freq,
         n_attempted = length(reps), n_compared = n_compared, n_failed = n_failed,
         failure_rate = if (length(reps)) n_failed / length(reps) else NA_real_,
         failure_rate_mcse = afs_boot_mcse_prop(if (length(reps)) n_failed / length(reps) else NA_real_, length(reps)),
         dgp_declaration = afs_boot_dgp_declaration(models, labels, weights),
         selection_semantics = semantics,
         model_hashes = vapply(models, function(z) z$model_hash %||% NA_character_, character(1)),
         routing_log = tibble::tibble(step = "model_bootstrap", dgp = dgp, B = as.integer(B),
                                      B_total = length(reps), n_compared = n_compared,
                                      rule = semantics)),
    class = "afs_model_bootstrap")
}
