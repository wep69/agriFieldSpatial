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

afs_gaussian_reml_nll <- function(y, X, R, log_sigma2, log_nugget, REML = TRUE,
                                    extra_cov = list(), log_extra = numeric()) {
  sigma2 <- exp(log_sigma2); nugget <- exp(log_nugget)
  V <- sigma2 * R + nugget * diag(nrow(R))
  if (length(extra_cov)) {
    if (length(extra_cov) != length(log_extra)) return(1e100)
    for (j in seq_along(extra_cov)) V <- V + exp(log_extra[j]) * extra_cov[[j]]
  }
  V <- V + diag(1e-9, nrow(R))
  ch <- tryCatch(chol(V), error = function(e) NULL)
  if (is.null(ch)) return(1e100)
  ViX <- backsolve(ch, forwardsolve(t(ch), X))
  Viy <- as.numeric(backsolve(ch, forwardsolve(t(ch), y)))
  XtViX <- crossprod(X, ViX)
  chx <- tryCatch(chol(XtViX), error = function(e) NULL)
  if (is.null(chx)) return(1e100)
  beta <- tryCatch(solve(XtViX, crossprod(X, Viy)), error = function(e) NULL)
  if (is.null(beta)) return(1e100)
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
  unpack <- function(par) {
    k <- 1L
    rr <- if (free_r) tanh(par[k]) else init_rr; if (free_r) k <- k + 1L
    cc <- if (free_c) tanh(par[k]) else init_cc; if (free_c) k <- k + 1L
    ls <- par[k]; k <- k + 1L
    ln <- if (isTRUE(nugget)) par[k] else log(1e-10); if (isTRUE(nugget)) k <- k + 1L
    le <- if (length(extra_cov)) par[k:(k + length(extra_cov) - 1L)] else numeric()
    list(rho_row = rr, rho_col = cc, log_sigma2 = ls, log_nugget = ln, log_extra = le)
  }
  par <- numeric()
  if (free_r) par <- c(par, atanh(init_rr))
  if (free_c) par <- c(par, atanh(init_cc))
  par <- c(par, log(max(vr * .8, 1e-8)))
  if (isTRUE(nugget)) par <- c(par, log(max(vr * .2, 1e-8)))
  if (length(extra_cov)) par <- c(par, rep(log(max(vr * .1 / length(extra_cov), 1e-8)), length(extra_cov)))
  if (!is.null(start) && is.numeric(start) && length(start) == length(par) && all(is.finite(start))) par <- start
  fn <- function(pp) {
    u <- unpack(pp)
    R <- afs_lattice_correlation(r_index, c_index, u$rho_row, u$rho_col)
    afs_gaussian_reml_nll(y, X, R, u$log_sigma2, u$log_nugget, REML = REML, extra_cov = extra_cov, log_extra = u$log_extra)
  }
  oc <- c(list(maxit = 500L), control)
  opt <- tryCatch(stats::optim(par, fn, method = "BFGS", control = oc, hessian = TRUE),
                  error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("AR1xAR1 profile optimization failed: ", conditionMessage(e))))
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
  boundary <- max(abs(c(u$rho_row, u$rho_col))) >= .95
  structure(list(
    coefficients = beta, fitted.values = fitted, residuals = resid,
    rho_row = u$rho_row, rho_col = u$rho_col, sigma2 = sigma2, nugget = nug,
    objective = opt$value, convergence = opt$convergence, counts = opt$counts,
    hessian = opt$hessian, formula = formula, model = mf, X = X, y = y,
    analysis_rows = rows, row_index = r_index, col_index = c_index,
    covariance = V, correlation = R, REML = REML, boundary = boundary,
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
