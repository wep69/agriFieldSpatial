# Internal variogram ranking helpers ------------------------------------------

afs_vgm_as_fit_list <- function(fits) {
  if (inherits(fits, "afs_vgm_fit")) return(list(fits))
  if (inherits(fits, "afs_vgm_fit_list") || is.list(fits)) {
    if (!length(fits) || any(!vapply(fits, inherits, logical(1), what = "afs_vgm_fit"))) afs_abort("AFS_E_VARIOGRAM_INVALID", "`fits` must contain only `afs_vgm_fit` objects.")
    return(fits)
  }
  afs_abort("AFS_E_VARIOGRAM_INVALID", "`fits` must be an `afs_vgm_fit` or list of fitted variogram models.")
}

afs_vgm_rank_table <- function(fits) {
  tabs <- lapply(seq_along(fits), function(i) {
    z <- fits[[i]]
    cv <- z$cv
    data.frame(
      candidate = if (!is.null(names(fits)) && nzchar(names(fits)[i])) names(fits)[i] else paste0(z$family, "_", i),
      family = z$family, method = z$method, backend = z$backend,
      status = z$status, convergence = isTRUE(z$convergence),
      sse = z$metrics$sse %||% NA_real_, weighted_sse = z$metrics$weighted_sse %||% NA_real_,
      logLik = z$metrics$logLik %||% NA_real_, aic = z$metrics$aic %||% NA_real_,
      aicc = z$metrics$aicc %||% NA_real_, bic = z$metrics$bic %||% NA_real_,
      complexity = z$metrics$complexity %||% NA_real_, objective = z$metrics$objective %||% NA_real_,
      cv_rmse = if (is.null(cv)) NA_real_ else cv$cv_rmse,
      cv_mae = if (is.null(cv)) NA_real_ else cv$cv_mae,
      bias = if (is.null(cv)) NA_real_ else cv$bias,
      std_error = if (is.null(cv)) NA_real_ else cv$std_error,
      coverage = if (is.null(cv)) NA_real_ else cv$coverage,
      residual_spatial = NA_real_, bootstrap_stability = NA_real_,
      variogram_hash = z$variogram$object_hash %||% NA_character_,
      stringsAsFactors = FALSE
    )
  })
  tibble::as_tibble(do.call(rbind, tabs))
}

afs_vgm_pareto <- function(loss) {
  n <- nrow(loss)
  if (n <= 1L) return(rep(TRUE, n))
  keep <- rep(TRUE, n)
  for (i in seq_len(n)) {
    if (!keep[i]) next
    for (j in seq_len(n)) {
      if (i == j) next
      ai <- as.numeric(loss[i, , drop = TRUE]); aj <- as.numeric(loss[j, , drop = TRUE])
      ok <- is.finite(ai) & is.finite(aj)
      if (!any(ok)) next
      if (all(aj[ok] <= ai[ok]) && any(aj[ok] < ai[ok])) {
        keep[i] <- FALSE
        break
      }
    }
  }
  keep
}

afs_vgm_loss_matrix <- function(tab, criteria, likelihood_comparable) {
  out <- list()
  if ("cv_rmse" %in% criteria) out$cv_rmse <- tab$cv_rmse
  if ("cv_mae" %in% criteria) out$cv_mae <- tab$cv_mae
  if ("bias" %in% criteria) out$bias <- abs(tab$bias)
  if ("std_error" %in% criteria) out$std_error <- abs(tab$std_error - 1)
  if ("coverage" %in% criteria) out$coverage <- abs(tab$coverage - 0.95)
  if ("aicc" %in% criteria) out$aicc <- if (likelihood_comparable) tab$aicc else rep(NA_real_, nrow(tab))
  if ("bic" %in% criteria) out$bic <- if (likelihood_comparable) tab$bic else rep(NA_real_, nrow(tab))
  if ("residual_spatial" %in% criteria) out$residual_spatial <- abs(tab$residual_spatial)
  if ("bootstrap_stability" %in% criteria) out$bootstrap_stability <- ifelse(is.finite(tab$bootstrap_stability), 1 - tab$bootstrap_stability, NA_real_)
  if ("complexity" %in% criteria) out$complexity <- tab$complexity
  if (!length(out)) return(data.frame())
  as.data.frame(out)
}

#' Rank fitted variogram candidates with explicit multi-criterion safeguards
#'
#' AIC/AICc/BIC are used only when likelihoods are comparable. Missing criteria
#' remain missing rather than being converted to worst ranks. The default uses a
#' Pareto set, then CV and parsimony tie-breaks. A weighted score is available
#' only when the user supplies explicit named weights.
#'
#' @param fits One `afs_vgm_fit` or a list returned by `afs_variogram_fit()`.
#' @param data Optional original data reserved for later external CV adapters.
#' @param criteria Selection evidence to retain.
#' @param selection `pareto`, `cv_first`, `likelihood_first`, or `weighted`.
#' @param weights Explicit named weights required only in weighted mode.
#' @param tolerance Optional list of equivalence tolerances.
#' @param return_all Retain all candidates in the output table.
#' @param ... Reserved.
#' @return An S3 `afs_vgm_rank` object.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' v <- afs_variogram(m, n_lags = 8)
#' fits <- afs_variogram_fit(v, candidates = afs_variogram_candidates(v, families = c("exponential","spherical","gaussian")))
#' afs_variogram_rank(fits)
#' afs_variogram_rank(fits, selection = "cv_first")
#' afs_variogram_rank(fits, selection = "weighted", weights = c(cv_rmse = 0.7, complexity = 0.3))
#' @export
afs_variogram_rank <- function(fits, data = NULL,
                               criteria = c("convergence", "cv_rmse", "cv_mae", "bias",
                                 "std_error", "coverage", "aicc", "bic", "residual_spatial",
                                 "bootstrap_stability", "complexity"),
                               selection = c("pareto", "cv_first", "likelihood_first", "weighted"),
                               weights = NULL, tolerance = list(), return_all = TRUE, ...) {
  fits <- afs_vgm_as_fit_list(fits)
  selection <- afs_match(selection, c("pareto", "cv_first", "likelihood_first", "weighted"), "selection")
  allowed <- c("convergence", "cv_rmse", "cv_mae", "bias", "std_error", "coverage", "aicc", "bic", "residual_spatial", "bootstrap_stability", "complexity")
  if (!is.character(criteria) || !length(criteria) || any(!criteria %in% allowed)) afs_abort("AFS_E_ARGUMENT", paste0("`criteria` must be selected from: ", paste(allowed, collapse = ", "), "."))
  if (!is.list(tolerance)) afs_abort("AFS_E_ARGUMENT", "`tolerance` must be a list.")
  afs_assert_flag(return_all, "return_all")
  tab <- afs_vgm_rank_table(fits)
  eligible <- tab$status == "ok" & tab$convergence
  if (!any(eligible)) afs_abort("AFS_E_VARIOGRAM_INVALID", "No converged/admissible variogram candidate is available for ranking.")
  same_hash <- length(unique(tab$variogram_hash[eligible])) == 1L
  lik_methods <- unique(tab$method[eligible & tab$method %in% c("ml", "reml")])
  likelihood_comparable <- same_hash && length(lik_methods) == 1L && all(tab$method[eligible] == lik_methods[[1L]]) && all(is.finite(tab$aicc[eligible]))
  if (!likelihood_comparable && any(c("aicc", "bic") %in% criteria)) {
    afs_warn("AFS_W_CRITERIA_NOT_COMPARABLE", "AICc/BIC were not used for ranking because candidate likelihoods/methods/data are not comparable. Values remain visible where available.")
  }
  loss <- afs_vgm_loss_matrix(tab, criteria, likelihood_comparable)
  loss[!eligible, ] <- NA_real_
  # Keep criteria with finite support in at least two eligible candidates.
  usable <- if (ncol(loss)) vapply(loss, function(z) sum(is.finite(z[eligible])) >= min(2L, sum(eligible)), logical(1)) else logical()
  core_loss <- loss[, usable, drop = FALSE]
  if (!ncol(core_loss)) {
    # Transparent fallback within one fitting scale.
    same_method <- length(unique(tab$method[eligible])) == 1L
    if (same_method && all(is.finite(tab$objective[eligible]))) core_loss <- data.frame(fit_objective = tab$objective)
    else core_loss <- data.frame(complexity = tab$complexity)
  }

  pareto <- rep(FALSE, nrow(tab))
  pareto[eligible] <- afs_vgm_pareto(core_loss[eligible, , drop = FALSE])
  tab$pareto <- pareto
  tab$selected <- FALSE
  tab$selection_score <- NA_real_

  if (selection == "pareto") {
    pool <- which(pareto)
    if (length(pool) > 1L && any(is.finite(tab$cv_rmse[pool]))) {
      best_cv <- min(tab$cv_rmse[pool], na.rm = TRUE)
      tol_cv <- tolerance$cv_rmse %||% 0.02
      if (!is.numeric(tol_cv) || length(tol_cv) != 1L || !is.finite(tol_cv) || tol_cv < 0) afs_abort("AFS_E_ARGUMENT", "`tolerance$cv_rmse` must be a non-negative finite scalar.")
      pool <- pool[is.finite(tab$cv_rmse[pool]) & tab$cv_rmse[pool] <= best_cv * (1 + tol_cv)]
    }
    if (length(pool) > 1L && any(is.finite(tab$complexity[pool]))) pool <- pool[tab$complexity[pool] == min(tab$complexity[pool], na.rm = TRUE)]
    tab$selected[pool] <- TRUE
    rule <- "Pareto set across comparable available criteria; residual-GP CV and complexity are transparent tie-breakers"
  } else if (selection == "cv_first") {
    pool <- which(eligible & is.finite(tab$cv_rmse))
    if (!length(pool)) afs_abort("AFS_E_VARIOGRAM_INVALID", "`cv_first` requires available CV RMSE for at least one candidate.")
    best <- min(tab$cv_rmse[pool])
    tol_cv <- tolerance$cv_rmse %||% 0.02
    pool <- pool[tab$cv_rmse[pool] <= best * (1 + tol_cv)]
    if (length(pool) > 1L) pool <- pool[tab$complexity[pool] == min(tab$complexity[pool], na.rm = TRUE)]
    tab$selected[pool] <- TRUE
    rule <- "minimum CV RMSE with explicit relative tolerance, followed by parsimony"
  } else if (selection == "likelihood_first") {
    if (!likelihood_comparable) afs_abort("AFS_E_VARIOGRAM_INVALID", "`likelihood_first` requires comparable ML/REML likelihood fits on the same data and estimation method.")
    pool <- which(eligible)
    best <- min(tab$aicc[pool])
    delta <- tolerance$aicc %||% 2
    pool <- pool[tab$aicc[pool] <= best + delta]
    if (length(pool) > 1L && any(is.finite(tab$cv_rmse[pool]))) pool <- pool[tab$cv_rmse[pool] == min(tab$cv_rmse[pool], na.rm = TRUE)]
    if (length(pool) > 1L) pool <- pool[tab$complexity[pool] == min(tab$complexity[pool], na.rm = TRUE)]
    tab$selected[pool] <- TRUE
    rule <- "minimum AICc within explicit delta tolerance, then CV and parsimony"
  } else {
    if (is.null(weights) || !is.numeric(weights) || is.null(names(weights)) || any(!is.finite(weights)) || any(weights < 0) || sum(weights) <= 0) afs_abort("AFS_E_ARGUMENT", "Weighted selection requires non-negative finite named `weights` with positive sum.")
    bad <- setdiff(names(weights), names(loss))
    if (length(bad)) afs_abort("AFS_E_ARGUMENT", paste0("Unknown weighted criterion/criteria: ", paste(bad, collapse = ", "), "."))
    W <- weights / sum(weights)
    score <- rep(NA_real_, nrow(tab))
    for (i in which(eligible)) {
      vals <- vapply(names(W), function(nm) loss[[nm]][i], numeric(1))
      if (all(is.finite(vals))) {
        scaled <- vapply(seq_along(vals), function(j) {
          z <- loss[[names(W)[j]]][eligible]
          rng <- range(z[is.finite(z)], na.rm = TRUE)
          if (!all(is.finite(rng)) || diff(rng) == 0) return(0)
          (vals[j] - rng[1]) / diff(rng)
        }, numeric(1))
        score[i] <- sum(W * scaled)
      }
    }
    if (!any(is.finite(score))) afs_abort("AFS_E_VARIOGRAM_INVALID", "No candidate has complete finite values for all explicitly weighted criteria.")
    tab$selection_score <- score
    tab$selected[which.min(ifelse(is.finite(score), score, Inf))] <- TRUE
    rule <- paste0("explicit user-weighted normalized loss: ", paste(names(W), signif(W, 3), sep = "=", collapse = ", "))
  }

  selected_names <- tab$candidate[tab$selected]
  if (!length(selected_names)) afs_abort("AFS_E_VARIOGRAM_INVALID", "The ranking rule did not retain a candidate; inspect fit statuses and criterion availability.")
  shown <- if (return_all) tab else tab[tab$selected, , drop = FALSE]
  structure(
    list(
      table = tibble::as_tibble(shown), selected = selected_names,
      pareto = tab$candidate[tab$pareto], selection = selection,
      criteria = criteria, usable_criteria = names(core_loss),
      likelihood_comparable = likelihood_comparable, rule = rule,
      weights = weights, tolerance = tolerance,
      routing_log = tibble::tibble(step = "variogram_rank", selection = selection, selected = paste(selected_names, collapse = ";"), likelihood_comparable = likelihood_comparable, rule = rule),
      object_hash = afs_hash(list(table = tab, selection = selection, criteria = criteria, weights = weights, tolerance = tolerance))
    ), class = "afs_vgm_rank"
  )
}
