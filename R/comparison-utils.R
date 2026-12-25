# Internal comparison and genetic-estimand utilities -------------------------

afs_model_family_scale <- function(model) {
  if (!afs_is_model(model)) afs_abort("AFS_E_MODEL_COMPARISON", "Comparison requires `afs_model` objects.")
  fam <- tryCatch({
    if (!is.null(model$family) && !is.null(model$family$family)) model$family$family
    else if (model$engine == "glmmTMB") stats::family(model$fit)$family
    else if (model$engine == "INLA_spde") model$backend_diagnostics$family %||% "gaussian"
    else "gaussian"
  }, error = function(e) "gaussian")
  as.character(fam)[1L]
}

afs_fixed_signature <- function(model) {
  ff <- afs_as_formula(model$formula)
  paste(sort(attr(stats::terms(ff), "term.labels")), collapse = " + ")
}

afs_model_nobs <- function(model) {
  n <- tryCatch(stats::nobs(model$fit), error = function(e) NA_integer_)
  if (!is.finite(n)) n <- length(model$analysis_rows %||% integer())
  as.integer(n)
}

afs_model_likelihood_type <- function(model) {
  if (isTRUE(model$REML)) return("REML")
  if (identical(model$REML, FALSE)) return("ML")
  if (model$engine %in% c("classical")) return("ML")
  "unknown"
}

afs_model_loglik <- function(model) {
  if (!is.null(model$logLik) && is.finite(model$logLik)) return(as.numeric(model$logLik))
  fit_ll <- afs_fit_field(model$fit, "logLik")
  if (!is.null(fit_ll) && is.finite(fit_ll)) return(as.numeric(fit_ll))
  if (!is.null(model$backend_diagnostics$logLik) && is.finite(model$backend_diagnostics$logLik)) {
    return(as.numeric(model$backend_diagnostics$logLik))
  }
  # Native AR1xAR1 stores the profiled (RE)ML negative log-likelihood.
  fit_obj <- afs_fit_field(model$fit, "objective")
  if (model$engine %in% c("native_ar1xar1", "sommer_profile") &&
      !is.null(fit_obj) && is.finite(fit_obj)) {
    return(-as.numeric(fit_obj))
  }
  tryCatch(as.numeric(stats::logLik(model$fit)), error = function(e) NA_real_)
}

afs_model_df <- function(model) {
  # Complete parameter count: fixed coefficients plus every estimated
  # covariance/variance parameter. Counting only coefficients understates
  # the AICc correction for native spatial models.
  z <- tryCatch(attr(stats::logLik(model$fit), "df"), error = function(e) NA_real_)
  if (is.finite(z)) return(as.numeric(z)[1L])
  fit_coef <- afs_fit_field(model$fit, "coefficients")
  nfix <- if (!is.null(fit_coef)) length(fit_coef) else NA_real_
  if (!is.finite(nfix)) {
    # S4 backends (lme4) expose fixed coefficients only through coef/fixef.
    nfix <- tryCatch(length(stats::coef(model$fit)), error = function(e) NA_real_)
  }
  if (!is.finite(nfix)) return(NA_real_)
  if (model$engine == "native_geostat") {
    theta <- afs_fit_field(model$fit, "optimizer")$par
    # theta holds exactly the estimated covariance parameters: with
    # nugget = FALSE there is no nugget parameter to count (B5).
    ncov <- if (!is.null(theta)) length(theta) else
      2L + as.integer(isTRUE((model$spatial_parameters$nugget %||% 0) > 0)) +
        as.integer(is.finite(model$spatial_parameters$shape %||% NA_real_))
    return(nfix + ncov)
  }
  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
    est <- tryCatch(afs_prop(model$spec, "residual_structure")$estimate, error = function(e) NULL)
    nrho <- if (identical(est, "none")) 0L else if (length(est) == 1L && est %in% c("row", "col")) 1L else 2L
    nrand <- length(afs_fit_field(model$fit, "random_variances") %||% numeric())
    return(nfix + nrho + 1L + as.integer(isTRUE((model$nugget %||% 0) > 0)) + nrand)
  }
  if (model$engine %in% c("geoR", "georob")) {
    pars <- model$spatial_parameters %||% model$backend_diagnostics$parameters %||% list()
    ncov <- 2L + as.integer(isTRUE((pars$nugget %||% 0) > 0)) +
      as.integer(model$covariance_family %in% c("matern", "cauchy"))
    return(nfix + ncov)
  }
  nfix
}

afs_model_aic <- function(model) {
  if (!is.null(model$aic) && is.finite(model$aic)) return(as.numeric(model$aic))
  fit_aic <- afs_fit_field(model$fit, "aic")
  if (!is.null(fit_aic) && is.finite(fit_aic)) return(as.numeric(fit_aic))
  z <- tryCatch(as.numeric(stats::AIC(model$fit)), error = function(e) NA_real_)
  if (is.finite(z)) return(z)
  ll <- afs_model_loglik(model); k <- afs_model_df(model)
  if (all(is.finite(c(ll, k)))) -2 * ll + 2 * k else NA_real_
}

afs_model_bic <- function(model) {
  if (!is.null(model$bic) && is.finite(model$bic)) return(as.numeric(model$bic))
  fit_bic <- afs_fit_field(model$fit, "bic")
  if (!is.null(fit_bic) && is.finite(fit_bic)) return(as.numeric(fit_bic))
  z <- tryCatch(as.numeric(stats::BIC(model$fit)), error = function(e) NA_real_)
  if (is.finite(z)) return(z)
  ll <- afs_model_loglik(model); k <- afs_model_df(model); n <- afs_model_nobs(model)
  if (all(is.finite(c(ll, k, n))) && n > 0) -2 * ll + log(n) * k else NA_real_
}

afs_model_aicc <- function(model) {
  aic <- afs_model_aic(model); k <- afs_model_df(model); n <- afs_model_nobs(model)
  if (!all(is.finite(c(aic,k,n))) || n <= k + 1) return(NA_real_)
  aic + (2 * k * (k + 1))/(n - k - 1)
}

# Single definition used everywhere (compare, precision gain, bootstrap):
# residual_variance is the CONDITIONAL (nugget / within-plot) variance given
# the spatial field and random effects. The marginal variance (nugget + psill
# etc.) is reported separately and must never be mixed into this criterion.
afs_model_residual_variance <- function(model) {
  if (!afs_is_model(model)) return(NA_real_)
  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
    return(as.numeric(model$nugget %||% afs_fit_field(model$fit, "nugget") %||% NA_real_))
  }
  if (model$engine == "native_geostat") {
    p <- model$spatial_parameters %||% afs_fit_field(model$fit, "parameters") %||% list()
    return(as.numeric(p$nugget %||% NA_real_))
  }
  if (model$engine == "SpATS") {
    return(tryCatch(as.numeric(afs_fit_field(model$fit, "psi")[1L]), error = function(e) NA_real_))
  }
  z <- tryCatch(stats::sigma(model$fit)^2, error = function(e) NA_real_)
  as.numeric(z)[1L]
}

afs_model_marginal_variance <- function(model) {
  if (!afs_is_model(model)) return(NA_real_)
  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) {
    return(as.numeric(model$spatial_variance %||% afs_fit_field(model$fit, "sigma2") %||% NA_real_) +
             as.numeric(model$nugget %||% afs_fit_field(model$fit, "nugget") %||% 0) +
             sum(afs_fit_field(model$fit, "random_variances") %||% numeric()))
  }
  if (model$engine == "native_geostat") {
    p <- model$spatial_parameters %||% afs_fit_field(model$fit, "parameters") %||% list()
    return(as.numeric(p$nugget %||% 0) + as.numeric(p$psill %||% NA_real_))
  }
  # For mixed models add random-intercept variances to the conditional part.
  base <- afs_model_residual_variance(model)
  if (model$engine == "lme4" && requireNamespace("lme4", quietly = TRUE)) {
    vc <- tryCatch(lme4::VarCorr(model$fit), error = function(e) NULL)
    if (!is.null(vc)) {
      extra <- sum(vapply(vc, function(z) as.numeric(z[1L, 1L]), numeric(1)))
      return(base + extra)
    }
  }
  base
}

afs_model_converged <- function(model) {
  d <- model$backend_diagnostics %||% list()
  if (!is.null(d$convergence)) return(isTRUE(d$convergence == 0L) || isTRUE(d$convergence))
  if (!is.null(d$converged)) return(isTRUE(d$converged))
  if (model$engine == "lme4") return(is.null(model$fit@optinfo$conv$lme4$messages))
  fit_conv <- afs_fit_field(model$fit, "convergence")
  if (!is.null(fit_conv)) return(isTRUE(fit_conv == 0L))
  if (model$engine == "classical") return(TRUE)
  # Unknown is reported as NA, never as a default TRUE.
  NA
}

afs_model_cv_rmse <- function(model) {
  for (z in list(model$cv, model$backend_diagnostics$cv, model$kriging_cv)) {
    if (!is.null(z)) {
      if (!is.null(z$metrics$rmse)) return(as.numeric(z$metrics$rmse)[1L])
      if (!is.null(z$metrics$RMSE)) return(as.numeric(z$metrics$RMSE)[1L])
      if (!is.null(z$cv_rmse)) return(as.numeric(z$cv_rmse)[1L])
    }
  }
  NA_real_
}

# Moran's I on whitened residuals for native spatial models (marginal
# residuals of a spatial model retain the fitted field by construction and
# would penalize the spatial candidate), conditional residuals otherwise.
# The same rook/kNN weights are built from the shared data for every model.
afs_model_whitened_residuals <- function(model) {
  rows <- model$analysis_rows %||% seq_len(nrow(model$data))
  out <- rep(NA_real_, nrow(model$data))
  V <- NULL; r <- NULL
  if (model$engine == "native_geostat") { V <- afs_fit_field(model$fit, "covariance_matrix"); r <- afs_fit_field(model$fit, "residuals") }
  if (model$engine %in% c("native_ar1xar1", "sommer_profile")) { V <- afs_fit_field(model$fit, "covariance"); r <- afs_fit_field(model$fit, "residuals") }
  if (!is.null(V) && !is.null(r) && nrow(V) == length(r)) {
    ch <- tryCatch(chol(V), error = function(e) NULL)
    if (!is.null(ch)) {
      out[rows] <- as.numeric(forwardsolve(t(ch), r))
      return(out)
    }
  }
  afs_model_residuals(model, "conditional")
}

afs_model_residual_spatial <- function(model) {
  z <- tryCatch(afs_model_whitened_residuals(model), error = function(e) NULL)
  if (is.null(z)) return(NA_real_)
  dat <- as.data.frame(model$data)
  roles <- attr(model$data, "afs_roles", exact = TRUE) %||% list()
  if (!is.null(roles$row) && !is.null(roles$col)) {
    xy <- cbind(as.numeric(dat[[roles$col]]), as.numeric(dat[[roles$row]]))
  } else if (!is.null(roles$x) && !is.null(roles$y)) {
    xy <- cbind(as.numeric(dat[[roles$x]]), as.numeric(dat[[roles$y]]))
  } else return(NA_real_)
  ok <- is.finite(z) & stats::complete.cases(xy)
  if (sum(ok) < 4L) return(NA_real_)
  z <- z[ok]; xy <- xy[ok, , drop = FALSE]
  D <- as.matrix(stats::dist(xy))
  # Rook adjacency scaled to the observed grid steps (spacing need not be 1).
  step <- function(v) { d <- diff(sort(unique(v))); d <- d[d > 0]; if (length(d)) stats::median(d) else NA_real_ }
  sx <- step(xy[, 1L]); sy <- step(xy[, 2L])
  if (is.finite(sx) && is.finite(sy)) {
    dx <- abs(outer(xy[, 1L], xy[, 1L], "-")); dy <- abs(outer(xy[, 2L], xy[, 2L], "-"))
    W <- ((dx <= 1.01 * sx & dy < 1e-9) | (dy <= 1.01 * sy & dx < 1e-9)) * 1
  } else {
    diag(D) <- Inf
    W <- matrix(0, nrow(D), ncol(D))
    for (i in seq_len(nrow(D))) W[i, order(D[i, ])[seq_len(min(4L, nrow(D) - 1L))]] <- 1
    W <- pmax(W, t(W))
  }
  diag(W) <- 0
  rs <- rowSums(W)
  keep <- rs > 0
  if (sum(keep) < 4L) return(NA_real_)
  z <- z[keep]; W <- W[keep, keep, drop = FALSE]; rs <- rowSums(W)
  W <- W / rs
  d <- z - mean(z)
  if (sum(d^2) <= 0) return(NA_real_)
  abs(length(z) / sum(W) * sum(W * outer(d, d)) / sum(d^2))
}

afs_model_name_list <- function(dots) {
  if (length(dots) < 2L) afs_abort("AFS_E_MODEL_COMPARISON", "At least two candidate models are required.")
  ok <- vapply(dots, afs_is_model, logical(1))
  if (!all(ok)) afs_abort("AFS_E_MODEL_COMPARISON", "All candidates supplied to `afs_compare()` must be fitted `afs_model` objects.")
  nm <- names(dots)
  if (is.null(nm)) nm <- rep("", length(dots))
  nm[!nzchar(nm)] <- vapply(which(!nzchar(nm)), function(i) paste0(dots[[i]]$role %||% dots[[i]]$engine, "_", i), character(1))
  names(dots) <- make.unique(nm)
  dots
}

afs_pareto_set <- function(tab, criteria, directions) {
  if (!length(criteria)) return(seq_len(nrow(tab)))
  X <- as.matrix(tab[, criteria, drop = FALSE])
  storage.mode(X) <- "numeric"
  for (j in seq_along(criteria)) if (directions[[criteria[[j]]]] == "max") X[, j] <- -X[, j]
  # Relative tolerance: exact/numerical ties dominate nobody.
  tol <- 1e-10 * pmax(1, apply(abs(X), 2L, max, na.rm = TRUE))
  keep <- rep(TRUE, nrow(X))
  for (i in seq_len(nrow(X))) {
    for (j in seq_len(nrow(X))) {
      if (i == j) next
      if (all(X[j, ] <= X[i, ] + tol) && any(X[j, ] < X[i, ] - tol)) { keep[i] <- FALSE; break }
    }
  }
  which(keep)
}

afs_genetic_term_role <- function(model, term) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "Genetic estimands require an `afs_model`.")
  design <- model$design
  if (is.null(design)) return("unknown")
  roles <- afs_prop(design, "roles") %||% list()
  col <- if (term %in% names(roles)) roles[[term]] else term
  pol <- afs_prop(design, "fixed_random_policy") %||% list()
  if (!is.null(col) && col %in% (pol$fixed_columns %||% character())) return("fixed")
  if (!is.null(col) && col %in% (pol$random_columns %||% character())) return("random")
  "unknown"
}

afs_genetic_column <- function(model, term) {
  roles <- if (is.null(model$design)) list() else afs_prop(model$design, "roles") %||% list()
  col <- if (term %in% names(roles)) roles[[term]] else term
  if (is.null(col) || !col %in% names(model$data)) afs_abort("AFS_E_DESIGN_UNDEFINED", paste0("The requested estimand term `", term, "` is not a declared data/design column."))
  col
}

afs_lme4_random_block <- function(model, term) {
  if (model$engine != "lme4" || !requireNamespace("lme4", quietly=TRUE)) afs_abort("AFS_E_BACKEND_CAPABILITY", "This PEV route requires an installed lme4 backend.")
  fit <- model$fit; cnms <- lme4::getME(fit, "cnms"); groups <- names(cnms)
  if (!term %in% groups) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Random grouping factor `", term, "` is not available in the fitted lme4 object."))
  j <- match(term, groups)
  if (length(cnms[[j]]) != 1L || !identical(cnms[[j]], "(Intercept)")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Full marginal PEV in 0.6.0 is validated for random-intercept grouping terms only.")
  Gp <- lme4::getME(fit, "Gp"); idx <- seq.int(Gp[j]+1L, Gp[j+1L])
  list(index=idx, levels=rownames(lme4::ranef(fit)[[term]]), group_index=j)
}

afs_lme4_pev_full <- function(model, term) {
  blk <- afs_lme4_random_block(model, term); fit <- model$fit
  X <- as.matrix(lme4::getME(fit, "X")); Z <- as.matrix(lme4::getME(fit, "Z"))
  sigma2 <- stats::sigma(fit)^2
  Lambda <- as.matrix(lme4::getME(fit, "Lambda"))
  G <- sigma2 * tcrossprod(Lambda)
  if (any(!is.finite(G)) || nrow(G) != ncol(G)) afs_abort("AFS_E_BACKEND_CAPABILITY", "Could not construct the lme4 random-effect covariance matrix.")
  ev <- eigen((G+t(G))/2, symmetric=TRUE, only.values=TRUE)$values
  # Relative boundary check: an absolute threshold would declare small-unit
  # responses (e.g. t/ha) singular even with a healthy signal/noise ratio.
  if (!is.finite(max(ev)) || max(ev) <= 0 || min(ev) <= 1e-10 * max(ev)) afs_abort("AFS_E_BACKEND_CAPABILITY", "Marginal PEV is undefined at a zero/singular random-effect variance boundary.")
  Rinv <- diag(1/sigma2, nrow(X))
  Ginv <- solve(G)
  C <- rbind(cbind(crossprod(X, Rinv %*% X), crossprod(X, Rinv %*% Z)),
             cbind(crossprod(Z, Rinv %*% X), crossprod(Z, Rinv %*% Z) + Ginv))
  Ci <- tryCatch(solve(C), error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Henderson mixed-model equations were singular: ", conditionMessage(e))))
  q <- ncol(X); P <- Ci[q + blk$index, q + blk$index, drop=FALSE]
  dimnames(P) <- list(blk$levels, blk$levels); P
}

afs_lme4_genetic_variance <- function(model, term) {
  vc <- lme4::VarCorr(model$fit)
  if (!term %in% names(vc)) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("Variance component for `", term, "` is unavailable."))
  as.numeric(vc[[term]][1,1])
}
