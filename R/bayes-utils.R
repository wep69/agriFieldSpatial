# Internal helpers for Bayesian spatial workflows ----------------------------

afs_bayes_prior_pair <- function(x, arg, tail = c("lower", "upper")) {
  tail <- match.arg(tail)
  if (!is.numeric(x) || length(x) != 2L || any(!is.finite(x)) || x[1L] <= 0 || x[2L] <= 0 || x[2L] >= 1) {
    afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` must be c(threshold, probability), with threshold > 0 and probability in (0,1)."))
  }
  structure(as.numeric(x), names = c("threshold", "probability"), tail = tail)
}

afs_bayes_rho_prior <- function(x, arg) {
  if (is.null(x)) afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` is required; use an explicit Fisher-z Normal prior such as c(0, 0.75)."))
  if (is.numeric(x) && length(x) == 2L && all(is.finite(x)) && x[2L] > 0) return(list(type="fisher_normal", mean=as.numeric(x[1L]), sd=as.numeric(x[2L])))
  if (is.list(x) && identical(x$type %||% "fisher_normal", "fisher_normal") && is.numeric(x$mean) && length(x$mean)==1L && is.finite(x$mean) && is.numeric(x$sd) && length(x$sd)==1L && is.finite(x$sd) && x$sd>0) return(list(type="fisher_normal",mean=as.numeric(x$mean),sd=as.numeric(x$sd)))
  afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` must be c(mean_fisher_z, sd_fisher_z) or list(type='fisher_normal', mean=..., sd=...)."))
}

afs_bayes_log_rho_prior <- function(rho, prior) {
  if (any(!is.finite(rho)) || any(abs(rho) >= 1)) return(rep(-Inf, length(rho)))
  z <- atanh(rho)
  stats::dnorm(z, prior$mean, prior$sd, log=TRUE) - log1p(-rho^2)
}

afs_bayes_precision_prior <- function(x, arg = "prior_precision") {
  if (is.null(x)) afs_abort("AFS_E_BAYES_PRIOR", paste0("`", arg, "` is required for Bayesian AR1xAR1; use c(sd0, probability) for a PC precision prior."))
  x <- afs_bayes_prior_pair(x, arg, "upper")
  as.numeric(x)
}

afs_bayes_logsumexp <- function(x) {
  ok <- is.finite(x); if (!any(ok)) return(-Inf)
  m <- max(x[ok]); m + log(sum(exp(x[ok]-m)))
}

# Weighted quantile with linear interpolation of the weighted CDF between
# support points (the previous step function made quantiles jump between the
# few grid values and hid where mass sat between cells).
afs_bayes_weighted_quantile <- function(x, w, probs=c(.025,.5,.975)) {
  ok <- is.finite(x) & is.finite(w) & w >= 0
  if (!any(ok) || sum(w[ok]) <= 0) return(rep(NA_real_,length(probs)))
  x<-x[ok]; w<-w[ok]/sum(w[ok]); o<-order(x); x<-x[o]; w<-w[o]
  # Collapse duplicated support points (marginal grid rows repeat values).
  ux <- unique(x)
  if (length(ux) < length(x)) {
    w <- as.numeric(rowsum(w, group = match(x, ux)))
    x <- ux
  }
  cw <- cumsum(w)
  vapply(probs, function(p) {
    if (p <= cw[1L]) return(x[1L])
    i <- which(cw >= p)[1L]
    if (is.na(i)) return(x[length(x)])
    if (i == 1L || cw[i] == cw[i-1L]) return(x[i])
    x[i-1L] + (x[i]-x[i-1L]) * (p - cw[i-1L]) / (cw[i]-cw[i-1L])
  }, numeric(1))
}

afs_bayes_bundle <- function(engine, role, fit, data, design, formula, priors, posterior=list(), diagnostics=list(), routing_log=NULL, seed=NULL, approximation=NULL, metadata=list()) {
  structure(list(engine=engine, role=role, fit=fit, data=data, design=design, formula=formula,
                 priors=priors, posterior=posterior, diagnostics=diagnostics,
                 routing_log=routing_log, seed=seed, approximation=approximation,
                 data_hash=attr(data,"afs_hash",exact=TRUE),
                 bayes_hash=afs_hash(list(engine=engine,role=role,formula=deparse(formula),priors=priors,data_hash=attr(data,"afs_hash",exact=TRUE),approximation=approximation)),
                 metadata=metadata), class=c("afs_bayes",paste0("afs_bayes_",engine)))
}

afs_bayes_inla_summary <- function(fit) {
  list(fixed=fit$summary.fixed %||% NULL,
       hyperpar=fit$summary.hyperpar %||% NULL,
       random=fit$summary.random %||% NULL,
       fitted=fit$summary.fitted.values %||% NULL,
       waic=fit$waic$waic %||% NA_real_, dic=fit$dic$dic %||% NA_real_,
       cpo=fit$cpo$cpo %||% NULL, pit=fit$cpo$pit %||% NULL,
       marginal_likelihood=fit$mlik %||% NULL)
}

afs_bayes_inla_log_mlik <- function(fit) {
  z <- fit$mlik %||% NULL
  if (is.null(z)) return(NA_real_)
  zz <- suppressWarnings(as.numeric(z))
  zz <- zz[is.finite(zz)]
  if (!length(zz)) NA_real_ else zz[1L]
}

# Default rho grid (B9): Fisher-z-uniform points reaching +-0.98, so a true
# rho of 0.92 is interior instead of beyond a +-0.85 truncation, with denser
# support where the prior/posterior curvature is highest.  Non-uniform
# spacing is exactly why quadrature cell widths enter the posterior weights.
afs_bayes_grid <- function(control) {
  grid <- control$rho_grid %||% tanh(seq(atanh(-.98), atanh(.98), length.out=18L))
  if (!is.numeric(grid) || length(grid)<3L || any(!is.finite(grid)) || any(abs(grid)>=1)) afs_abort("AFS_E_ARGUMENT", "`control$rho_grid` must contain at least three finite correlations strictly inside (-1,1).")
  sort(unique(as.numeric(grid)))
}

# Trapezoidal cell widths for a sorted 1-D grid: interior cells span the
# midpoints to neighbours, edge cells extend half an interval outward.
afs_bayes_quadrature_widths <- function(grid) {
  grid <- sort(unique(as.numeric(grid)))
  if (length(grid) < 2L) return(rep(1, length(grid)))
  mid <- (grid[-length(grid)] + grid[-1L]) / 2
  # Edge cells extend half an interval outward, clipped to the correlation
  # support (-1, 1) so a truncated user grid does not invent mass outside it.
  edges <- c(max(-1, grid[1L] - (mid[1L]-grid[1L])), mid,
             min(1, grid[length(grid)] + (grid[length(grid)]-mid[length(mid)])))
  diff(edges)
}

# Posterior weights over the 2-D rho grid from per-cell log marginal
# likelihoods and log priors, including quadrature widths.  Pure function of
# the audit table so it is testable without INLA.  Failed cells keep weight 0
# but are counted, and their location is summarised: failures concentrated at
# high |rho| bias the renormalised posterior and must not pass silently.
afs_bayes_grid_posterior <- function(grid) {
  wr <- afs_bayes_quadrature_widths(grid$rho_row)
  wc <- afs_bayes_quadrature_widths(grid$rho_col)
  names(wr) <- as.character(sort(unique(grid$rho_row)))
  names(wc) <- as.character(sort(unique(grid$rho_col)))
  log_quad <- log(wr[as.character(grid$rho_row)]) + log(wc[as.character(grid$rho_col)])
  grid$log_quadrature <- as.numeric(log_quad)
  logpost <- grid$log_mlik + grid$log_prior + grid$log_quadrature
  logpost[!is.finite(logpost)] <- -Inf
  z0 <- afs_bayes_logsumexp(logpost)
  grid$posterior_weight <- if (is.finite(z0)) exp(logpost - z0) else rep(0, nrow(grid))
  if (sum(grid$posterior_weight) > 0) grid$posterior_weight <- grid$posterior_weight / sum(grid$posterior_weight)
  ok <- grid$status == "ok" & is.finite(grid$log_mlik)
  edge_r <- range(grid$rho_row); edge_c <- range(grid$rho_col)
  boundary_mass <- list(
    rho_row_low  = sum(grid$posterior_weight[grid$rho_row == edge_r[1L]]),
    rho_row_high = sum(grid$posterior_weight[grid$rho_row == edge_r[2L]]),
    rho_col_low  = sum(grid$posterior_weight[grid$rho_col == edge_c[1L]]),
    rho_col_high = sum(grid$posterior_weight[grid$rho_col == edge_c[2L]])
  )
  outer <- abs(grid$rho_row) >= .9 | abs(grid$rho_col) >= .9
  failures <- list(
    n_grid = nrow(grid), n_success = sum(ok), n_failed = sum(!ok),
    failure_fraction = if (nrow(grid)) sum(!ok)/nrow(grid) else NA_real_,
    failure_fraction_outer = if (any(outer)) sum(!ok & outer)/sum(outer) else NA_real_,
    failure_fraction_inner = if (any(!outer)) sum(!ok & !outer)/sum(!outer) else NA_real_
  )
  failures$concentrated_outer <- is.finite(failures$failure_fraction_outer) &&
    is.finite(failures$failure_fraction_inner) &&
    failures$failure_fraction_outer > failures$failure_fraction_inner + .1
  list(grid = grid, boundary_mass = boundary_mass, failures = failures,
       effective_grid = if (sum(grid$posterior_weight^2) > 0) 1/sum(grid$posterior_weight^2) else NA_real_)
}

# Mixture of per-cell INLA fixed-effect summaries over grid posterior
# weights.  Mean/variance are exact mixture moments; quantiles invert the
# mixture CDF under a Normal approximation to each cell marginal (mean/sd
# only), which is declared in the output rather than presented as exact.
afs_bayes_mixture_fixed <- function(summaries, weights) {
  keep <- !vapply(summaries, is.null, logical(1)) & is.finite(weights) & weights > 0
  summaries <- summaries[keep]; weights <- weights[keep]
  if (!length(summaries) || sum(weights) <= 0) return(NULL)
  weights <- weights / sum(weights)
  terms <- rownames(summaries[[1L]])
  if (is.null(terms)) terms <- paste0("term_", seq_len(nrow(summaries[[1L]])))
  rows <- lapply(seq_along(terms), function(j) {
    m <- vapply(summaries, function(z) {
      i <- match(terms[j], rownames(z)); if (is.na(i)) NA_real_ else z$mean[i]
    }, numeric(1))
    s <- vapply(summaries, function(z) {
      i <- match(terms[j], rownames(z)); if (is.na(i)) NA_real_ else z$sd[i]
    }, numeric(1))
    ok <- is.finite(m) & is.finite(s) & s > 0
    if (!any(ok)) return(data.frame(term=terms[j], mean=NA_real_, sd=NA_real_,
                                    q025=NA_real_, median=NA_real_, q975=NA_real_,
                                    stringsAsFactors=FALSE))
    m <- m[ok]; s <- s[ok]; w <- weights[ok] / sum(weights[ok])
    mu <- sum(w*m); va <- sum(w*(s^2 + m^2)) - mu^2; sdv <- sqrt(max(va, 0))
    cdf <- function(q) sum(w * stats::pnorm(q, m, s))
    qs <- vapply(c(.025,.5,.975), function(p) {
      lo <- min(m - 6*s); hi <- max(m + 6*s)
      tryCatch(stats::uniroot(function(q) cdf(q)-p, c(lo,hi))$root,
               error=function(e) mu + stats::qnorm(p)*sdv)
    }, numeric(1))
    data.frame(term=terms[j], mean=mu, sd=sdv, q025=qs[1L], median=qs[2L],
               q975=qs[3L], stringsAsFactors=FALSE)
  })
  out <- do.call(rbind, rows)
  attr(out, "method") <- "grid_weighted_mixture_normal_cell_approximation"
  # Retain the mixture components themselves (per term: cell mean/sd and
  # renormalised grid weight) so downstream posterior summaries can compute
  # HDI/pd/ROPE from the actual mixture CDF instead of approximating the
  # mixture by a single Normal with the mixture mean/sd.
  components <- lapply(seq_along(terms), function(j) {
    m <- vapply(summaries, function(z) {
      i <- match(terms[j], rownames(z)); if (is.na(i)) NA_real_ else z$mean[i]
    }, numeric(1))
    s <- vapply(summaries, function(z) {
      i <- match(terms[j], rownames(z)); if (is.na(i)) NA_real_ else z$sd[i]
    }, numeric(1))
    ok <- is.finite(m) & is.finite(s) & s > 0
    if (!any(ok)) return(NULL)
    data.frame(mean = m[ok], sd = s[ok],
               weight = weights[ok] / sum(weights[ok]),
               stringsAsFactors = FALSE)
  })
  names(components) <- terms
  attr(out, "components") <- Filter(Negate(is.null), components)
  out
}

afs_ar1_precision_unit <- function(n, rho) {
  if (!is.numeric(n)||length(n)!=1L||n<2||n!=as.integer(n)||!is.finite(rho)||abs(rho)>=1) afs_abort("AFS_E_ARGUMENT","Invalid AR1 precision request.")
  R <- outer(seq_len(n),seq_len(n),function(i,j) rho^abs(i-j))
  solve(R)
}

afs_bayes_design_fixed_formula <- function(formula, design) afs_add_design_fixed_terms(afs_as_formula(formula), design)

# --- MCMC diagnostics: rank-normalised split-R-hat and bulk ESS ------------
# Implemented natively (Vehtari et al., 2021) so diagnostics do not depend on
# the optional coda package, which is not even in Suggests (B10).

afs_bayes_rank_normalise <- function(x) {
  r <- rank(x, ties.method = "average")
  stats::qnorm((r - 3/8) / (length(x) - 1/4))
}

afs_bayes_split_chains <- function(chains) {
  # chains: list of numeric vectors (one parameter). Split each in half.
  out <- list()
  for (z in chains) {
    n <- length(z); h <- floor(n/2)
    if (h < 2L) next
    out[[length(out)+1L]] <- z[seq_len(h)]
    out[[length(out)+1L]] <- z[(n-h+1L):n]
  }
  out
}

afs_bayes_rhat_one <- function(chains) {
  sp <- afs_bayes_split_chains(chains)
  if (length(sp) < 2L) return(NA_real_)
  n <- length(sp[[1L]])
  allv <- unlist(sp)
  # Constant (stuck-sampler) chains have no meaningful R-hat: NA, never 1.
  if (!is.finite(stats::var(allv)) || stats::var(allv) == 0) return(NA_real_)
  z <- afs_bayes_rank_normalise(allv)
  zm <- matrix(z, nrow = n)
  # Folded version guards against scale differences between chains.
  med <- stats::median(allv)
  f <- afs_bayes_rank_normalise(abs(allv - med))
  fm <- matrix(f, nrow = n)
  rhat_of <- function(m) {
    W <- mean(apply(m, 2L, stats::var))
    B <- n * stats::var(colMeans(m))
    if (!is.finite(W) || W <= 0) return(NA_real_)
    sqrt(((n-1)/n * W + B/n) / W)
  }
  max(rhat_of(zm), rhat_of(fm), na.rm = TRUE)
}

afs_bayes_ess_one <- function(chains) {
  sp <- afs_bayes_split_chains(chains)
  if (!length(sp)) return(NA_real_)
  n <- length(sp[[1L]]); m <- length(sp)
  allv <- unlist(sp)
  if (!is.finite(stats::var(allv)) || stats::var(allv) == 0) return(NA_real_)
  z <- matrix(afs_bayes_rank_normalise(allv), nrow = n)
  # Variogram-based autocorrelation (Vehtari et al. eq. for ESS).
  chain_var <- apply(z, 2L, stats::var)
  W <- mean(chain_var)
  B <- n * stats::var(colMeans(z))
  var_plus <- (n-1)/n * W + B/n
  if (!is.finite(var_plus) || var_plus <= 0) return(NA_real_)
  rho_hat <- numeric(n)
  rho_hat[1L] <- 1
  for (t in seq_len(n-1L)) {
    d <- z[(t+1L):n, , drop=FALSE] - z[seq_len(n-t), , drop=FALSE]
    rho_hat[t+1L] <- 1 - mean(d^2) / (2 * var_plus)
  }
  # Geyer initial positive / monotone sequence on paired sums.
  max_t <- n - 1L
  tau <- -rho_hat[1L]
  prev_pair <- Inf
  t <- 0L
  while (t + 1L <= max_t) {
    pair <- rho_hat[t+1L] + rho_hat[t+2L]
    if (!is.finite(pair) || pair < 0) break
    pair <- min(pair, prev_pair)
    tau <- tau + 2 * pair
    prev_pair <- pair
    t <- t + 2L
  }
  tau <- max(tau, 1 / log10(m * n))
  (m * n) / tau
}

# samples: a matrix (single chain, split internally) or a list of matrices
# (one per chain, columns = parameters).  Returns per-parameter posterior
# summary with real R-hat/ESS and a convergence gate; never fabricates
# diagnostics that the chains cannot support.
afs_bayes_mcmc_diagnostics <- function(samples, chains = NULL,
                                       rhat_threshold = 1.01, ess_threshold = 400) {
  empty <- list(rhat = NA_real_, ess = NA_real_, summary = NULL,
                max_rhat = NA_real_, min_ess = NA_real_,
                gate_passed = FALSE, status = "samples_unavailable",
                issues = "no usable posterior samples")
  if (is.null(samples)) return(empty)
  mats <- if (is.list(samples) && !is.data.frame(samples)) samples else list(samples)
  mats <- lapply(mats, function(z) tryCatch(as.matrix(z), error=function(e) NULL))
  mats <- Filter(function(z) !is.null(z) && nrow(z) > 0L && ncol(z) > 0L, mats)
  if (!length(mats)) return(empty)
  issues <- character()
  # Align parameters BY NAME when names are present.  Positional alignment of
  # differently ordered columns silently mixes parameters.
  cn <- lapply(mats, colnames)
  if (any(!vapply(cn, is.null, logical(1)))) {
    if (any(vapply(cn, is.null, logical(1))) ||
        any(vapply(cn, function(z) anyDuplicated(z) > 0L, logical(1))) ||
        !all(vapply(cn[-1L], function(z) setequal(z, cn[[1L]]), logical(1)))) {
      empty$status <- "invalid_chain_alignment"
      empty$issues <- "chain parameter names are missing, duplicated, or differ between chains; parameters cannot be aligned by name"
      empty$n_chains <- length(mats)
      return(empty)
    }
    mats <- lapply(mats, function(z) z[, cn[[1L]], drop = FALSE])
  }
  p <- ncol(mats[[1L]])
  if (any(vapply(mats, ncol, integer(1)) != p)) {
    empty$status <- "invalid_chain_alignment"
    empty$issues <- "chains have different numbers of parameters"
    empty$n_chains <- length(mats)
    return(empty)
  }
  par_names <- colnames(mats[[1L]]) %||% paste0("par_", seq_len(p))
  n_input <- vapply(mats, nrow, integer(1))
  if (length(unique(n_input)) > 1L) {
    issues <- c(issues, paste0(
      "chains have unequal lengths (", paste(n_input, collapse = "/"),
      "); diagnostics use the common prefix of ", min(n_input),
      " draws per chain and the gate cannot pass"))
    mats <- lapply(mats, function(z) z[seq_len(min(n_input)), , drop = FALSE])
  }
  if (length(mats) < 2L) {
    issues <- c(issues, "only one chain: between-chain R-hat is impossible, so convergence cannot be claimed from split-chain diagnostics alone")
  }
  total_draws <- sum(vapply(mats, nrow, integer(1)))
  rows <- lapply(seq_len(p), function(j) {
    ch <- lapply(mats, function(z) as.numeric(z[, j]))
    n_nonfinite <- sum(!is.finite(unlist(ch)))
    degenerate <- all(vapply(ch, function(z) {
      v <- stats::var(z[is.finite(z)]); !is.finite(v) || v == 0
    }, logical(1)))
    allv <- unlist(ch); allv <- allv[is.finite(allv)]
    if (!length(allv)) {
      return(data.frame(parameter=par_names[j], mean=NA_real_, sd=NA_real_,
                        q025=NA_real_, median=NA_real_, q975=NA_real_,
                        mcse_mean=NA_real_, ess_bulk=NA_real_, rhat=NA_real_,
                        n_nonfinite=n_nonfinite, degenerate=degenerate,
                        ess_capped=FALSE,
                        stringsAsFactors=FALSE))
    }
    # Non-finite draws or a stuck (constant) sampler invalidate R-hat/ESS for
    # this parameter; they are never recycled or silently dropped into a
    # passing gate.  A single chain likewise gets no R-hat.
    invalid <- n_nonfinite > 0L || degenerate || length(mats) < 2L
    ess <- if (invalid) NA_real_ else afs_bayes_ess_one(ch)
    # Cap ESS at the retained draw count: the spacing/rank estimator can
    # exceed N slightly for iid draws, which would understate MCSE.
    ess_capped <- is.finite(ess) && ess > total_draws
    if (ess_capped) ess <- total_draws
    sdv <- stats::sd(allv)
    data.frame(parameter = par_names[j], mean = mean(allv), sd = sdv,
               q025 = unname(stats::quantile(allv, .025)),
               median = stats::median(allv),
               q975 = unname(stats::quantile(allv, .975)),
               mcse_mean = if (is.finite(ess) && ess > 0) sdv/sqrt(ess) else NA_real_,
               ess_bulk = ess,
               rhat = if (invalid) NA_real_ else afs_bayes_rhat_one(ch),
               n_nonfinite = n_nonfinite, degenerate = degenerate,
               ess_capped = ess_capped,
               stringsAsFactors = FALSE)
  })
  summ <- do.call(rbind, rows)
  if (any(summ$n_nonfinite > 0L)) {
    issues <- c(issues, paste0(
      "non-finite draws in parameter(s) ",
      paste(summ$parameter[summ$n_nonfinite > 0L], collapse = ", "),
      " (", sum(summ$n_nonfinite), " draws); R-hat/ESS are NA for them"))
  }
  if (any(summ$degenerate)) {
    issues <- c(issues, paste0(
      "constant/degenerate chains (stuck sampler) for parameter(s) ",
      paste(summ$parameter[summ$degenerate], collapse = ", "),
      "; R-hat/ESS are NA, never a pass"))
  }
  max_rhat <- if (any(is.finite(summ$rhat))) max(summ$rhat[is.finite(summ$rhat)]) else NA_real_
  min_ess <- if (any(is.finite(summ$ess_bulk))) min(summ$ess_bulk[is.finite(summ$ess_bulk)]) else NA_real_
  gate <- !length(issues) && is.finite(max_rhat) && is.finite(min_ess) &&
    all(is.finite(summ$rhat)) && all(is.finite(summ$ess_bulk)) &&
    max_rhat <= rhat_threshold && min_ess >= ess_threshold
  list(rhat = stats::setNames(summ$rhat, summ$parameter),
       ess = stats::setNames(summ$ess_bulk, summ$parameter),
       summary = summ, max_rhat = max_rhat, min_ess = min_ess,
       rhat_threshold = rhat_threshold, ess_threshold = ess_threshold,
       n_chains = length(mats), n_draws_input = n_input,
       n_draws_retained = total_draws, issues = issues,
       gate_passed = gate,
       status = if (gate) "converged"
                else if (length(issues)) "invalid_or_degenerate_chains"
                else "convergence_gate_failed")
}

# Overdispersed starting values per chain (B10): identical starts make R-hat
# meaningless.  Numeric leaves of the backend-native `starting` list are
# perturbed deterministically across chains -- log scale for positive values,
# logit scale for (0,1) values, scaled additive otherwise -- with the spread
# declared and recorded.  A list of per-chain starting lists is used as-is.
afs_bayes_overdispersed_starting <- function(starting, chains, jitter = 0.7, seed = NULL) {
  if (is.null(starting)) return(list(starting = rep(list(NULL), chains), mode = "none"))
  if (is.list(starting) && length(starting) == chains && chains > 1L &&
      all(vapply(starting, is.list, logical(1)))) {
    return(list(starting = starting, mode = "user_per_chain"))
  }
  if (!is.numeric(jitter) || length(jitter) != 1L || !is.finite(jitter) || jitter < 0) {
    afs_abort("AFS_E_ARGUMENT", "`starting_jitter` must be a single non-negative number.")
  }
  if (chains == 1L || jitter == 0) {
    return(list(starting = rep(list(starting), chains),
                mode = if (jitter == 0) "identical_declared" else "single_chain"))
  }
  spread <- seq(-jitter, jitter, length.out = chains)
  perturb <- function(x, delta) {
    if (is.list(x)) return(lapply(x, perturb, delta = delta))
    if (!is.numeric(x) || !length(x)) return(x)
    vapply(x, function(v) {
      if (!is.finite(v)) return(v)
      if (v > 0 && v < 1) stats::plogis(stats::qlogis(v) + delta)
      else if (v > 0) v * exp(delta)
      else v + delta * max(1, abs(v))
    }, numeric(1))
  }
  list(starting = lapply(spread, function(d) perturb(starting, d)),
       mode = "overdispersed", jitter = jitter, spread = spread)
}

# Save/restore the global RNG state around seeded backend runs.
afs_bayes_rng_guard <- function() {
  had <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  old <- if (had) get(".Random.seed", envir = .GlobalEnv) else NULL
  function() {
    if (had) assign(".Random.seed", old, envir = .GlobalEnv)
    else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(".Random.seed", envir = .GlobalEnv)
    }
    invisible(NULL)
  }
}
