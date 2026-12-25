#' Kriging and geostatistical prediction
#'
#' Prediction functions in this release keep treatment/genotype inference
#' separate from interpolation of a residual or latent spatial process. Raw
#' response kriging is blocked by default when experimental structure is
#' declared. Target semantics: `spatial_process` predicts the latent field
#' (nugget filtered out); `residual` predicts a NEW residual observation at
#' the location, including a fresh nugget, so at an observed plot it does
#' not interpolate the observed residual. A `trend` supplied with
#' `type = "ordinary"` is an error, never silently ignored.
#'
#' @param x Canonical `afs_data` or an `afs_model` associated with `model`.
#' @param model A converged, kriging-admissible `afs_vgm_fit`.
#' @param newdata Prediction locations and, for universal kriging, trend covariates.
#' @param type Kriging type: ordinary, simple, or universal.
#' @param target Prediction target: spatial process, residual observation, or raw response.
#' @param trend Optional trend formula for universal/simple kriging.
#' @param beta Known mean/trend coefficients required for simple kriging.
#' @param nmax Maximum number of nearest observations used locally.
#' @param maxdist Maximum Euclidean neighborhood distance.
#' @param allow_response_kriging Allow explicit expert raw-response kriging.
#' @param backend `gstat`, `geoR`, `native`, or `auto`.
#' @param ... Additional backend arguments reserved for compatible extensions.
#' @return An S3 `afs_kriging` object containing predictions and kriging variance.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' v <- afs_variogram(m, n_lags = 8)
#' vf <- afs_variogram_fit(v, family = "exponential", method = "wls", backend = "native")
#' afs_krige(m, vf, newdata = data.frame(row=6.5, col=9.5), backend = "native")
#' \dontrun{afs_krige(d, afs_variogram_fit(afs_variogram(d, variable="yield"), family="spherical"), newdata=data.frame(row=2,col=2))}
#' afs_krige(m, vf, newdata = data.frame(row=c(2.5,5.5), col=c(3.5,8.5)), nmax=20, backend="native")
#' @export
afs_krige <- function(x, model, newdata = NULL,
                      type = c("ordinary", "simple", "universal"),
                      target = c("spatial_process", "residual", "response"),
                      trend = NULL, beta = NULL, nmax = Inf, maxdist = Inf,
                      allow_response_kriging = FALSE, backend = "gstat", ...) {
  type <- afs_match(type, c("ordinary", "simple", "universal"), "type")
  if (identical(type, "ordinary") && !is.null(trend)) {
    afs_abort("AFS_E_ARGUMENT", "`trend` is not used by ordinary kriging; use `type = 'universal'` (estimated trend) or `type = 'simple'` with known `beta`, or drop `trend`.")
  }
  if (identical(type, "ordinary") && !is.null(beta)) {
    afs_abort("AFS_E_ARGUMENT", "`beta` is not used by ordinary kriging; use `type = 'simple'` for a known mean/trend.")
  }
  train <- afs_krige_training(x, model)
  target <- afs_krige_guard_target(train, target, allow_response_kriging)
  if (!train$adjusted && isTRUE(allow_response_kriging)) {
    afs_warn("AFS_W_RAW_SPATIAL_TARGET", "Expert raw-response kriging override is active. Verify that treatment, genotype, block, or management structure is not being absorbed into the spatial surface.")
  }
  if (!is.numeric(nmax) || length(nmax) != 1L || is.na(nmax) || nmax < 1) afs_abort("AFS_E_ARGUMENT", "`nmax` must be a positive integer or `Inf`.")
  if (is.finite(nmax) && nmax != as.integer(nmax)) afs_abort("AFS_E_ARGUMENT", "Finite `nmax` must be integer-valued.")
  if (!is.numeric(maxdist) || length(maxdist) != 1L || is.na(maxdist) || maxdist <= 0) afs_abort("AFS_E_ARGUMENT", "`maxdist` must be positive or `Inf`.")
  nd <- afs_krige_newdata(newdata, train)
  inside <- afs_krige_check_extrapolation(train$coords, nd, warn = TRUE)
  backend <- afs_match(backend, c("gstat", "geoR", "native", "auto"), "backend")
  selected <- backend
  if (backend == "auto") {
    selected <- if (!identical(model$family, "nested") && model$family %in% c("exponential","gaussian","spherical","circular","pentaspherical","matern","stable","wave","hole_effect","cauchy","generalized_cauchy")) "native" else if (requireNamespace("gstat", quietly=TRUE)) "gstat" else "geoR"
  }
  if (selected == "native") pr <- afs_krige_native(train, model, nd, type, trend, beta, nmax, maxdist, target)
  else if (selected == "gstat") pr <- afs_krige_gstat(train, model, nd, type, trend, beta, nmax, maxdist, target)
  else pr <- afs_krige_geoR(train, model, nd, type, trend, beta)
  if (any(pr$variance < -1e-8, na.rm = TRUE)) afs_warn("AFS_W_BOUNDARY_ESTIMATE", "One or more kriging variances are materially negative, indicating an unstable covariance system; inspect the fit and neighborhood.")
  pr$inside_observed_hull <- inside
  routing <- tibble::tibble(step="kriging", requested_backend=backend, selected_backend=selected,
                            type=type, target=target, n_predictions=nrow(nd), nmax=as.numeric(nmax), maxdist=as.numeric(maxdist),
                            raw_response=!train$adjusted)
  afs_kriging_bundle(nd, pr, train, model, type, target, selected, routing,
                     backend_diagnostics=list(extrapolated=sum(!inside), response_override=isTRUE(allow_response_kriging)))
}

#' @rdname afs_krige
#' @param grid Optional explicit prediction grid.
#' @param resolution Grid spacing; scalar or length-two vector.
#' @param mask `field`, `none`, or a logical mask aligned with `grid`.
#' @param extrapolate Permit grid cells outside the convex observed support.
#' @export
afs_krige_surface <- function(x, model, grid = NULL, resolution = NULL, mask = "field",
                              type = "ordinary", target = "spatial_process",
                              extrapolate = FALSE, ...) {
  afs_assert_flag(extrapolate, "extrapolate")
  train <- afs_krige_training(x, model)
  if (is.null(grid)) {
    xy <- train$coords
    if (is.null(resolution)) {
      ux <- sort(unique(xy$.afs_x)); uy <- sort(unique(xy$.afs_y))
      dx <- diff(ux); dy <- diff(uy)
      resolution <- c(if (length(dx)) stats::median(dx[dx > 0]) / 2 else diff(range(xy$.afs_x))/50,
                      if (length(dy)) stats::median(dy[dy > 0]) / 2 else diff(range(xy$.afs_y))/50)
    }
    if (!is.numeric(resolution) || !length(resolution) %in% c(1L,2L) || any(!is.finite(resolution)) || any(resolution <= 0)) afs_abort("AFS_E_ARGUMENT", "`resolution` must be one or two positive finite spacings.")
    if (length(resolution) == 1L) resolution <- rep(resolution, 2L)
    xs <- seq(min(xy$.afs_x), max(xy$.afs_x), by=resolution[[1L]])
    ys <- seq(min(xy$.afs_y), max(xy$.afs_y), by=resolution[[2L]])
    grid <- expand.grid(.afs_x=xs, .afs_y=ys)
  } else {
    grid <- afs_krige_newdata(grid, train)
  }
  inside <- afs_krige_hull_inside(train$coords, grid)
  if (is.character(mask)) {
    mask <- afs_match(mask, c("field","none"), "mask")
    keep <- if (mask == "field" && !extrapolate) inside else rep(TRUE, nrow(grid))
  } else if (is.logical(mask) && length(mask) == nrow(grid) && !anyNA(mask)) keep <- mask else afs_abort("AFS_E_ARGUMENT", "`mask` must be `field`, `none`, or a non-missing logical vector aligned with the grid.")
  grid2 <- grid[keep, , drop=FALSE]
  ans <- afs_krige(x, model, newdata=grid2, type=type, target=target, ...)
  ans$support <- "surface"
  ans$grid <- tibble::as_tibble(grid)
  ans$mask <- keep
  ans$inside_observed_hull <- inside
  ans$object_hash <- afs_hash(list(parent=ans$object_hash, grid=grid, keep=keep))
  ans
}

# Internal rectangular block discretization

afs_block_points <- function(center_x, center_y, width, height, n = 5L) {
  n <- max(2L, as.integer(n))
  # Cell centers of an n x n equal-area discretization (not endpoints,
  # which would overweight block edges with equal weights).
  ox <- ((seq_len(n) - 0.5) / n - 0.5) * width
  oy <- ((seq_len(n) - 0.5) / n - 0.5) * height
  z <- expand.grid(.afs_x=center_x + ox, .afs_y=center_y + oy)
  z
}

#' @rdname afs_krige
#' @param blocks Rectangular block centers with `x/y` (or source coordinates) and `width/height`, an `sf` polygon object, or a list with `newdata` and backend `block` specification.
#' @param discretization Number of points per block axis for the native rectangular-block route, or a backend block specification.
#' @export
afs_krige_block <- function(x, model, blocks, discretization = NULL,
                            type = c("ordinary", "universal"), target = "spatial_process",
                            backend = "gstat", ...) {
  type <- afs_match(type, c("ordinary","universal"), "type")
  train <- afs_krige_training(x, model)
  afs_krige_guard_target(train, target, FALSE)
  backend <- afs_match(backend, c("gstat","native","auto"), "backend")
  if (backend == "auto") backend <- if (is.data.frame(blocks) && all(c("width","height") %in% names(blocks))) "native" else "gstat"
  if (backend == "native") {
    if (type != "ordinary") afs_abort("AFS_E_BACKEND_CAPABILITY", "Native block kriging in release 0.4.0 is validated for ordinary kriging; use `gstat` for universal block kriging.")
    b <- afs_krige_newdata(blocks, train)
    if (!all(c("width","height") %in% names(b))) afs_abort("AFS_E_ARGUMENT", "Native block kriging requires `width` and `height` columns for each block center.")
    if (any(!is.finite(b$width) | b$width <= 0 | !is.finite(b$height) | b$height <= 0)) afs_abort("AFS_E_ARGUMENT", "Block width and height must be positive finite values.")
    ndisc <- if (is.null(discretization)) 5L else as.integer(discretization)
    if (!is.finite(ndisc) || ndisc < 2L) afs_abort("AFS_E_ARGUMENT", "Native `discretization` must be an integer >= 2.")
    p <- model$parameters
    obs <- train$coords
    C <- afs_vgm_covariance(obs, model$family, p$nugget, p$psill, p$range, p$shape, model$anisotropy)
    X <- matrix(1, nrow(obs), 1L)
    out <- lapply(seq_len(nrow(b)), function(i) {
      bp <- afs_block_points(b$.afs_x[i], b$.afs_y[i], b$width[i], b$height[i], ndisc)
      K <- afs_vgm_cross_covariance(obs, bp, model)
      kbar <- colMeans(K)
      dBB <- afs_vgm_cross_distance(bp, bp, model$anisotropy)
      cBB <- mean(p$psill * afs_vgm_corr(dBB, model$family, p$range, p$shape))
      # Latent block mean excludes nugget; a residual-observation block mean
      # carries nugget averaged over the discretization cells.
      if (target %in% c("residual", "response")) cBB <- cBB + p$nugget / nrow(bp)
      A <- rbind(cbind(C, X), c( t(X), 0 ))
      sol <- as.numeric(afs_solve_sym(A, c(kbar, 1)))
      w <- sol[seq_len(nrow(obs))]
      pred <- sum(w * train$values)
      var <- cBB - 2*sum(w*kbar) + as.numeric(crossprod(w, C %*% w))
      if (is.finite(var) && var < 0 && var > -1e-8 * max(1, cBB)) var <- 0
      c(prediction=pred, variance=var, n_used=nrow(obs))
    })
    pr <- as.data.frame(do.call(rbind, out)); pr$std_error <- sqrt(pmax(0,pr$variance))
    if (any(pr$variance < -1e-8, na.rm=TRUE)) afs_warn("AFS_W_BOUNDARY_ESTIMATE", "One or more block-kriging variances are materially negative, indicating an unstable covariance system; values are retained, not clamped to zero.")
    routing <- tibble::tibble(step="block_kriging", requested_backend="native", selected_backend="native", type=type, n_blocks=nrow(b), discretization=ndisc)
    return(afs_kriging_bundle(b, pr, train, model, type, target, "native", routing, support="block"))
  }
  if (!is.null(model$anisotropy) && is.finite(model$anisotropy$ratio %||% NA_real_) && model$anisotropy$ratio > 1) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "gstat block kriging would not preserve the package anisotropy convention for rectangular blocks; use backend='native' for anisotropic block kriging.")
  }
  if (!requireNamespace("gstat", quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Block kriging through `gstat` requires the optional package `gstat`.")
  if (is.list(blocks) && !is.data.frame(blocks) && !inherits(blocks,"sf")) {
    nd <- afs_krige_newdata(blocks$newdata, train); blk <- blocks$block %||% discretization
  } else if (inherits(blocks,"sf")) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "Polygon block kriging should be executed with a locally validated `gstat`/`sf` adapter; the 0.4.0 core does not silently coerce polygon support. Use rectangular block centers or pass `list(newdata=..., block=...)`.")
  } else {
    nd <- afs_krige_newdata(blocks, train)
    if (all(c("width","height") %in% names(nd))) {
      if (length(unique(nd$width)) != 1L || length(unique(nd$height)) != 1L) afs_abort("AFS_E_ARGUMENT", "The gstat rectangular route requires common width/height; use native block discretization for block-specific dimensions.")
      blk <- c(unique(nd$width), unique(nd$height))
    } else blk <- discretization
  }
  if (is.null(blk)) afs_abort("AFS_E_ARGUMENT", "Supply a gstat block-size vector/data.frame through `discretization` or `blocks$block`.")
  td <- as.data.frame(train$source_data); td$.afs_x <- train$coords$.afs_x; td$.afs_y <- train$coords$.afs_y; td$.afs_z <- train$values
  fm <- afs_gstat_formula(type, list(...)$trend %||% NULL)
  gm <- afs_gstat_variogram_model(model)
  pr0 <- tryCatch(gstat::krige(fm, locations=~.afs_x+.afs_y, data=td, newdata=nd, model=gm, block=blk, debug.level=0),
                  error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("gstat block kriging failed: ", conditionMessage(e))))
  zz <- as.data.frame(pr0)
  pr <- tibble::tibble(prediction=zz$var1.pred, variance=zz$var1.var, std_error=sqrt(pmax(0,zz$var1.var)), n_used=NA_integer_)
  routing <- tibble::tibble(step="block_kriging", requested_backend="gstat", selected_backend="gstat", type=type, n_blocks=nrow(nd))
  afs_kriging_bundle(nd, pr, train, model, type, target, "gstat", routing, backend_diagnostics=list(block=blk), support="block")
}


afs_regression_krige_variance <- function(fit_mean, model, nd) {
  if (identical(model$family, "nested") || is.null(model$parameters)) return(NULL)
  v <- model$variogram
  if (is.null(v) || is.null(v$coords) || is.null(v$values)) return(NULL)
  p <- model$parameters
  coords <- as.data.frame(v$coords)
  C <- tryCatch(afs_vgm_covariance(coords, model$family, p$nugget, p$psill, p$range, p$shape, model$anisotropy),
                error=function(e) NULL)
  if (is.null(C)) return(NULL)
  Ci <- tryCatch(solve(C), error=function(e) NULL)
  if (is.null(Ci)) return(NULL)
  X <- stats::model.matrix(fit_mean)
  if (nrow(X) != nrow(C)) {
    # Align by analysis rows of the mean fit when residuals were subset.
    keep <- stats::complete.cases(stats::model.frame(fit_mean))
    if (sum(keep) == nrow(C)) X <- X[keep, , drop=FALSE] else return(NULL)
  }
  X0 <- tryCatch(stats::model.matrix(stats::delete.response(stats::terms(fit_mean)), data=nd,
                                     xlev=fit_mean$xlevels),
                 error=function(e) NULL)
  if (is.null(X0) || !all(colnames(X) %in% colnames(X0))) return(NULL)
  X0 <- X0[, colnames(X), drop=FALSE]
  nd_coords <- tryCatch(afs_krige_newdata(nd, list(source_data=v$source_data, coordinate_system=v$coordinate_system,
                                                   coords=coords)), error=function(e) NULL)
  if (is.null(nd_coords)) return(NULL)
  K <- afs_vgm_cross_covariance(coords, nd_coords, model)  # rows: prediction, cols: obs
  XtX_inv <- tryCatch(solve(crossprod(X)), error=function(e) NULL)
  if (is.null(XtX_inv)) return(NULL)
  H <- XtX_inv %*% t(X)
  c0 <- p$psill
  vapply(seq_len(nrow(nd)), function(i) {
    k <- as.numeric(K[i, ])
    a <- as.numeric(Ci %*% k) + as.numeric(crossprod(H, X0[i, ] - as.numeric(crossprod(X, Ci %*% k))))
    c0 - 2 * sum(a * k) + as.numeric(crossprod(a, C %*% a))
  }, numeric(1))
}

#' Regression kriging
#'
#' @param formula Explicit mean/trend formula.
#' @param data Canonical `afs_data`.
#' @param model Optional residual `afs_vgm_fit`; if omitted a conservative native recommended set is fitted and ranked.
#' @param newdata Prediction data including all mean-model covariates and coordinates.
#' @param residual_model Residual covariance policy; currently `auto` or a family name.
#' @param backend Kriging backend.
#' @param return_components Retain mean and residual prediction components.
#' @param ... Additional arguments passed to `afs_krige()`.
#' @return An `afs_kriging` object with combined prediction components.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' nd <- transform(as.data.frame(d[1:3,]), row=row+0.2, col=col+0.2)
#' afs_regression_krige(yield ~ factor(block) + factor(genotype), d, newdata=nd, backend="native")
#' rk <- afs_regression_krige(yield ~ factor(block) + factor(genotype), d, newdata=nd, residual_model="exponential", backend="native")
#' rk$predictions
#' @export
afs_regression_krige <- function(formula, data, model = NULL, newdata,
                                 residual_model = "auto", backend = "gstat",
                                 return_components = TRUE, ...) {
  dat <- afs_get_data(data)
  afs_assert_flag(return_components, "return_components")
  formula <- afs_as_formula(formula)
  mf <- stats::model.frame(formula, data=dat, na.action=stats::na.exclude)
  fit_mean <- stats::lm(formula, data=dat, na.action=stats::na.exclude)
  mean_model <- afs_model_bundle(fit_mean, dat, design=NULL, formula=formula, engine="classical", role="regression_kriging_mean")
  if (is.null(model)) {
    v <- afs_variogram(mean_model)
    if (identical(residual_model, "auto")) {
      cand <- afs_variogram_candidates(v, target="kriging", backend="native")
      fs <- afs_variogram_fit(v, candidates=cand, method="wls", backend="native")
      rr <- afs_variogram_rank(fs, criteria=c("convergence","cv_rmse","complexity"), selection="pareto")
      chosen <- rr$selected[[1L]]
      model <- fs[[match(chosen, names(fs))]]
    } else {
      model <- afs_variogram_fit(v, family=residual_model, method="wls", backend=if (backend=="gstat") "native" else backend)
    }
  }
  nd <- if (inherits(newdata,"afs_data")) as.data.frame(newdata) else as.data.frame(newdata)
  mean_pred <- tryCatch(as.numeric(stats::predict(fit_mean, newdata=nd)), error=function(e) afs_abort("AFS_E_ARGUMENT", paste0("Mean-model prediction failed; check newdata covariates: ", conditionMessage(e))))
  if (any(!is.finite(mean_pred))) afs_abort("AFS_E_ARGUMENT", "Mean-model prediction produced non-finite values; newdata may contain unseen factor levels or missing covariates.")
  # Residuals have known zero mean under the fitted mean model: simple
  # kriging (beta=0), not ordinary kriging (which re-estimates an intercept
  # and double-counts the mean).
  kr <- afs_krige(mean_model, model, newdata=nd, type="simple", beta=0, target="residual", backend=backend, ...)
  kr$predictions$mean_prediction <- mean_pred
  kr$predictions$spatial_prediction <- kr$predictions$prediction
  kr$predictions$prediction <- mean_pred + kr$predictions$spatial_prediction
  # Exact plug-in prediction variance of mean + spatial process, accounting
  # for OLS mean estimation: pred = a'y, Var = c0 - 2 a'k + a'C a, where
  # a' = k'C^-1 + (x0' - k'C^-1 X)(X'X)^-1 X'. Reporting only the residual
  # kriging variance would omit mean-model uncertainty.
  exact_var <- afs_regression_krige_variance(fit_mean, model, nd)
  if (!is.null(exact_var)) {
    kr$predictions$spatial_variance <- kr$predictions$variance
    kr$predictions$variance <- exact_var
    kr$predictions$std_error <- sqrt(pmax(0, exact_var))
    kr$backend_diagnostics$variance_definition <- "plug-in Var(mean + latent spatial process), OLS mean uncertainty included; covariance parameters held fixed"
  } else {
    afs_warn("AFS_W_KRIGING_VARIANCE_TARGET", "Exact regression-kriging variance is unavailable for this residual model; reported variance is the residual kriging variance only and omits mean-model uncertainty.")
    kr$backend_diagnostics$variance_definition <- "residual kriging variance only (mean uncertainty omitted)"
  }
  kr$type <- "regression"
  kr$target <- "response"
  kr$components <- if (return_components) list(mean_model=fit_mean, residual_model=model) else NULL
  kr$routing_log <- rbind(kr$routing_log, tibble::tibble(step="regression_kriging_combine", requested_backend=backend, selected_backend=kr$backend, type="regression", target="response", n_predictions=nrow(nd), nmax=NA_real_, maxdist=NA_real_, raw_response=FALSE))
  kr$object_hash <- afs_hash(list(parent=kr$object_hash, formula=deparse(formula), mean=mean_pred))
  kr
}
