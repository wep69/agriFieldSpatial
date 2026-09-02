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

afs_model_loglik <- function(model) {
  if (!is.null(model$logLik) && is.finite(model$logLik)) return(as.numeric(model$logLik))
  tryCatch(as.numeric(stats::logLik(model$fit)), error = function(e) NA_real_)
}

afs_model_df <- function(model) {
  z <- tryCatch(attr(stats::logLik(model$fit), "df"), error = function(e) NA_real_)
  if (!is.finite(z) && !is.null(model$fit$coefficients)) z <- length(model$fit$coefficients)
  as.numeric(z)[1L]
}

afs_model_aic <- function(model) {
  if (!is.null(model$aic) && is.finite(model$aic)) return(as.numeric(model$aic))
  tryCatch(as.numeric(stats::AIC(model$fit)), error = function(e) NA_real_)
}

afs_model_bic <- function(model) {
  if (!is.null(model$bic) && is.finite(model$bic)) return(as.numeric(model$bic))
  tryCatch(as.numeric(stats::BIC(model$fit)), error = function(e) NA_real_)
}

afs_model_aicc <- function(model) {
  aic <- afs_model_aic(model); k <- afs_model_df(model); n <- afs_model_nobs(model)
  if (!all(is.finite(c(aic,k,n))) || n <= k + 1) return(NA_real_)
  aic + (2 * k * (k + 1))/(n - k - 1)
}

afs_model_residual_variance <- function(model) {
  if (!afs_is_model(model)) return(NA_real_)
  if (model$engine == "native_ar1xar1") return(as.numeric(model$spatial_variance %||% NA_real_) + as.numeric(model$nugget %||% 0))
  if (model$engine == "native_geostat") {
    p <- model$spatial_parameters %||% list(); return(as.numeric(p$nugget %||% 0) + as.numeric(p$psill %||% NA_real_))
  }
  z <- tryCatch(stats::sigma(model$fit)^2, error = function(e) NA_real_)
  as.numeric(z)[1L]
}

afs_model_converged <- function(model) {
  d <- model$backend_diagnostics %||% list()
  if (!is.null(d$convergence)) return(isTRUE(d$convergence == 0L) || isTRUE(d$convergence))
  if (!is.null(d$converged)) return(isTRUE(d$converged))
  if (model$engine == "lme4") return(is.null(model$fit@optinfo$conv$lme4$messages))
  TRUE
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

afs_model_residual_spatial <- function(model) {
  z <- tryCatch(afs_moran(model, permutations = 0), error = function(e) NULL)
  if (is.null(z)) return(NA_real_)
  cand <- c("moran_i","I","statistic")
  hit <- intersect(cand, names(z))
  if (!length(hit)) return(NA_real_)
  abs(as.numeric(z[[hit[[1L]]]])[1L])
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
  X <- as.matrix(tab[,criteria,drop=FALSE])
  for (j in seq_along(criteria)) if (directions[[criteria[[j]]]] == "max") X[,j] <- -X[,j]
  keep <- rep(TRUE, nrow(X))
  for (i in seq_len(nrow(X))) {
    for (j in seq_len(nrow(X))) {
      if (i == j) next
      if (all(X[j,] <= X[i,]) && any(X[j,] < X[i,])) { keep[i] <- FALSE; break }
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
  if (min(ev) <= .Machine$double.eps^0.5) afs_abort("AFS_E_BACKEND_CAPABILITY", "Marginal PEV is undefined at a zero/singular random-effect variance boundary.")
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
