#' Bootstrap model-selection and equivalence uncertainty
#'
#' Refits a frozen candidate set on the same bootstrap response in every
#' replicate. Selection frequencies are therefore conditional on the declared
#' candidate set and resampling mechanism rather than on post-hoc model search.
#'
#' @param plan_or_models A list of fitted `afs_model` candidates, or an object
#'   containing a `$models` list of fitted candidates.
#' @param data Optional canonical data. The data state must match all models.
#' @param B Number of bootstrap replicates.
#' @param method Parametric bootstrap in 0.7.0.
#' @param compare Run `afs_compare()` on every successfully refitted candidate set.
#' @param seed Reproducibility seed.
#' @param parallel Use optional `future.apply`.
#' @param ... Passed to `afs_compare()`.
#' @return S3 `afs_model_bootstrap` with replicate status, selection/equivalence
#'   frequencies, and retained comparison objects.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,engine="native")
#' afs_model_boot(list(classical=m0,geostat=m1),B=5,seed=17)
#' afs_model_boot(list(classical=m0,geostat=m1),B=5,seed=17,compare=FALSE)
#' \dontrun{afs_model_boot(list(classical=m0,geostat=m1),B=499,seed=260901)}
#' @export
afs_model_boot <- function(plan_or_models, data = NULL, B = 499,
                           method = "parametric", compare = TRUE,
                           seed = NULL, parallel = FALSE, ...) {
  afs_assert_flag(compare, "compare")
  afs_assert_flag(parallel, "parallel")
  if (!identical(method, "parametric")) {
    afs_abort("AFS_E_ARGUMENT", "`afs_model_boot()` validates `method='parametric'` in 0.7.0; use `afs_bootstrap()` explicitly for other dependence-aware resampling recipes.")
  }
  models <- if (is.list(plan_or_models) && !is.null(plan_or_models$models)) plan_or_models$models else plan_or_models
  if (!is.list(models) || length(models) < 2L || !all(vapply(models, afs_is_model, logical(1)))) {
    afs_abort("AFS_E_MODEL_COMPARISON", "`plan_or_models` must provide at least two fitted `afs_model` candidates.")
  }
  nm <- names(models)
  if (is.null(nm)) nm <- rep("", length(models))
  nm[!nzchar(nm)] <- paste0("candidate_", which(!nzchar(nm)))
  names(models) <- make.unique(nm)
  hashes <- unique(vapply(models, function(z) z$data_hash %||% "", character(1)))
  if (length(hashes) != 1L) afs_abort("AFS_E_MODEL_COMPARISON", "All bootstrap candidates must refer to the same frozen data state.")
  if (!is.null(data) && !identical(attr(afs_get_data(data), "afs_hash", exact=TRUE), hashes[[1L]])) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "Explicit `data` does not match the candidate data state.")
  }
  baseline <- models[[1L]]
  seeds <- afs_seed_stream(B, seed)
  one <- function(s) tryCatch(afs_with_seed(s, {
    yy <- afs_simulate_model_response(baseline, "parametric")
    bd <- afs_recanonicalize_response(baseline$data, yy, metadata_note=paste0("model bootstrap seed=",s))
    refits <- lapply(models, function(m) tryCatch(afs_refit_model_template(m, bd), error=function(e) structure(list(message=conditionMessage(e)), class="afs_failed_refit")))
    ok <- !vapply(refits, inherits, logical(1), what="afs_failed_refit")
    cmp <- NULL; selected <- character(); equivalent <- character()
    if (compare && sum(ok) >= 2L) {
      cmp <- tryCatch(do.call(afs_compare, c(refits[ok], list(...))), error=function(e) NULL)
      if (!is.null(cmp)) {
        selected <- cmp$selected %||% character()
        equivalent <- cmp$equivalent %||% cmp$pareto %||% character()
      }
    }
    list(status=if(all(ok)) "ok" else if(sum(ok)>=2L) "partial" else "failed",
         seed=as.integer(s), refits=refits, candidate_ok=ok, comparison=cmp,
         selected=selected, equivalent=equivalent,
         messages=vapply(refits, function(z) if(inherits(z,"afs_failed_refit")) z$message else NA_character_, character(1)))
  }), error=function(e) list(status="failed",seed=as.integer(s),refits=NULL,candidate_ok=rep(FALSE,length(models)),comparison=NULL,selected=character(),equivalent=character(),messages=conditionMessage(e)))
  reps <- if (parallel) {
    if (!requireNamespace("future.apply", quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "`parallel=TRUE` requires optional package `future.apply`.")
    future.apply::future_lapply(seeds, one, future.seed=TRUE)
  } else lapply(seeds, one)
  status <- tibble::tibble(replicate=seq_along(reps), seed=seeds,
                           status=vapply(reps, `[[`, character(1), "status"))
  sel_count <- setNames(integer(length(models)), names(models)); eq_count <- sel_count
  success_by_candidate <- setNames(integer(length(models)), names(models))
  for (z in reps) {
    if (length(z$candidate_ok)==length(models)) success_by_candidate <- success_by_candidate + as.integer(z$candidate_ok)
    if (length(z$selected)) for (k in intersect(z$selected,names(sel_count))) sel_count[k] <- sel_count[k]+1L
    if (length(z$equivalent)) for (k in intersect(z$equivalent,names(eq_count))) eq_count[k] <- eq_count[k]+1L
  }
  denom_cmp <- sum(vapply(reps, function(z) !is.null(z$comparison), logical(1)))
  freq <- tibble::tibble(candidate=names(models), attempted=as.integer(B), successful=as.integer(success_by_candidate),
                         selected=as.integer(sel_count), equivalent=as.integer(eq_count),
                         selection_frequency=if(denom_cmp) as.numeric(sel_count)/denom_cmp else NA_real_,
                         equivalence_frequency=if(denom_cmp) as.numeric(eq_count)/denom_cmp else NA_real_)
  if (any(status$status != "ok")) afs_warn("AFS_W_BOOTSTRAP_FAILURES", "Some model-bootstrap replicates had candidate refit failures; failures are retained and denominators are reported explicitly.")
  structure(list(method=method,B=as.integer(B),seeds=seeds,candidates=names(models),replicates=reps,status=status,
                 frequencies=freq,n_compared=denom_cmp,model_hashes=vapply(models,`[[`,character(1),"model_hash"),
                 routing_log=tibble::tibble(step="model_bootstrap",rule="same bootstrap response and frozen candidate set",B=as.integer(B),n_compared=denom_cmp)),
            class="afs_model_bootstrap")
}
