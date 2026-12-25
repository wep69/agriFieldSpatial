# Posterior uncertainty summaries, decisions and prior sensitivity -----------
# Fase 3 (incerteza/calibracao).  These functions summarise POSTERIOR
# distributions only: MCMC draws, the weighted INLA rho grid, grid-weighted
# Normal mixtures of fixed-effect marginals, and INLA marginal densities.
# A bootstrap frequency is a sampling frequency under a plug-in DGP, not a
# posterior probability, so bootstrap objects (and unlabelled numeric
# vectors, whose provenance cannot be checked) are refused with a named
# error instead of being silently relabelled as posterior draws.  No new
# Bayesian engine is introduced (no brms/HSGP/PSIS-LOO) and no prior is
# defaulted here: priors stay exactly as declared in the fitted object.

# --- gate / diagnostics propagation -----------------------------------------

afs_bayes_gate_state <- function(object) {
  d <- object$diagnostics %||% list()
  pd <- (object$posterior %||% list())$diagnostics %||% list()
  gate <- d$gate_passed %||% pd$gate_passed %||% NULL
  status <- d$diagnostics_status %||% pd$status %||% NULL
  if (is.null(gate) || length(gate) != 1L || is.na(gate)) {
    return(list(gate_passed = NA, gate_status = status %||% "not_evaluated",
                max_rhat = as.numeric(d$max_rhat %||% pd$max_rhat %||% NA_real_),
                min_ess = as.numeric(d$min_ess %||% pd$min_ess %||% NA_real_)))
  }
  list(gate_passed = isTRUE(gate),
       gate_status = status %||% if (isTRUE(gate)) "converged" else "convergence_gate_failed",
       max_rhat = as.numeric(d$max_rhat %||% pd$max_rhat %||% NA_real_),
       min_ess = as.numeric(d$min_ess %||% pd$min_ess %||% NA_real_))
}

# Downstream diagnostics are mandatory: a FAILED convergence gate warns (or
# errors, on request) in every summary/decision, and grid boundary mass,
# concentrated grid failures and CPO failures are re-declared downstream
# rather than only at fit time.
afs_bayes_gate_enforce <- function(object, on_gate_failed, context) {
  g <- afs_bayes_gate_state(object)
  if (identical(g$gate_passed, FALSE)) {
    msg <- paste0(
      "Bayesian convergence gate FAILED (status = ", g$gate_status,
      ", max R-hat = ", if (is.finite(g$max_rhat)) round(g$max_rhat, 3) else "NA",
      ", min bulk ESS = ", if (is.finite(g$min_ess)) round(g$min_ess) else "NA",
      "); this ", context, " is computed from draws that did not pass the ",
      "declared gate and must not be reported as converged. Run longer ",
      "chains or reparameterise.")
    if (identical(on_gate_failed, "error")) {
      afs_abort("AFS_E_BAYES_GATE_FAILED", msg)
    } else if (identical(on_gate_failed, "warn")) {
      afs_warn("AFS_W_BAYES_GATE_FAILED", msg)
    }
  }
  d <- object$diagnostics %||% list()
  extra <- character()
  if (isTRUE(d$failures_concentrated_outer)) {
    extra <- c(extra, "grid failures are concentrated at high |rho|, which can bias the renormalised posterior")
  }
  if (is.finite(d$boundary_mass_max %||% NA_real_) && d$boundary_mass_max > 0.05) {
    extra <- c(extra, paste0(round(100 * d$boundary_mass_max, 1),
                              "% of posterior mass sits on a rho grid edge; widen the grid before interpreting rho"))
  }
  if (is.finite(d$cpo_failures %||% NA_real_) && d$cpo_failures > 0) {
    extra <- c(extra, paste0(d$cpo_failures, " CPO value(s) failed; CPO/PIT diagnostics are incomplete"))
  }
  if (length(extra) && !identical(on_gate_failed, "ignore")) {
    afs_warn("AFS_W_BAYES_DIAGNOSTICS",
             paste0("Downstream Bayesian diagnostics for this ", context, ": ",
                    paste(extra, collapse = "; "), "."))
  }
  g
}

afs_posterior_source_error <- function(object) {
  cls <- paste(class(object), collapse = "/")
  boot <- inherits(object, c("afs_bootstrap", "afs_model_bootstrap",
                             "afs_precision_bootstrap", "afs_rank_bootstrap",
                             "afs_variogram_bootstrap"))
  afs_abort("AFS_E_POSTERIOR_SOURCE", paste0(
    "Posterior summaries (HDI/pd/ROPE/decision probabilities) require an ",
    "`afs_bayes` object carrying a posterior distribution (MCMC draws, ",
    "weighted INLA grid, Normal-mixture marginals, or INLA marginal ",
    "densities); got `", cls, "`.",
    if (boot) paste0(
      " This is a bootstrap object: its `frequency_*` values are sampling ",
      "frequencies under a plug-in DGP, not posterior probabilities, and ",
      "HDI/ROPE must never be applied to them. Report the bootstrap ",
      "frequency with its MCSE and attempted denominator instead.") else paste0(
      " Unlabelled numeric vectors are refused because their provenance ",
      "(posterior draws vs bootstrap replicates vs raw data) cannot be ",
      "checked.")))
}

# --- one-parameter posterior representations ---------------------------------
# Each representation is a list with $type in
#   draws | weighted_support | normal_mixture | density_grid
# plus $source (declared provenance) and, for draws, $ess/$rhat/$mcse_mean.

afs_rep_cdf <- function(rep, q) {
  switch(rep$type,
    draws = mean(rep$draws <= q),
    weighted_support = sum(rep$weights[rep$support <= q]),
    normal_mixture = sum(rep$weights * stats::pnorm(q, rep$means, rep$sds)),
    density_grid = stats::approx(rep$x, rep$cdf, xout = q,
                                 yleft = 0, yright = 1, ties = "ordered")$y,
    afs_abort("AFS_E_POSTERIOR_SOURCE", paste0("Unknown posterior representation `", rep$type, "`.")))
}

afs_rep_prob_gt <- function(rep, q) {
  switch(rep$type,
    draws = mean(rep$draws > q),
    weighted_support = sum(rep$weights[rep$support > q]),
    1 - afs_rep_cdf(rep, q))
}

afs_rep_quantile <- function(rep, p) {
  if (p <= 0) p <- .Machine$double.eps
  if (p >= 1) p <- 1 - .Machine$double.eps
  switch(rep$type,
    draws = unname(stats::quantile(rep$draws, p, type = 7)),
    weighted_support = afs_bayes_weighted_quantile(rep$support, rep$weights, p),
    normal_mixture = {
      lo <- min(rep$means - 10 * rep$sds); hi <- max(rep$means + 10 * rep$sds)
      stats::uniroot(function(q) afs_rep_cdf(rep, q) - p, c(lo, hi),
                     tol = 1e-10)$root
    },
    density_grid = stats::approx(rep$cdf, rep$x, xout = p,
                                 yleft = rep$x[1L], yright = rep$x[length(rep$x)],
                                 ties = "ordered")$y)
}

afs_rep_mean_sd <- function(rep) {
  switch(rep$type,
    draws = c(mean = mean(rep$draws), sd = stats::sd(rep$draws)),
    weighted_support = {
      mu <- sum(rep$weights * rep$support)
      c(mean = mu, sd = sqrt(max(sum(rep$weights * rep$support^2) - mu^2, 0)))
    },
    normal_mixture = {
      mu <- sum(rep$weights * rep$means)
      c(mean = mu,
        sd = sqrt(max(sum(rep$weights * (rep$sds^2 + rep$means^2)) - mu^2, 0)))
    },
    density_grid = {
      dx <- diff(rep$x); mid <- (rep$x[-1L] + rep$x[-length(rep$x)]) / 2
      dens_mid <- (rep$density[-1L] + rep$density[-length(rep$density)]) / 2
      mu <- sum(dx * dens_mid * mid)
      c(mean = mu, sd = sqrt(max(sum(dx * dens_mid * mid^2) - mu^2, 0)))
    })
}

# Shortest connected interval carrying at least `level` posterior mass.
# For a multimodal posterior the true HDI can be disjoint; what is returned
# (and declared) is the shortest single interval, never a fabricated union.
afs_rep_hdi <- function(rep, level) {
  named <- function(lower, upper, mass) {
    stats::setNames(as.numeric(c(lower, upper, mass)),
                    c("lower", "upper", "mass"))
  }
  if (rep$type == "draws") {
    x <- sort(unname(rep$draws)); n <- length(x)
    k <- max(1L, ceiling(level * n))
    if (k >= n) return(named(x[1L], x[n], 1))
    widths <- x[k:n] - x[seq_len(n - k + 1L)]
    i <- which.min(widths)
    return(named(x[i], x[i + k - 1L], k / n))
  }
  if (rep$type == "weighted_support") {
    o <- order(rep$support); x <- rep$support[o]; w <- rep$weights[o]
    cw <- cumsum(w); best <- named(x[1L], x[length(x)], 1)
    j <- 1L
    for (i in seq_along(x)) {
      if (j < i) j <- i
      while (j <= length(x) && (cw[j] - (if (i > 1L) cw[i - 1L] else 0)) < level) j <- j + 1L
      if (j > length(x)) break
      mass <- cw[j] - (if (i > 1L) cw[i - 1L] else 0)
      if (x[j] - x[i] < best[["upper"]] - best[["lower"]]) {
        best <- named(x[i], x[j], mass)
      }
    }
    return(best)
  }
  # Continuous (mixture / density grid): minimise q(a + level) - q(a) over
  # the lower tail a, with a coarse grid first so a multimodal mixture does
  # not trap the optimiser in a local minimum.
  width_at <- function(a) afs_rep_quantile(rep, a + level) - afs_rep_quantile(rep, a)
  grid_a <- seq(0, 1 - level, length.out = 101L)
  widths <- vapply(grid_a, width_at, numeric(1))
  i <- which.min(widths)
  lo <- grid_a[max(1L, i - 1L)]; hi <- grid_a[min(length(grid_a), i + 1L)]
  a <- if (hi > lo) stats::optimize(width_at, c(lo, hi), tol = 1e-10)$minimum else grid_a[i]
  named(afs_rep_quantile(rep, a), afs_rep_quantile(rep, a + level), level)
}

# E[max(X - t, 0)] and E[max(t - X, 0)] (expected exceedance magnitudes).
afs_rep_exceedance <- function(rep, t) {
  switch(rep$type,
    draws = c(above = mean(pmax(rep$draws - t, 0)),
              below = mean(pmax(t - rep$draws, 0))),
    weighted_support = c(
      above = sum(rep$weights * pmax(rep$support - t, 0)),
      below = sum(rep$weights * pmax(t - rep$support, 0))),
    normal_mixture = {
      z <- (t - rep$means) / rep$sds
      above <- sum(rep$weights * rep$sds * (stats::dnorm(z) - z * (1 - stats::pnorm(z))))
      below <- sum(rep$weights * rep$sds * (stats::dnorm(z) + z * stats::pnorm(z)))
      c(above = above, below = below)
    },
    density_grid = {
      dx <- diff(rep$x); mid <- (rep$x[-1L] + rep$x[-length(rep$x)]) / 2
      dens_mid <- (rep$density[-1L] + rep$density[-length(rep$density)]) / 2
      c(above = sum(dx * dens_mid * pmax(mid - t, 0)),
        below = sum(dx * dens_mid * pmax(t - mid, 0)))
    })
}

afs_rep_density_grid <- function(x, y, source) {
  ok <- is.finite(x) & is.finite(y) & y >= 0
  x <- as.numeric(x[ok]); y <- as.numeric(y[ok])
  o <- order(x); x <- x[o]; y <- y[o]
  keep <- !duplicated(x); x <- x[keep]; y <- y[keep]
  if (length(x) < 3L) return(NULL)
  dx <- diff(x)
  area <- sum(dx * (y[-1L] + y[-length(y)]) / 2)
  if (!is.finite(area) || area <= 0) return(NULL)
  y <- y / area
  cdf <- c(0, cumsum(dx * (y[-1L] + y[-length(y)]) / 2))
  cdf <- pmin(pmax(cdf / cdf[length(cdf)], 0), 1)
  list(type = "density_grid", x = x, density = y, cdf = cdf, source = source,
       ess = NA_real_, rhat = NA_real_, mcse_mean = NA_real_,
       ess_type = "not_applicable_deterministic_marginal")
}

# Extract every available one-parameter posterior from an afs_bayes object.
afs_posterior_representations <- function(object) {
  if (!inherits(object, "afs_bayes")) afs_posterior_source_error(object)
  post <- object$posterior %||% list()
  reps <- list(); default_params <- character()

  # 1. MCMC draws (spBayes / spNNGP / PyMC bridge).
  samples <- post$samples %||% NULL
  if (!is.null(samples)) {
    mats <- if (is.list(samples) && !is.data.frame(samples)) samples else list(samples)
    mats <- lapply(mats, function(z) tryCatch(as.matrix(z), error = function(e) NULL))
    mats <- Filter(function(z) !is.null(z) && nrow(z) > 0L && ncol(z) > 0L, mats)
    if (length(mats)) {
      diag <- post$diagnostics %||% afs_bayes_mcmc_diagnostics(mats)
      summ <- diag$summary %||% NULL
      pars <- colnames(mats[[1L]]) %||% paste0("par_", seq_len(ncol(mats[[1L]])))
      for (j in seq_along(pars)) {
        draws <- unlist(lapply(mats, function(z) {
          col <- if (!is.null(colnames(z))) match(pars[j], colnames(z)) else j
          if (is.na(col)) numeric() else as.numeric(z[, col])
        }))
        n_nonfinite <- sum(!is.finite(draws))
        draws <- draws[is.finite(draws)]
        if (n_nonfinite > 0L) {
          afs_warn("AFS_W_BAYES_DIAGNOSTICS", paste0(
            n_nonfinite, " non-finite MCMC draw(s) for parameter `",
            pars[j], "` were excluded from the posterior summary; ",
            "non-finite draws indicate a sampler failure and the ",
            "remaining draws must not be reported as a clean posterior."))
        }
        if (!length(draws)) next
        row <- if (!is.null(summ)) summ[match(pars[j], summ$parameter), , drop = FALSE] else NULL
        ess <- if (!is.null(row) && nrow(row)) as.numeric(row$ess_bulk[1L]) else NA_real_
        reps[[pars[j]]] <- list(
          type = "draws", draws = draws, source = "mcmc_draws",
          n_draws = length(draws), n_chains = length(mats),
          ess = ess,
          rhat = if (!is.null(row) && nrow(row)) as.numeric(row$rhat[1L]) else NA_real_,
          mcse_mean = if (!is.null(row) && nrow(row)) as.numeric(row$mcse_mean[1L]) else NA_real_,
          ess_type = "bulk_ess_rank_normalised")
      }
      default_params <- names(reps)
    }
  }

  # 2. Weighted INLA rho grid (AR1xAR1): marginal weighted support.
  grid <- post$grid %||% NULL
  if (!is.null(grid) && is.data.frame(grid) &&
      all(c("rho_row", "rho_col", "posterior_weight") %in% names(grid))) {
    if (!is.numeric(grid$posterior_weight) ||
        any(!is.finite(grid$posterior_weight)) ||
        any(grid$posterior_weight < 0) || sum(grid$posterior_weight) <= 0 ||
        any(!is.finite(grid$rho_row)) || any(!is.finite(grid$rho_col))) {
      afs_abort("AFS_E_POSTERIOR_SOURCE", paste0(
        "The retained INLA rho grid carries non-finite/negative weights ",
        "or support values, so no weighted posterior marginal can be ",
        "formed from it. Refit retaining a valid grid."))
    }
    for (nm in c("rho_row", "rho_col")) {
      w <- tapply(grid$posterior_weight, grid[[nm]], sum)
      support <- as.numeric(names(w)); weights <- as.numeric(w) / sum(w)
      reps[[nm]] <- list(
        type = "weighted_support", support = support, weights = weights,
        source = "inla_rho_grid_weighted_marginal",
        ess = if (sum(weights^2) > 0) 1 / sum(weights^2) else NA_real_,
        rhat = NA_real_, mcse_mean = NA_real_,
        ess_type = "effective_grid_support_not_mcmc_ess")
    }
    default_params <- c("rho_row", "rho_col")
  }

  # 3. Grid-weighted Normal mixtures of fixed effects (AR1xAR1).  Components
  #    are retained at fit time; older objects fall back to a declared
  #    single-Normal approximation from the stored mixture mean/sd.
  comps <- post$fixed_mixture_components %||% NULL
  if (!is.null(comps) && length(comps)) {
    for (nm in names(comps)) {
      cc <- comps[[nm]]
      if (is.null(cc$mean) || is.null(cc$sd) || is.null(cc$weight) ||
          !length(cc$mean) || length(cc$sd) != length(cc$mean) ||
          length(cc$weight) != length(cc$mean) ||
          any(!is.finite(cc$mean)) || any(!is.finite(cc$sd)) ||
          any(cc$sd <= 0) || any(!is.finite(cc$weight)) ||
          any(cc$weight < 0) || sum(cc$weight) <= 0) {
        afs_abort("AFS_E_POSTERIOR_SOURCE", paste0(
          "Retained Normal-mixture components for `", nm, "` are invalid ",
          "(need finite means, sd > 0 and non-negative weights summing ",
          "to a positive total), so no posterior marginal can be formed."))
      }
      reps[[nm]] <- list(
        type = "normal_mixture", means = cc$mean, sds = cc$sd,
        weights = cc$weight / sum(cc$weight),
        source = "grid_weighted_normal_mixture_marginal",
        ess = NA_real_, rhat = NA_real_, mcse_mean = NA_real_,
        ess_type = "not_applicable_deterministic_quadrature")
    }
    if (!length(default_params)) default_params <- names(comps)
    else default_params <- c(default_params, names(comps))
  } else if (!is.null(post$fixed_summary) && is.data.frame(post$fixed_summary) &&
             nrow(post$fixed_summary)) {
    fs <- as.data.frame(post$fixed_summary)
    for (i in seq_len(nrow(fs))) {
      if (!is.finite(fs$mean[i]) || !is.finite(fs$sd[i]) || fs$sd[i] <= 0) next
      reps[[as.character(fs$term[i])]] <- list(
        type = "normal_mixture", means = fs$mean[i], sds = fs$sd[i],
        weights = 1,
        source = "normal_approximation_to_stored_mixture_mean_sd_legacy_object",
        ess = NA_real_, rhat = NA_real_, mcse_mean = NA_real_,
        ess_type = "not_applicable_deterministic_quadrature")
    }
    default_params <- c(default_params, as.character(fs$term))
  }

  # 4. INLA SPDE: marginal densities when retained, else declared Normal
  #    approximation from summary.fixed mean/sd.  Hyperparameters are
  #    available on request (their scale is INLA's, declared in the source).
  fit <- object$fit %||% NULL
  add_inla <- function(summary_tab, marginals, source_prefix, make_default) {
    if (is.null(summary_tab) || !is.data.frame(summary_tab) || !nrow(summary_tab)) {
      return(invisible(NULL))
    }
    tab <- as.data.frame(summary_tab)
    pars <- rownames(tab) %||% as.character(seq_len(nrow(tab)))
    for (i in seq_along(pars)) {
      nm <- pars[i]; rep <- NULL
      if (!is.null(marginals) && !is.null(marginals[[nm]])) {
        mg <- as.matrix(marginals[[nm]])
        if (ncol(mg) >= 2L) {
          rep <- afs_rep_density_grid(mg[, 1L], mg[, 2L],
                                      paste0(source_prefix, "_marginal_density"))
        }
      }
      if (is.null(rep) && all(c("mean", "sd") %in% names(tab)) &&
          is.finite(tab$mean[i]) && is.finite(tab$sd[i]) && tab$sd[i] > 0) {
        rep <- list(type = "normal_mixture", means = tab$mean[i],
                    sds = tab$sd[i], weights = 1,
                    source = paste0(source_prefix,
                                    "_normal_approximation_from_summary_mean_sd"),
                    ess = NA_real_, rhat = NA_real_, mcse_mean = NA_real_,
                    ess_type = "not_applicable_deterministic_marginal")
      }
      if (!is.null(rep)) {
        reps[[nm]] <<- rep
        if (make_default) default_params <<- c(default_params, nm)
      }
    }
    invisible(NULL)
  }
  if (!length(reps) || identical(object$role, "spde_matern")) {
    add_inla(post$fixed, if (!is.null(fit)) fit$marginals.fixed else NULL,
             "inla_fixed", TRUE)
    add_inla(post$hyperpar, if (!is.null(fit)) fit$marginals.hyperpar else NULL,
             "inla_hyperpar_internal_scale", FALSE)
  }

  if (!length(reps)) {
    afs_abort("AFS_E_POSTERIOR_SOURCE", paste0(
      "This `afs_bayes` object (engine = ", object$engine %||% "unknown",
      ", role = ", object$role %||% "unknown", ") retains no usable ",
      "one-parameter posterior (no MCMC draws, no weighted grid, no ",
      "mixture components, no INLA marginals/summaries), so HDI/pd/ROPE ",
      "cannot be computed without inventing a distribution. Refit ",
      "retaining draws/marginals, or report the stored summaries as-is."))
  }
  list(reps = reps, default_params = unique(default_params))
}

afs_posterior_validate_args <- function(level, threshold, rope) {
  if (!is.numeric(level) || length(level) != 1L || !is.finite(level) ||
      level <= 0 || level >= 1) {
    afs_abort("AFS_E_ARGUMENT", "`level` must be a single number in (0, 1).")
  }
  if (!is.null(threshold) &&
      (!is.numeric(threshold) || length(threshold) != 1L || !is.finite(threshold))) {
    afs_abort("AFS_E_ARGUMENT", "`threshold` must be NULL or a single finite number (the declared null/threshold value for pd/ROPE).")
  }
  rope_interval <- NULL
  if (!is.null(rope)) {
    if (!is.numeric(rope) || !length(rope) %in% c(1L, 2L) ||
        any(!is.finite(rope))) {
      afs_abort("AFS_E_ARGUMENT", "`rope` must be NULL, a single positive half-width `delta`, or an interval `c(lower, upper)`.")
    }
    if (length(rope) == 1L) {
      if (rope <= 0) afs_abort("AFS_E_ARGUMENT", "A scalar `rope` is a half-width delta and must be > 0.")
      if (is.null(threshold)) {
        afs_abort("AFS_E_ARGUMENT", "A scalar `rope = delta` needs a declared `threshold`: the ROPE is [threshold - delta, threshold + delta]. Supply both, or give `rope = c(lower, upper)` directly.")
      }
      rope_interval <- c(threshold - rope, threshold + rope)
    } else {
      if (rope[1L] >= rope[2L]) afs_abort("AFS_E_ARGUMENT", "`rope = c(lower, upper)` must have lower < upper.")
      rope_interval <- as.numeric(rope)
    }
  }
  rope_interval
}

afs_posterior_summarise_rep <- function(nm, rep, level, threshold, rope_interval,
                                        gate) {
  ms <- afs_rep_mean_sd(rep)
  alpha <- 1 - level
  et <- c(lower = afs_rep_quantile(rep, alpha / 2),
          upper = afs_rep_quantile(rep, 1 - alpha / 2))
  hdi <- afs_rep_hdi(rep, level)
  median <- afs_rep_quantile(rep, 0.5)
  ess <- rep$ess %||% NA_real_
  # MCSE exists only where Monte Carlo error exists (draws).  For grid /
  # mixture / marginal representations the computation is deterministic
  # quadrature, so MCSE is NA by declaration, not zero by omission.
  mcse_prob <- function(p) {
    if (rep$type == "draws" && is.finite(ess) && ess > 0 && is.finite(p)) {
      sqrt(p * (1 - p) / ess)
    } else NA_real_
  }
  prob_gt <- prob_lt <- pd <- NA_real_
  if (!is.null(threshold)) {
    prob_gt <- afs_rep_prob_gt(rep, threshold)
    prob_lt <- afs_rep_cdf(rep, threshold) -
      if (rep$type %in% c("draws", "weighted_support")) {
        if (rep$type == "draws") mean(rep$draws == threshold)
        else sum(rep$weights[rep$support == threshold])
      } else 0
    # Probability of direction: posterior mass on the same side of the
    # threshold as the posterior median.
    pd <- if (median > threshold) prob_gt else if (median < threshold) prob_lt else max(prob_gt, prob_lt)
  }
  pct_rope <- NA_real_; hdi_rope <- NA_character_
  if (!is.null(rope_interval)) {
    pct_rope <- if (rep$type == "draws") {
      mean(rep$draws >= rope_interval[1L] & rep$draws <= rope_interval[2L])
    } else if (rep$type == "weighted_support") {
      sum(rep$weights[rep$support >= rope_interval[1L] &
                      rep$support <= rope_interval[2L]])
    } else {
      afs_rep_cdf(rep, rope_interval[2L]) - afs_rep_cdf(rep, rope_interval[1L])
    }
    hdi_rope <- if (hdi[["lower"]] >= rope_interval[1L] &&
                    hdi[["upper"]] <= rope_interval[2L]) "hdi_inside_rope"
      else if (hdi[["upper"]] < rope_interval[1L] ||
               hdi[["lower"]] > rope_interval[2L]) "hdi_outside_rope"
      else "hdi_overlaps_rope"
  }
  data.frame(
    parameter = nm,
    source = rep$source,
    mean = unname(ms[["mean"]]), sd = unname(ms[["sd"]]), median = median,
    mcse_mean = rep$mcse_mean %||% NA_real_,
    ess = ess, ess_type = rep$ess_type %||% NA_character_,
    rhat = rep$rhat %||% NA_real_,
    n_draws = if (rep$type == "draws") length(rep$draws) else NA_integer_,
    level = level,
    credible_lower = unname(et[["lower"]]), credible_upper = unname(et[["upper"]]),
    interval_type = paste0("equal-tail credible interval (posterior quantiles)"),
    hdi_lower = unname(hdi[["lower"]]), hdi_upper = unname(hdi[["upper"]]),
    hdi_mass = unname(hdi[["mass"]]),
    hdi_type = "shortest connected interval (HDI; disjoint HDI not fabricated)",
    threshold = if (is.null(threshold)) NA_real_ else threshold,
    prob_gt_threshold = prob_gt, prob_gt_threshold_mcse = mcse_prob(prob_gt),
    prob_lt_threshold = prob_lt,
    pd = pd, pd_mcse = mcse_prob(pd),
    rope_lower = if (is.null(rope_interval)) NA_real_ else rope_interval[1L],
    rope_upper = if (is.null(rope_interval)) NA_real_ else rope_interval[2L],
    pct_in_rope = pct_rope, pct_in_rope_mcse = mcse_prob(pct_rope),
    hdi_rope_relation = hdi_rope,
    gate_passed = gate$gate_passed, gate_status = gate$gate_status,
    stringsAsFactors = FALSE)
}

#' Posterior HDI / probability-of-direction / ROPE summary
#'
#' Summarises one-parameter posterior distributions retained in an
#' `afs_bayes` object: MCMC draws (`afs_bayes_mcmc()`), the weighted INLA
#' rho grid and grid-weighted Normal mixtures of fixed-effect marginals
#' (`afs_bayes_ar1xar1()`), or INLA marginal densities / declared Normal
#' approximations (`afs_bayes_spde()`). Each row declares its `source`, so
#' a posterior probability is never confused with a bootstrap frequency:
#' bootstrap objects and unlabelled numeric vectors are refused with
#' `AFS_E_POSTERIOR_SOURCE`, because HDI/ROPE applied to a bootstrap
#' frequency would mislabel a sampling frequency as a posterior statement.
#'
#' The threshold for the probability of direction (`pd`) and the ROPE are
#' never defaulted silently: supply `threshold` for `pd` /
#' `prob_gt_threshold`, and either `rope = delta` (ROPE =
#' `[threshold - delta, threshold + delta]`) or `rope = c(lower, upper)`.
#' Without them those columns are `NA` and the table says so. For MCMC
#' draws, bulk ESS, R-hat and MCSE (mean, probabilities) travel with every
#' row; for deterministic grid/mixture/marginal computations MCSE is `NA`
#' by declaration (quadrature has no Monte Carlo error) and grid ESS is
#' labelled effective support, not MCMC ESS. A failed convergence gate
#' warns downstream (`AFS_W_BAYES_GATE_FAILED`) or errors with
#' `on_gate_failed = "error"`; grid boundary mass, concentrated grid
#' failures and CPO failures are likewise re-declared.
#'
#' @param object An `afs_bayes` object.
#' @param parameters Parameter names to summarise; default is every
#'   retained one-parameter posterior (hyperparameters on request).
#' @param level Credible/HDI level.
#' @param threshold Declared null/threshold value for `pd`, or `NULL`.
#' @param rope `NULL`, a positive half-width delta around `threshold`, or
#'   `c(lower, upper)`.
#' @param on_gate_failed `"warn"` (default), `"error"`, or `"ignore"` for a
#'   failed convergence gate / downstream diagnostics.
#' @return S3 `afs_posterior_summary` with a declared `table` (tibble),
#'   level/threshold/ROPE, gate state and priors of the source object.
#' @examples
#' set.seed(1)
#' b <- structure(list(engine = "mcmc", role = "mcmc_spatial",
#'   posterior = list(samples = replicate(4, matrix(rnorm(1000, 1, 1), ncol = 1,
#'     dimnames = list(NULL, "contrast")), simplify = FALSE)),
#'   diagnostics = list(gate_passed = TRUE), priors = list(contrast = "N(0, 10^2)")),
#'   class = "afs_bayes")
#' afs_posterior_summary(b, threshold = 0, rope = 0.1)
#' @export
afs_posterior_summary <- function(object, parameters = NULL, level = 0.95,
                                  threshold = NULL, rope = NULL,
                                  on_gate_failed = c("warn", "error", "ignore")) {
  on_gate_failed <- afs_match(on_gate_failed, c("warn", "error", "ignore"),
                              "on_gate_failed")
  rope_interval <- afs_posterior_validate_args(level, threshold, rope)
  found <- afs_posterior_representations(object)
  gate <- afs_bayes_gate_enforce(object, on_gate_failed, "posterior summary")
  pars <- parameters %||% found$default_params
  if (!is.character(pars) || !length(pars)) {
    afs_abort("AFS_E_ARGUMENT", "`parameters` must name at least one retained posterior parameter.")
  }
  missing_pars <- setdiff(pars, names(found$reps))
  if (length(missing_pars)) {
    afs_abort("AFS_E_ARGUMENT", paste0(
      "Parameter(s) not retained in this object: ",
      paste(missing_pars, collapse = ", "), ". Available: ",
      paste(names(found$reps), collapse = ", "), "."))
  }
  tab <- do.call(rbind, lapply(pars, function(nm) {
    afs_posterior_summarise_rep(nm, found$reps[[nm]], level, threshold,
                                rope_interval, gate)
  }))
  structure(list(table = tibble::as_tibble(tab), level = level,
                 threshold = threshold, rope = rope_interval,
                 gate = gate, engine = object$engine, role = object$role,
                 priors = object$priors,
                 declaration = paste0(
                   "Posterior summary (not a bootstrap frequency). ",
                   if (is.null(threshold)) "No threshold declared: pd/probabilities are NA. "
                   else paste0("Threshold declared: ", threshold, ". "),
                   if (is.null(rope_interval)) "No ROPE declared: ROPE columns are NA."
                   else paste0("ROPE declared: [", rope_interval[1L], ", ",
                               rope_interval[2L], "]."))),
            class = "afs_posterior_summary")
}

#' Posterior exceedance probability and expected-loss decision
#'
#' Computes, for one retained posterior parameter, the posterior
#' probability of exceeding a declared threshold (or falling below it) and
#' the expected exceedance magnitude. A *decision* is only made under a
#' declared plan: supply `loss = c(false_positive = , false_negative = )`
#' (cost of acting when the claim is false / of not acting when it is true)
#' and the recommendation compares expected losses
#' `L_fp * (1 - p)` (act) vs `L_fn * p` (do not act). Without `loss` the
#' probability is reported and `recommendation` is `NA` with
#' `decision_status = "no_decision_without_declared_loss_plan"` -- the
#' package does not invent a loss function. Bootstrap frequencies are
#' refused (`AFS_E_POSTERIOR_SOURCE`); a failed convergence gate errors by
#' default here, because a decision on unconverged draws is worse than a
#' summary of them.
#'
#' @param object An `afs_bayes` object.
#' @param parameter Single retained parameter name.
#' @param threshold Declared threshold (required; never defaulted).
#' @param direction `"greater"`: claim is `parameter > threshold`;
#'   `"less"`: claim is `parameter < threshold`.
#' @param loss `NULL`, or named positive `c(false_positive, false_negative)`.
#' @param on_gate_failed `"error"` (default), `"warn"`, or `"ignore"`.
#' @return S3 `afs_posterior_decision` with probability, MCSE/ESS when
#'   draws, expected exceedance, expected losses and recommendation.
#' @examples
#' set.seed(1)
#' b <- structure(list(engine = "mcmc", role = "mcmc_spatial",
#'   posterior = list(samples = replicate(4, matrix(rnorm(1000, 1, 1), ncol = 1,
#'     dimnames = list(NULL, "contrast")), simplify = FALSE)),
#'   diagnostics = list(gate_passed = TRUE), priors = list()),
#'   class = "afs_bayes")
#' afs_posterior_decision(b, "contrast", threshold = 0)
#' afs_posterior_decision(b, "contrast", threshold = 0,
#'                        loss = c(false_positive = 4, false_negative = 1))
#' @export
afs_posterior_decision <- function(object, parameter, threshold,
                                   direction = c("greater", "less"),
                                   loss = NULL,
                                   on_gate_failed = c("error", "warn", "ignore")) {
  direction <- afs_match(direction, c("greater", "less"), "direction")
  on_gate_failed <- afs_match(on_gate_failed, c("error", "warn", "ignore"),
                              "on_gate_failed")
  if (missing(threshold) || is.null(threshold)) {
    afs_abort("AFS_E_ARGUMENT", "`threshold` is required and is never defaulted: declare the value the posterior must exceed (or fall below).")
  }
  afs_posterior_validate_args(0.95, threshold, NULL)
  if (!is.character(parameter) || length(parameter) != 1L) {
    afs_abort("AFS_E_ARGUMENT", "`parameter` must be a single retained parameter name.")
  }
  if (!is.null(loss)) {
    if (!is.numeric(loss) || is.null(names(loss)) ||
        !all(c("false_positive", "false_negative") %in% names(loss)) ||
        any(!is.finite(loss[c("false_positive", "false_negative")])) ||
        any(loss[c("false_positive", "false_negative")] <= 0)) {
      afs_abort("AFS_E_ARGUMENT", "`loss` must be named positive costs c(false_positive = , false_negative = ).")
    }
    loss <- loss[c("false_positive", "false_negative")]
  }
  found <- afs_posterior_representations(object)
  if (!parameter %in% names(found$reps)) {
    afs_abort("AFS_E_ARGUMENT", paste0(
      "Parameter `", parameter, "` is not retained in this object. Available: ",
      paste(names(found$reps), collapse = ", "), "."))
  }
  gate <- afs_bayes_gate_enforce(object, on_gate_failed, "posterior decision")
  rep <- found$reps[[parameter]]
  p_gt <- afs_rep_prob_gt(rep, threshold)
  p_claim <- if (direction == "greater") p_gt else afs_rep_cdf(rep, threshold) -
    if (rep$type == "draws") mean(rep$draws == threshold)
    else if (rep$type == "weighted_support") sum(rep$weights[rep$support == threshold])
    else 0
  exc <- afs_rep_exceedance(rep, threshold)
  ess <- rep$ess %||% NA_real_
  mcse <- if (rep$type == "draws" && is.finite(ess) && ess > 0) {
    sqrt(p_claim * (1 - p_claim) / ess)
  } else NA_real_
  el_act <- el_not <- prob_needed <- NA_real_
  recommendation <- NA_character_
  decision_status <- "no_decision_without_declared_loss_plan"
  if (!is.null(loss)) {
    el_act <- unname(loss[["false_positive"]] * (1 - p_claim))
    el_not <- unname(loss[["false_negative"]] * p_claim)
    prob_needed <- unname(loss[["false_positive"]] /
                          (loss[["false_positive"]] + loss[["false_negative"]]))
    recommendation <- if (el_act < el_not) "act_on_claim"
      else if (el_not < el_act) "do_not_act_on_claim" else "indifferent_expected_loss"
    decision_status <- "expected_loss_under_declared_plan"
  }
  structure(list(
    parameter = parameter, source = rep$source, threshold = threshold,
    direction = direction,
    claim = paste0(parameter, if (direction == "greater") " > " else " < ", threshold),
    prob_claim = p_claim, prob_claim_mcse = mcse,
    ess = ess, ess_type = rep$ess_type %||% NA_character_,
    rhat = rep$rhat %||% NA_real_,
    expected_exceedance_above = unname(exc[["above"]]),
    expected_shortfall_below = unname(exc[["below"]]),
    loss = loss, expected_loss_act = el_act,
    expected_loss_do_not_act = el_not,
    prob_needed_to_act = prob_needed,
    recommendation = recommendation, decision_status = decision_status,
    gate = gate, priors = object$priors,
    declaration = paste0(
      "Posterior probability from ", rep$source,
      " (not a bootstrap frequency). ",
      if (is.null(loss)) "No loss plan declared: probability only, no decision."
      else "Decision under the declared false-positive/false-negative loss plan.")),
    class = "afs_posterior_decision")
}

#' Prior sensitivity across explicitly re-fitted Bayesian objects
#'
#' Compares posterior summaries of the same parameters across two or more
#' `afs_bayes` fits of the same data under different *explicit* priors
#' (the package supplies no default prior, so sensitivity means re-fitting
#' with declared alternative priors and passing the fits here). Data
#' identity is checked by hash when available; identical priors warn,
#' because then nothing is being varied. Deltas are against the first
#' (reference) fit. Gate failures propagate downstream per fit.
#'
#' @param objects Named list of at least two `afs_bayes` fits; names label
#'   the prior scenarios.
#' @param parameters Parameters to compare; default is the intersection of
#'   retained parameters.
#' @param level,threshold,rope Passed to [afs_posterior_summary()].
#' @param on_gate_failed `"warn"` (default), `"error"`, or `"ignore"`.
#' @return S3 `afs_prior_sensitivity` with long table (scenario, parameter,
#'   summary, deltas vs reference, declared priors) and gate states.
#' @examples
#' set.seed(1)
#' mk <- function(mu) structure(list(engine = "mcmc", role = "mcmc_spatial",
#'   posterior = list(samples = replicate(4, matrix(rnorm(500, mu, 1), ncol = 1,
#'     dimnames = list(NULL, "contrast")), simplify = FALSE)),
#'   diagnostics = list(gate_passed = TRUE),
#'   priors = list(contrast = paste0("N(", mu, ", 1)")), data_hash = "same"),
#'   class = "afs_bayes")
#' afs_bayes_prior_sensitivity(list(weak = mk(1), sceptical = mk(0.6)),
#'                             threshold = 0)
#' @export
afs_bayes_prior_sensitivity <- function(objects, parameters = NULL,
                                        level = 0.95, threshold = NULL,
                                        rope = NULL,
                                        on_gate_failed = c("warn", "error", "ignore")) {
  on_gate_failed <- afs_match(on_gate_failed, c("warn", "error", "ignore"),
                              "on_gate_failed")
  if (!is.list(objects) || length(objects) < 2L ||
      !all(vapply(objects, inherits, logical(1), what = "afs_bayes"))) {
    afs_abort("AFS_E_ARGUMENT", "`objects` must be a named list of at least two `afs_bayes` fits under different explicit priors.")
  }
  labels <- names(objects)
  if (is.null(labels) || any(!nzchar(labels)) || anyDuplicated(labels)) {
    afs_abort("AFS_E_ARGUMENT", "`objects` must have unique non-empty names labelling the prior scenarios.")
  }
  hashes <- vapply(objects, function(z) z$data_hash %||% NA_character_, character(1))
  if (all(!is.na(hashes)) && length(unique(hashes)) > 1L) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "Prior-sensitivity fits do not share the same data hash; comparing posteriors across different data is not prior sensitivity.")
  }
  if (anyNA(hashes)) {
    afs_warn("AFS_W_BAYES_DIAGNOSTICS", "Data identity of prior-sensitivity fits could not be verified (missing data hash on at least one fit); the comparison assumes the same data.")
  }
  prior_txt <- vapply(objects, function(z) {
    paste(deparse(z$priors), collapse = " ")
  }, character(1))
  if (length(unique(prior_txt)) == 1L) {
    afs_warn("AFS_W_BAYES_PRIOR", "All prior-sensitivity fits declare identical priors; nothing is being varied, so deltas reflect only Monte Carlo / approximation noise.")
  }
  reps <- lapply(objects, afs_posterior_representations)
  pars <- parameters %||% Reduce(intersect, lapply(reps, function(z) names(z$reps)))
  if (!length(pars)) {
    afs_abort("AFS_E_ARGUMENT", "No parameter is retained in every fit; supply `parameters` retained in all of them.")
  }
  tabs <- lapply(labels, function(lb) {
    s <- afs_posterior_summary(objects[[lb]], parameters = pars, level = level,
                               threshold = threshold, rope = rope,
                               on_gate_failed = on_gate_failed)
    tab <- as.data.frame(s$table)
    tab$scenario <- lb
    tab$priors_declared <- prior_txt[[lb]]
    tab
  })
  tab <- do.call(rbind, tabs)
  ref <- tab[tab$scenario == labels[1L], , drop = FALSE]
  m <- match(tab$parameter, ref$parameter)
  tab$delta_mean_vs_reference <- tab$mean - ref$mean[m]
  tab$delta_hdi_width_vs_reference <-
    (tab$hdi_upper - tab$hdi_lower) - (ref$hdi_upper[m] - ref$hdi_lower[m])
  tab$delta_prob_gt_vs_reference <- tab$prob_gt_threshold - ref$prob_gt_threshold[m]
  tab <- tab[, c("scenario", setdiff(names(tab), "scenario")), drop = FALSE]
  structure(list(table = tibble::as_tibble(tab), reference = labels[1L],
                 level = level, threshold = threshold,
                 priors = stats::setNames(lapply(objects, `[[`, "priors"), labels),
                 declaration = paste0(
                   "Prior sensitivity by explicit re-fitting (no default prior ",
                   "is supplied or varied automatically); deltas vs reference ",
                   "scenario `", labels[1L], "`.")),
            class = "afs_prior_sensitivity")
}

# --- print / tidy / glance ----------------------------------------------------

#' @export
print.afs_posterior_summary <- function(x, n = 12L, digits = 3L, ...) {
  cat("Posterior summary (", x$engine %||% "bayes", "/", x$role %||% "",
      "; level = ", x$level, "; gate_passed = ",
      if (is.na(x$gate$gate_passed)) "not_evaluated" else x$gate$gate_passed,
      ")\n", sep = "")
  cat(x$declaration, "\n")
  tab <- as.data.frame(x$table)
  show <- tab[, intersect(c("parameter", "source", "mean", "sd", "median",
                            "hdi_lower", "hdi_upper", "pd", "pct_in_rope",
                            "ess", "mcse_mean"), names(tab)), drop = FALSE]
  print(utils::head(show, n), digits = digits, row.names = FALSE)
  if (nrow(show) > n) cat("showing ", n, " of ", nrow(show), " rows\n", sep = "")
  invisible(x)
}

#' @export
print.afs_posterior_decision <- function(x, ...) {
  cat("Posterior decision: P(", x$claim, ") = ", round(x$prob_claim, 4),
      if (is.finite(x$prob_claim_mcse)) paste0(" (MCSE ", signif(x$prob_claim_mcse, 3), ")") else "",
      " [", x$source, "; gate_passed = ",
      if (is.na(x$gate$gate_passed)) "not_evaluated" else x$gate$gate_passed, "]\n",
      sep = "")
  cat(x$declaration, "\n")
  if (!is.null(x$loss)) {
    cat("Expected loss act = ", signif(x$expected_loss_act, 4),
        "; do not act = ", signif(x$expected_loss_do_not_act, 4),
        "; recommendation = ", x$recommendation, "\n", sep = "")
  } else {
    cat("Recommendation: NA (", x$decision_status, ")\n", sep = "")
  }
  invisible(x)
}

#' @export
print.afs_prior_sensitivity <- function(x, n = 24L, digits = 3L, ...) {
  cat("Prior sensitivity (reference = ", x$reference, "; level = ", x$level, ")\n",
      sep = "")
  cat(x$declaration, "\n")
  tab <- as.data.frame(x$table)
  show <- tab[, intersect(c("scenario", "parameter", "mean", "hdi_lower",
                            "hdi_upper", "prob_gt_threshold",
                            "delta_mean_vs_reference",
                            "delta_hdi_width_vs_reference",
                            "delta_prob_gt_vs_reference", "gate_passed"),
                          names(tab)), drop = FALSE]
  print(utils::head(show, n), digits = digits, row.names = FALSE)
  if (nrow(show) > n) cat("showing ", n, " of ", nrow(show), " rows\n", sep = "")
  invisible(x)
}

#' @export
tidy.afs_posterior_summary <- function(x, ...) x$table

#' @export
glance.afs_posterior_summary <- function(x, ...) {
  tibble::tibble(class = "afs_posterior_summary", engine = x$engine,
                 role = x$role, level = x$level,
                 threshold = x$threshold %||% NA_real_,
                 n_parameters = nrow(x$table),
                 gate_passed = x$gate$gate_passed,
                 gate_status = x$gate$gate_status)
}
