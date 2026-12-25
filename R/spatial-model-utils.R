# Internal utilities for release 0.5.0 spatial field models -----------------

afs_lattice_info <- function(data, row = "row", col = "col", require_regular = TRUE) {
  dat <- afs_get_data(data)
  row <- afs_col(dat, row, "row", TRUE)
  col <- afs_col(dat, col, "col", TRUE)
  rr <- dat[[row]]; cc <- dat[[col]]
  if (!is.numeric(rr) || !is.numeric(cc) || any(!is.finite(rr)) || any(!is.finite(cc))) {
    afs_abort("AFS_E_AR1_GRID", "AR1/AR1xAR1 field models require finite numeric row and column coordinates.")
  }
  if (anyDuplicated(paste(rr, cc, sep = "::"))) {
    afs_abort("AFS_E_AR1_GRID", "Observed row/column cells must be unique for lattice correlation models.")
  }
  ur <- sort(unique(rr)); uc <- sort(unique(cc))
  dr <- diff(ur); dc <- diff(uc)
  regular_r <- length(dr) < 2L || max(abs(dr - stats::median(dr))) <= sqrt(.Machine$double.eps) * max(1, abs(stats::median(dr)))
  regular_c <- length(dc) < 2L || max(abs(dc - stats::median(dc))) <= sqrt(.Machine$double.eps) * max(1, abs(stats::median(dc)))
  if (require_regular && (!regular_r || !regular_c)) {
    afs_abort("AFS_E_AR1_GRID", "AR1/AR1xAR1 requires an ordered regular lattice. Use metric continuous-space covariance for irregular spacing.")
  }
  full <- expand.grid(.afs_row = ur, .afs_col = uc, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  key_obs <- paste(rr, cc, sep = "::")
  key_full <- paste(full$.afs_row, full$.afs_col, sep = "::")
  missing <- full[!key_full %in% key_obs, , drop = FALSE]
  list(row = row, col = col, row_values = ur, col_values = uc,
       row_step = if (length(dr)) stats::median(dr) else NA_real_,
       col_step = if (length(dc)) stats::median(dc) else NA_real_,
       regular = regular_r && regular_c, complete = nrow(missing) == 0L,
       missing_cells = missing, key = key_obs)
}

afs_design_guard_spatial <- function(data, design, formula = NULL) {
  afs_assert_design_matches(data, design)
  if (is.null(design)) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", "Spatial field-trial covariance cannot replace undefined experimental design/randomization terms. Supply an `AfsDesign`.")
  }
  if (!is.null(formula)) {
    fvars <- all.vars(afs_as_formula(formula))
    pol <- afs_prop(design, "fixed_random_policy") %||% list()
    must <- unique(c(pol$fixed_columns %||% character(), pol$random_columns %||% character()))
    # Random terms may be represented through an engine-specific random argument,
    # so only warn rather than reject when those variables are absent from fixed formula.
    absent <- setdiff(pol$fixed_columns %||% character(), fvars)
    if (length(absent)) {
      afs_warn("AFS_W_DESIGN_TERM", paste0("Fixed design role(s) absent from the supplied model formula: ", paste(absent, collapse = ", "), "."))
    }
  }
  invisible(TRUE)
}

afs_add_formula_terms <- function(formula, terms) {
  formula <- afs_as_formula(formula)
  terms <- unique(Filter(function(z) is.character(z) && length(z) == 1L && nzchar(z), as.list(terms)))
  if (!length(terms)) return(formula)
  rhs <- paste(c(deparse(formula[[3L]]), unlist(terms)), collapse = " + ")
  stats::as.formula(paste(deparse(formula[[2L]]), "~", rhs), env = environment(formula))
}


afs_add_design_fixed_terms <- function(formula, design, exclude = character()) {
  f <- afs_as_formula(formula)
  if (is.null(design)) return(f)
  pol <- afs_prop(design, "fixed_random_policy") %||% list()
  fixed <- setdiff(unique(pol$fixed_columns %||% character()), exclude)
  present <- all.vars(f)
  afs_add_formula_terms(f, setdiff(fixed, present))
}

afs_rhs_formula_add <- function(formula, terms) {
  terms <- unique(Filter(function(z) is.character(z) && length(z)==1L && nzchar(z), as.list(terms)))
  existing <- character()
  if (!is.null(formula)) {
    if (!inherits(formula, "formula")) formula <- afs_as_formula(formula)
    existing <- attr(stats::terms(formula), "term.labels")
  }
  all_terms <- unique(c(existing, unlist(terms)))
  if (!length(all_terms)) return(NULL)
  stats::as.formula(paste("~", paste(all_terms, collapse=" + ")))
}
afs_random_terms_from_design <- function(design, exclude = character()) {
  if (is.null(design)) return(character())
  pol <- afs_prop(design, "fixed_random_policy") %||% list()
  setdiff(unique(pol$random_columns %||% character()), exclude)
}

afs_lattice_correlation <- function(row, col, rho_row, rho_col) {
  if (!is.numeric(rho_row) || length(rho_row) != 1L || !is.finite(rho_row) || abs(rho_row) >= 1 ||
      !is.numeric(rho_col) || length(rho_col) != 1L || !is.finite(rho_col) || abs(rho_col) >= 1) {
    afs_abort("AFS_E_ARGUMENT", "AR1 correlations must be finite scalars strictly between -1 and 1.")
  }
  rr <- abs(outer(as.numeric(row), as.numeric(row), "-"))
  cc <- abs(outer(as.numeric(col), as.numeric(col), "-"))
  (rho_row ^ rr) * (rho_col ^ cc)
}

# Finite quadratic penalty for numerically inadmissible parameter regions.
# Returning a huge constant (or aborting) inside an optimizer objective breaks
# finite-difference gradients and was the B16 failure mode: BFGS explored
# tanh(par) == 1 in floating point and the whole AR1xAR1 fit aborted.  A
# penalty that grows with the excursion gives the optimizer a slope back
# towards the admissible region instead.
afs_optimizer_penalty <- function(par, base = 1e10) {
  par <- suppressWarnings(as.numeric(par))
  par[!is.finite(par)] <- 1e4
  base + 1e6 * sum(pmin(abs(par), 1e4)^2)
}

afs_gaussian_reml_nll <- function(y, X, R, log_sigma2, log_nugget, REML = TRUE,
                                    extra_cov = list(), log_extra = numeric()) {
  log_pars <- c(log_sigma2, log_nugget, log_extra)
  if (length(log_pars) && (any(!is.finite(log_pars)) || any(abs(log_pars) > 350))) {
    return(afs_optimizer_penalty(log_pars))
  }
  sigma2 <- exp(log_sigma2); nugget <- exp(log_nugget)
  V <- sigma2 * R + nugget * diag(nrow(R))
  if (length(extra_cov)) {
    if (length(extra_cov) != length(log_extra)) return(afs_optimizer_penalty(log_pars))
    for (j in seq_along(extra_cov)) V <- V + exp(log_extra[j]) * extra_cov[[j]]
  }
  V <- V + diag(1e-9, nrow(R))
  ch <- tryCatch(chol(V), error = function(e) NULL)
  if (is.null(ch)) return(afs_optimizer_penalty(log_pars))
  ViX <- backsolve(ch, forwardsolve(t(ch), X))
  Viy <- as.numeric(backsolve(ch, forwardsolve(t(ch), y)))
  XtViX <- crossprod(X, ViX)
  chx <- tryCatch(chol(XtViX), error = function(e) NULL)
  if (is.null(chx)) return(afs_optimizer_penalty(log_pars))
  beta <- tryCatch(solve(XtViX, crossprod(X, Viy)), error = function(e) NULL)
  if (is.null(beta)) return(afs_optimizer_penalty(log_pars))
  e <- y - as.numeric(X %*% beta)
  Vie <- as.numeric(backsolve(ch, forwardsolve(t(ch), e)))
  q <- sum(e * Vie)
  logdetV <- 2 * sum(log(diag(ch)))
  n <- length(y); p <- ncol(X)
  if (REML) {
    logdetX <- 2 * sum(log(diag(chx)))
    .5 * ((n - p) * log(2 * pi) + logdetV + logdetX + q)
  } else {
    .5 * (n * log(2 * pi) + logdetV + q)
  }
}

afs_ar1xar1_native_fit <- function(formula, data, rho_row = NULL, rho_col = NULL,
                                    estimate = "both", nugget = TRUE, REML = TRUE,
                                    random_groups = character(), start = NULL, control = list()) {
  formula <- afs_as_formula(formula)
  mf <- stats::model.frame(formula, data = data, na.action = stats::na.omit)
  rows <- suppressWarnings(as.integer(rownames(mf)))
  if (anyNA(rows)) rows <- match(rownames(mf), rownames(data))
  y <- as.numeric(stats::model.response(mf)); X <- stats::model.matrix(formula, data = mf)
  roles <- attr(data, "afs_roles", exact = TRUE)
  li <- afs_lattice_info(data, roles$row %||% "row", roles$col %||% "col", TRUE)
  r_index <- match(data[[li$row]][rows], li$row_values)
  c_index <- match(data[[li$col]][rows], li$col_values)
  vr <- stats::var(y, na.rm = TRUE); if (!is.finite(vr) || vr <= 0) vr <- 1
  random_groups <- unique(as.character(random_groups %||% character()))
  if (length(random_groups)) {
    bad_groups <- setdiff(random_groups, names(data))
    if (length(bad_groups)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Random design column(s) absent from data: ", paste(bad_groups, collapse=", "), "."))
  }
  extra_cov <- lapply(random_groups, function(g) {
    z <- as.factor(data[[g]][rows])
    if (anyNA(z)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Random design column `", g, "` contains missing values in the analysis rows."))
    outer(as.integer(z), as.integer(z), "==") * 1
  })
  names(extra_cov) <- random_groups
  estimate <- afs_match(estimate, c("both", "row", "col", "none"), "estimate")
  init_rr <- rho_row %||% 0.3; init_cc <- rho_col %||% 0.3
  if (abs(init_rr) >= 1 || abs(init_cc) >= 1) afs_abort("AFS_E_ARGUMENT", "Starting/fixed AR1 correlations must satisfy abs(rho) < 1.")
  free_r <- estimate %in% c("both", "row"); free_c <- estimate %in% c("both", "col")
  # Correlation clamp (B16): tanh(z) saturates at exactly +-1 in floating
  # point for |z| >~ 19, which used to abort the objective.  Estimated
  # correlations are therefore mapped through tanh() of z clamped to
  # atanh(rho_max), and excursions beyond the clamp pay a quadratic penalty
  # so BFGS sees a slope back instead of a flat/aborting region.  rho_max is
  # close enough to 1 that genuinely strong fields (rho = 0.92 in B9) are
  # interior, while the lattice correlation stays numerically admissible.
  rho_max <- control$rho_max %||% 0.999
  if (!is.numeric(rho_max) || length(rho_max) != 1L || !is.finite(rho_max) ||
      rho_max <= 0.9 || rho_max >= 1) {
    afs_abort("AFS_E_ARGUMENT", "`control$rho_max` must be a single correlation bound in (0.9, 1).")
  }
  z_max <- atanh(rho_max)
  # Log-variance clamp, relative to the response scale: variance components
  # may approach zero (boundary) but may not under/overflow exp().
  log_var_lo <- log(max(vr, 1e-12)) - 30
  log_var_hi <- log(max(vr, 1e-12)) + 30
  clamp_z <- function(z) pmin(pmax(z, -z_max), z_max)
  clamp_lv <- function(z) pmin(pmax(z, log_var_lo), log_var_hi)
  unpack <- function(par) {
    k <- 1L
    rr <- if (free_r) tanh(clamp_z(par[k])) else init_rr; if (free_r) k <- k + 1L
    cc <- if (free_c) tanh(clamp_z(par[k])) else init_cc; if (free_c) k <- k + 1L
    ls <- clamp_lv(par[k]); k <- k + 1L
    ln <- if (isTRUE(nugget)) clamp_lv(par[k]) else log(1e-10); if (isTRUE(nugget)) k <- k + 1L
    le <- if (length(extra_cov)) clamp_lv(par[k:(k + length(extra_cov) - 1L)]) else numeric()
    list(rho_row = rr, rho_col = cc, log_sigma2 = ls, log_nugget = ln, log_extra = le)
  }
  # Excursion penalty: zero inside the admissible box, quadratic outside.
  box_penalty <- function(par) {
    k <- 1L; pen <- 0
    if (free_r) { pen <- pen + max(0, abs(par[k]) - z_max)^2; k <- k + 1L }
    if (free_c) { pen <- pen + max(0, abs(par[k]) - z_max)^2; k <- k + 1L }
    lv <- par[k:length(par)]
    pen <- pen + sum(pmax(0, log_var_lo - lv)^2 + pmax(0, lv - log_var_hi)^2)
    1e6 * pen
  }
  make_par <- function(rho_r, rho_c, frac_spatial) {
    pp <- numeric()
    if (free_r) pp <- c(pp, atanh(pmin(pmax(rho_r, -rho_max), rho_max)))
    if (free_c) pp <- c(pp, atanh(pmin(pmax(rho_c, -rho_max), rho_max)))
    pp <- c(pp, log(max(vr * frac_spatial, 1e-8)))
    if (isTRUE(nugget)) pp <- c(pp, log(max(vr * (1 - frac_spatial), 1e-8)))
    if (length(extra_cov)) pp <- c(pp, rep(log(max(vr * .1 / length(extra_cov), 1e-8)), length(extra_cov)))
    pp
  }
  par <- make_par(init_rr, init_cc, .8)
  if (!is.null(start) && is.numeric(start) && length(start) == length(par) && all(is.finite(start))) par <- start
  fn <- function(pp) {
    if (any(!is.finite(pp))) return(afs_optimizer_penalty(pp))
    val <- tryCatch({
      u <- unpack(pp)
      R <- afs_lattice_correlation(r_index, c_index, u$rho_row, u$rho_col)
      afs_gaussian_reml_nll(y, X, R, u$log_sigma2, u$log_nugget, REML = REML, extra_cov = extra_cov, log_extra = u$log_extra)
    }, error = function(e) NA_real_)
    if (!is.finite(val)) return(afs_optimizer_penalty(pp))
    val + box_penalty(pp)
  }
  # Multi-start (B16): a single start at rho = 0.3 is not a defensible
  # optimizer for a surface with boundary optima.  Starts span weak/strong
  # and anisotropic correlations and two variance splits; the best finite
  # objective wins and every start is retained in the fit audit table.
  multistart <- control$multistart %||% TRUE
  afs_assert_flag(multistart, "control$multistart")
  starts <- list(par)
  if (multistart && (free_r || free_c)) {
    cand <- list(c(0, 0, .5), c(.6, .6, .8), c(.9, .3, .8), c(.3, .9, .8),
                 c(.85, .85, .95), c(-.3, -.3, .5), c(.6, .6, .5))
    starts <- c(starts, lapply(cand, function(z) make_par(z[1L], z[2L], z[3L])))
  }
  oc <- control
  oc$multistart <- NULL; oc$rho_max <- NULL
  if (is.null(oc$maxit)) oc$maxit <- 500L
  runs <- lapply(starts, function(pp) {
    tryCatch(stats::optim(pp, fn, method = "BFGS", control = oc, hessian = TRUE),
             error = function(e) NULL)
  })
  objectives <- vapply(runs, function(z) if (is.null(z) || !is.finite(z$value)) Inf else z$value, numeric(1))
  if (!any(is.finite(objectives))) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "AR1xAR1 profile optimization failed from every start.")
  }
  best <- which.min(objectives)
  opt <- runs[[best]]
  start_table <- do.call(rbind, lapply(seq_along(starts), function(i) {
    u0 <- unpack(starts[[i]])
    z <- runs[[i]]
    data.frame(start = i, rho_row_start = u0$rho_row, rho_col_start = u0$rho_col,
               objective = if (is.null(z)) NA_real_ else z$value,
               convergence = if (is.null(z)) NA_integer_ else z$convergence,
               selected = i == best, stringsAsFactors = FALSE)
  }))
  u <- unpack(opt$par)
  R <- afs_lattice_correlation(r_index, c_index, u$rho_row, u$rho_col)
  sigma2 <- exp(u$log_sigma2); nug <- if (isTRUE(nugget)) exp(u$log_nugget) else 0
  V <- sigma2 * R + nug * diag(length(y))
  extra_var <- if (length(extra_cov)) exp(u$log_extra) else numeric()
  if (length(extra_cov)) for (j in seq_along(extra_cov)) V <- V + extra_var[j] * extra_cov[[j]]
  V <- V + diag(1e-9, length(y))
  Vi <- solve(V); XtViX <- crossprod(X, Vi %*% X)
  beta <- solve(XtViX, crossprod(X, Vi %*% y))
  fitted <- as.numeric(X %*% beta); resid <- y - fitted
  # Boundary audit: correlation near |rho| = 1, any variance component
  # effectively zero relative to the response scale, or a parameter resting
  # on the numerical clamp.  All three make Wald-type reading unsafe and must
  # be visible rather than absorbed into a silent point estimate.
  var_floor <- 1e-8 * max(vr, 1e-12)
  total_var <- sigma2 + nug
  boundary_detail <- list(
    rho_row = free_r && abs(u$rho_row) >= .95,
    rho_col = free_c && abs(u$rho_col) >= .95,
    sigma2 = sigma2 <= var_floor || (total_var > 0 && sigma2 / total_var <= 1e-3),
    nugget = isTRUE(nugget) && (nug <= var_floor || (total_var > 0 && nug / total_var <= 1e-3)),
    random = if (length(extra_var)) stats::setNames(extra_var <= var_floor, random_groups) else logical(),
    clamp = box_penalty(opt$par) > 0
  )
  boundary <- isTRUE(boundary_detail$rho_row) || isTRUE(boundary_detail$rho_col) ||
    isTRUE(boundary_detail$sigma2) || isTRUE(boundary_detail$nugget) ||
    any(boundary_detail$random) || isTRUE(boundary_detail$clamp)
  # Hessian-based standard errors on the estimation scale, delta-transformed
  # for correlations (se_rho = (1 - rho^2) * se_z).  Reported as NA with a
  # declared reason when the Hessian is not positive definite or the estimate
  # is on a boundary, where Wald SEs are not meaningful.
  par_names <- c(if (free_r) "rho_row", if (free_c) "rho_col", "log_sigma2",
                 if (isTRUE(nugget)) "log_nugget",
                 if (length(extra_cov)) paste0("log_var_", random_groups))
  se <- rep(NA_real_, length(par_names)); se_note <- "ok"
  cov_par <- tryCatch(solve(opt$hessian), error = function(e) NULL)
  if (is.null(cov_par) || any(!is.finite(diag(cov_par))) || any(diag(cov_par) < 0)) {
    se_note <- "hessian_not_positive_definite"
  } else {
    se <- sqrt(diag(cov_par))
    k <- 1L
    if (free_r) { se[k] <- (1 - u$rho_row^2) * se[k]; k <- k + 1L }
    if (free_c) { se[k] <- (1 - u$rho_col^2) * se[k]; k <- k + 1L }
    if (boundary) se_note <- "boundary_estimate_wald_se_unreliable"
  }
  estimates <- c(if (free_r) u$rho_row, if (free_c) u$rho_col, u$log_sigma2,
                 if (isTRUE(nugget)) u$log_nugget,
                 if (length(extra_cov)) u$log_extra)
  parameter_se <- data.frame(parameter = par_names, estimate = estimates,
                             se = se, note = se_note, stringsAsFactors = FALSE)
  structure(list(
    coefficients = beta, fitted.values = fitted, residuals = resid,
    rho_row = u$rho_row, rho_col = u$rho_col, sigma2 = sigma2, nugget = nug,
    objective = opt$value, convergence = opt$convergence, counts = opt$counts,
    hessian = opt$hessian, parameter_se = parameter_se,
    optimizer = list(multistart = multistart, n_starts = length(starts),
                     starts = start_table, rho_max = rho_max,
                     objective_spread = if (sum(is.finite(objectives)) > 1L)
                       max(objectives[is.finite(objectives)]) - min(objectives) else 0),
    formula = formula, model = mf, X = X, y = y,
    analysis_rows = rows, row_index = r_index, col_index = c_index,
    covariance = V, correlation = R, REML = REML, boundary = boundary,
    boundary_detail = boundary_detail,
    random_groups = random_groups, random_variances = stats::setNames(extra_var, random_groups)
  ), class = "afs_native_ar1xar1")
}

afs_glmm_family <- function(family) {
  if (inherits(family, "family")) return(family)
  if (is.character(family) && length(family) == 1L) {
    fn <- get0(family, envir = asNamespace("stats"), mode = "function", inherits = FALSE)
    if (!is.null(fn)) return(fn())
    if (requireNamespace("glmmTMB", quietly = TRUE)) {
      fn2 <- get0(family, envir = asNamespace("glmmTMB"), mode = "function", inherits = FALSE)
      if (!is.null(fn2)) return(fn2())
    }
  }
  afs_abort("AFS_E_ARGUMENT", "`family` must be a family object or a supported family name.")
}
