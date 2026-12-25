#' Bootstrap genotype/treatment rank uncertainty
#'
#' @details
#' Estimand, declared explicitly. For a fixed term, replicates simulate new
#' responses from the fitted model (new latent effects), refit, and rank the
#' refitted BLUEs: this is plug-in sampling uncertainty of the estimated
#' ranks. For a random term, replicates simulate conditional on the estimated
#' random effects (plug-in conditional modes `u`-hat, shrunk toward zero) and
#' rank the refitted BLUPs. That approximates variability of the estimator
#' given the realised effects, NOT the posterior/predictive distribution of
#' the realised genetic values themselves; top-k probabilities are therefore
#' overconfident when reliability is low, and a warning is issued. A
#' posterior rank statement requires simulating `u | y` with prediction-error
#' variance, which this bootstrap does not claim to do.
#'
#' Failed replicates stay in the attempted denominator
#' (`frequency_top_k_attempted`, deprecated alias `probability_top_k_attempted`); `frequency_top_k` conditions on
#' successful refits. Both carry Monte Carlo standard errors (MCSE), as do
#' mean/median ranks. `B` below 199 triggers a small-B warning. Ties use
#' average ranks, so with ties more than `k` levels can satisfy
#' `rank <= k` in a replicate.
#'
#' @param model Fitted model with a fixed or random genotype/treatment estimand.
#' @param term Genetic/treatment term.
#' @param B Number of bootstrap replicates.
#' @param method Parametric bootstrap (plug-in DGP; see Details).
#' @param top_k One or more top-k set sizes.
#' @param seed Reproducibility seed.
#' @param ... Reserved.
#' @return S3 `afs_rank_bootstrap` with rank draws, rank intervals and top-k
#'   probabilities (attempted and successful denominators, with MCSE),
#'   retained failures, and the declared estimand.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' afs_rank_boot(m,B=5,top_k=5,seed=31)
#' afs_rank_boot(m,B=5,top_k=c(3,5),seed=31)
#' \dontrun{afs_rank_boot(m,B=999,top_k=c(5,10),seed=260901)}
#' @export
afs_rank_boot <- function(model, term = "genotype", B = 999, method = "parametric",
                          top_k = c(5,10), seed = NULL, ...) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "`model` must be an `afs_model`.")
  if (!identical(method, "parametric")) {
    afs_abort("AFS_E_ARGUMENT", "`afs_rank_boot()` validates `method='parametric'` with the estimand declared in the documentation.")
  }
  if (!is.numeric(top_k) || !length(top_k) || any(!is.finite(top_k)) || any(top_k < 1)) {
    afs_abort("AFS_E_ARGUMENT", "`top_k` must contain positive integers.")
  }
  top_k <- unique(as.integer(top_k))
  seeds <- afs_seed_stream(B, seed)
  afs_boot_warn_small_B(B, "afs_rank_boot")
  base_role <- afs_boot_term_role(model, term)
  if (!base_role %in% c("fixed", "random")) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", paste0(
      "Cannot determine whether term `", term, "` is fixed or random from the design policy or fitted structure; ",
      "declare it in the `AfsDesign` fixed/random policy before rank bootstrapping."))
  }
  estimand <- if (identical(base_role, "random")) {
    paste0("rank of refitted BLUPs under data simulated conditional on estimated random effects ",
           "(plug-in u-hat); not the posterior rank distribution of the realised genetic values, ",
           "so top-k probabilities are overconfident when reliability is low")
  } else {
    "rank of refitted BLUEs under plug-in parametric simulation with new latent effects"
  }
  if (identical(base_role, "random")) {
    afs_warn("AFS_W_BOOTSTRAP_ESTIMAND", paste0(
      "Random-term rank bootstrap estimand: ", estimand, "."))
  }
  # Levels from the template fit, so summaries exist (with NA probabilities
  # and the attempted denominator) even if every replicate fails.
  base_vec <- afs_model_rank_vector(model, term)
  base_levels <- if (!is.null(base_vec)) names(base_vec) else character()

  one <- function(i) {
    res <- afs_boot_try(afs_with_seed(seeds[[i]], {
      yy <- afs_simulate_model_response(model, "parametric",
                                        latent = if (identical(base_role, "random")) "conditional" else "unconditional")
      bd <- afs_recanonicalize_response(model$data, yy,
                                        metadata_note = paste0("rank bootstrap seed=", seeds[[i]]))
      rf <- afs_refit_model_template(model, bd)
      g <- if (identical(base_role, "fixed")) afs_blue(rf, term, vcov = FALSE, interval = FALSE)
           else afs_blup(rf, term, interval = FALSE, reliability = FALSE)
      d <- g$estimates[, c("level", "estimate"), drop = FALSE]
      d$level <- as.character(d$level)
      d$rank <- rank(-d$estimate, ties.method = "average")
      d$replicate <- i; d$seed <- seeds[[i]]; d$status <- "ok"
      d
    }))
    if (res$ok) {
      out <- res$value; attr(out, "warnings") <- res$warnings; out
    } else {
      structure(list(replicate = i, seed = seeds[[i]], message = res$error,
                     warnings = res$warnings),
                class = "afs_rank_boot_failure")
    }
  }
  reps <- lapply(seq_along(seeds), one)
  ok <- !vapply(reps, inherits, logical(1), what = "afs_rank_boot_failure")
  draws <- if (any(ok)) tibble::as_tibble(do.call(rbind, reps[ok])) else tibble::tibble()
  fail <- if (any(!ok)) {
    tibble::as_tibble(do.call(rbind, lapply(reps[!ok], function(z)
      data.frame(replicate = z$replicate, seed = z$seed, status = "failed",
                 message = z$message, stringsAsFactors = FALSE))))
  } else tibble::tibble()
  lev <- sort(unique(c(base_levels,
                       if (nrow(draws)) as.character(draws$level) else character())))
  n_success <- sum(ok)
  summ <- if (length(lev)) {
    do.call(rbind, lapply(lev, function(L) {
      d <- if (nrow(draws)) draws[draws$level == L, , drop = FALSE] else draws
      n <- nrow(d)
      data.frame(level = L, attempted = as.integer(B), n = n, n_success = n,
                 mean_rank = if (n) mean(d$rank) else NA_real_,
                 mean_rank_mcse = if (n) afs_boot_mean_mcse(d$rank) else NA_real_,
                 median_rank = if (n) stats::median(d$rank) else NA_real_,
                 median_rank_mcse = if (n) afs_boot_quantile_mcse(d$rank, 0.5) else NA_real_,
                 rank_lower = if (n) unname(stats::quantile(d$rank, .025)) else NA_real_,
                 rank_lower_mcse = if (n) afs_boot_quantile_mcse(d$rank, .025) else NA_real_,
                 rank_upper = if (n) unname(stats::quantile(d$rank, .975)) else NA_real_,
                 rank_upper_mcse = if (n) afs_boot_quantile_mcse(d$rank, .975) else NA_real_,
                 mean_estimate = if (n) mean(d$estimate) else NA_real_,
                 mean_estimate_mcse = if (n) afs_boot_mean_mcse(d$estimate) else NA_real_,
                 interval_level = 0.95,
                 interval_type = "percentile bootstrap interval for rank (2.5%/97.5% quantiles)",
                 interval_source = "rank_bootstrap",
                 stringsAsFactors = FALSE)
    }))
  } else data.frame()
  top_rows <- list()
  if (length(lev)) for (k in top_k) {
    kk <- min(k, length(lev))
    for (L in lev) {
      d <- if (nrow(draws)) draws[draws$level == L, , drop = FALSE] else draws
      n <- nrow(d)
      count_top <- if (n) sum(d$rank <= kk) else 0L
      p <- if (n) count_top / n else NA_real_
      p_att <- count_top / B
      top_rows[[length(top_rows) + 1L]] <- data.frame(
        level = L, k = kk, attempted = as.integer(B), n = n, n_success = n,
        count_top_k = count_top,
        frequency_top_k = p,
        frequency_top_k_mcse = afs_boot_mcse_prop(p, n),
        frequency_top_k_attempted = p_att,
        frequency_top_k_attempted_mcse = afs_boot_mcse_prop(p_att, B),
        # Deprecated aliases (identical values): bootstrap frequency, not a
        # posterior probability; new code should use frequency_*.
        probability_top_k = p,
        probability_top_k_mcse = afs_boot_mcse_prop(p, n),
        probability_top_k_attempted = p_att,
        probability_top_k_attempted_mcse = afs_boot_mcse_prop(p_att, B),
        stringsAsFactors = FALSE)
    }
  }
  top <- if (length(top_rows)) tibble::as_tibble(do.call(rbind, top_rows)) else tibble::tibble()
  if (nrow(fail)) {
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      nrow(fail), " of ", B, " rank-bootstrap replicates failed and remain in the attempted denominator. ",
      "First failure: ", fail$message[[1L]]))
  }
  structure(
    list(method = method, B = as.integer(B), B_total = as.integer(B), term = term,
         role = base_role, estimand = estimand, seeds = seeds, draws = draws,
         summary = tibble::as_tibble(summ), top_k = top, failures = fail,
         n_attempted = as.integer(B), n_success = n_success, n_failed = nrow(fail),
         failure_rate = nrow(fail) / B,
         failure_rate_mcse = afs_boot_mcse_prop(nrow(fail) / B, B),
         dgp = afs_boot_dgp_declaration(list(model), model$engine %||% "model"),
         model_hash = model$model_hash),
    class = "afs_rank_bootstrap")
}
