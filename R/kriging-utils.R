# Internal kriging utilities --------------------------------------------------

afs_is_vgm_fit <- function(x) inherits(x, "afs_vgm_fit")

afs_krige_assert_fit <- function(model, target = "kriging") {
  if (!afs_is_vgm_fit(model)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "`model` must be a fitted `afs_vgm_fit` object.")
  }
  if (!identical(model$status, "ok") || !isTRUE(model$convergence)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "The fitted variogram is not in a converged `ok` state.")
  }
  fam <- model$family
  if (identical(fam, "nested")) {
    adm <- tryCatch(isTRUE(afs_prop(model$spec, "kriging_admissibility")$kriging), error = function(e) FALSE)
  } else {
    row <- afs_vgm_family_row(fam)
    adm <- isTRUE(row$kriging_admissible[[1L]])
  }
  if (!adm) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Variogram family `", fam, "` is not registered as kriging-admissible."))
  }
  invisible(model)
}

afs_krige_training <- function(x, model) {
  afs_krige_assert_fit(model)
  v <- model$variogram
  if (is.null(v) || !inherits(v, "afs_variogram")) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "The fitted variogram does not retain its empirical training target.")
  }
  src <- v$source_data
  if (!is.null(x)) {
    if (afs_is_model(x)) src <- x$data
    else if (inherits(x, "afs_data")) src <- x
    else afs_abort("AFS_E_ARGUMENT", "`x` must be an `afs_data` or `afs_model` object.")
    # The variogram retains its training values; kriging a different data
    # state/model against it would silently predict the old field.
    src_hash <- if (inherits(src, "afs_data")) attr(src, "afs_hash", exact=TRUE) else NULL
    v_hash <- if (inherits(v$source_data, "afs_data")) attr(v$source_data, "afs_hash", exact=TRUE) else NULL
    if (!is.null(src_hash) && !is.null(v_hash) && !identical(src_hash, v_hash)) {
      afs_abort("AFS_E_DESIGN_INCONSISTENT", "The supplied data/model do not match the data the variogram was fitted on (data_hash differs); refit the variogram for this data state.")
    }
    if (afs_is_model(x) && !is.null(v$source_model) &&
        !identical(x$model_hash, v$source_model$model_hash)) {
      afs_abort("AFS_E_DESIGN_INCONSISTENT", "The supplied model is not the model whose residuals the variogram was fitted on; refit the variogram from this model.")
    }
  }
  list(
    values = as.numeric(v$values),
    coords = as.data.frame(v$coords),
    plot_id = as.character(v$plot_id),
    source_data = src,
    source_model = v$source_model,
    adjusted = isTRUE(v$adjusted),
    coordinate_system = v$coordinate_system,
    coordinate_units = v$coordinate_units,
    target = v$target
  )
}

afs_krige_guard_target <- function(train, target, allow_response_kriging) {
  target <- afs_match(target, c("spatial_process", "residual", "response"), "target")
  afs_assert_flag(allow_response_kriging, "allow_response_kriging")
  roles <- if (inherits(train$source_data, "afs_data")) attr(train$source_data, "afs_roles", exact = TRUE) else list()
  experimental <- any(!vapply(roles[c("block", "replicate", "treatment", "genotype", "subplot")], is.null, logical(1)))
  if (target == "response" && train$adjusted) {
    afs_abort("AFS_E_KRIGING_TARGET", "A residual variogram cannot reconstruct the full response by point kriging alone. Use `afs_regression_krige()` or another joint mean + spatial workflow.")
  }
  if (!train$adjusted && experimental && !allow_response_kriging) {
    afs_abort(
      "AFS_E_KRIGING_TARGET",
      "Raw-response kriging is disabled by default because the field contains declared experimental structure. Krige a residual/latent target, or set `allow_response_kriging = TRUE` with an explicit scientific justification."
    )
  }
  target
}


afs_krige_training_data <- function(train) {
  dat <- train$source_data
  if (!is.data.frame(dat)) return(data.frame(.afs_index = seq_along(train$values)))
  dat <- as.data.frame(dat)
  if (nrow(dat) == length(train$values)) return(dat)
  pid_col <- if (inherits(train$source_data, "afs_data")) attr(train$source_data, "afs_plot_id", exact = TRUE) else NULL
  if (!is.null(pid_col) && pid_col %in% names(dat)) {
    idx <- match(train$plot_id, as.character(dat[[pid_col]]))
    if (!anyNA(idx)) return(dat[idx, , drop = FALSE])
  }
  afs_abort("AFS_E_DESIGN_INCONSISTENT", "The retained variogram target cannot be aligned back to source-data covariates by plot ID.")
}

afs_krige_coord_names <- function(train) {
  dat <- train$source_data
  roles <- if (inherits(dat, "afs_data")) attr(dat, "afs_roles", exact = TRUE) else list()
  if (identical(train$coordinate_system, "xy")) {
    c(x = roles$x %||% ".afs_x", y = roles$y %||% ".afs_y")
  } else {
    c(x = roles$col %||% ".afs_x", y = roles$row %||% ".afs_y")
  }
}

afs_krige_newdata <- function(newdata, train) {
  if (is.null(newdata)) {
    out <- data.frame(.afs_x = train$coords$.afs_x, .afs_y = train$coords$.afs_y)
    if (is.data.frame(train$source_data) && nrow(train$source_data) == nrow(out)) {
      extra <- as.data.frame(train$source_data)
      for (nm in setdiff(names(extra), names(out))) out[[nm]] <- extra[[nm]]
    }
    return(out)
  }
  if (inherits(newdata, "afs_data")) nd <- as.data.frame(newdata) else if (is.data.frame(newdata)) nd <- as.data.frame(newdata) else {
    afs_abort("AFS_E_ARGUMENT", "`newdata` must be NULL, a data.frame/tibble, or `afs_data`.")
  }
  nm <- afs_krige_coord_names(train)
  if (all(c(".afs_x", ".afs_y") %in% names(nd))) {
    xx <- nd$.afs_x; yy <- nd$.afs_y
  } else if (all(unname(nm) %in% names(nd))) {
    xx <- nd[[unname(nm[["x"]])]]; yy <- nd[[unname(nm[["y"]])]]
  } else if (all(c("x", "y") %in% names(nd))) {
    xx <- nd$x; yy <- nd$y
  } else {
    afs_abort("AFS_E_COORDINATE_INVALID", paste0("Prediction data must contain `.afs_x/.afs_y`, `x/y`, or the source coordinate columns `", paste(unname(nm), collapse = "` and `"), "`."))
  }
  if (!is.numeric(xx) || !is.numeric(yy) || length(xx) != length(yy) || any(!is.finite(xx) | !is.finite(yy))) {
    afs_abort("AFS_E_COORDINATE_INVALID", "Prediction coordinates must be finite numeric pairs.")
  }
  nd$.afs_x <- as.numeric(xx)
  nd$.afs_y <- as.numeric(yy)
  nd
}

afs_point_in_polygon <- function(x, y, poly) {
  if (nrow(poly) < 3L) return(rep(FALSE, length(x)))
  # Boundary points (hull corners/edges) are inside the observed support.
  on_boundary <- rep(FALSE, length(x))
  np <- nrow(poly)
  scale <- max(1, max(abs(poly)))
  for (i in seq_len(np)) {
    j <- if (i == np) 1L else i + 1L
    ax <- poly[i,1]; ay <- poly[i,2]; bx <- poly[j,1]; by <- poly[j,2]
    cross <- (x-ax)*(by-ay) - (y-ay)*(bx-ax)
    dot <- (x-ax)*(x-bx) + (y-ay)*(y-by)
    on_boundary <- on_boundary | (abs(cross) <= 1e-10 * scale^2 & dot <= 1e-10 * scale^2)
  }
  px <- poly[,1]; py <- poly[,2]
  j <- length(px)
  inside <- rep(FALSE, length(x))
  for (i in seq_along(px)) {
    hit <- ((py[i] > y) != (py[j] > y)) &
      (x < (px[j] - px[i]) * (y - py[i]) / ((py[j] - py[i]) + 1e-15) + px[i])
    inside <- xor(inside, hit)
    j <- i
  }
  inside | on_boundary
}

afs_krige_hull_inside <- function(train_coords, new_coords) {
  xy <- as.matrix(train_coords[, c(".afs_x", ".afs_y"), drop = FALSE])
  if (nrow(unique(xy)) < 3L) return(rep(TRUE, nrow(new_coords)))
  h <- grDevices::chull(xy[,1], xy[,2])
  poly <- xy[c(h, h[1L]), , drop = FALSE]
  afs_point_in_polygon(new_coords$.afs_x, new_coords$.afs_y, poly)
}

afs_krige_check_extrapolation <- function(train_coords, new_coords, warn = TRUE) {
  inside <- afs_krige_hull_inside(train_coords, new_coords)
  if (warn && any(!inside)) {
    afs_warn("AFS_W_EXTRAPOLATION", paste0(sum(!inside), " prediction location(s) fall outside the convex support of the observed field. Kriging uncertainty may be materially larger there."))
  }
  inside
}

afs_vgm_cross_distance <- function(a, b, anisotropy = NULL) {
  aa <- afs_vgm_transform_coords(as.data.frame(a), anisotropy)
  bb <- afs_vgm_transform_coords(as.data.frame(b), anisotropy)
  dx <- outer(bb[,1], aa[,1], "-")
  dy <- outer(bb[,2], aa[,2], "-")
  sqrt(dx^2 + dy^2)
}

afs_vgm_cross_covariance <- function(obs, pred, model) {
  p <- model$parameters
  d <- afs_vgm_cross_distance(obs, pred, model$anisotropy)
  p$psill * afs_vgm_corr(d, model$family, p$range, p$shape)
}

afs_solve_sym <- function(A, b) {
  z <- tryCatch(chol(A), error = function(e) NULL)
  if (!is.null(z)) return(backsolve(z, forwardsolve(t(z), b)))
  tryCatch(qr.solve(A, b), error = function(e) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("The kriging covariance system is numerically singular: ", conditionMessage(e))))
}

afs_krige_terms <- function(trend, data) {
  if (is.null(trend)) return(NULL)
  if (!inherits(trend, "formula")) trend <- afs_as_formula(trend, "trend")
  tt <- stats::terms(trend, data = data)
  if (attr(tt, "response") == 1L) tt <- stats::delete.response(tt)
  tt
}

afs_krige_design_matrices <- function(type, trend, train_data, newdata) {
  if (type == "ordinary") {
    return(list(X = matrix(1, nrow(train_data), 1L, dimnames = list(NULL, "(Intercept)")),
                X0 = matrix(1, nrow(newdata), 1L, dimnames = list(NULL, "(Intercept)")), terms = NULL))
  }
  if (type == "simple" && is.null(trend)) {
    return(list(X = matrix(1, nrow(train_data), 1L, dimnames = list(NULL, "(Intercept)")),
                X0 = matrix(1, nrow(newdata), 1L, dimnames = list(NULL, "(Intercept)")), terms = NULL))
  }
  if (is.null(trend)) afs_abort("AFS_E_ARGUMENT", "Universal kriging requires an explicit `trend` formula.")
  tt <- afs_krige_terms(trend, train_data)
  X <- tryCatch(stats::model.matrix(tt, data = train_data), error = function(e) afs_abort("AFS_E_ARGUMENT", paste0("Could not build training trend matrix: ", conditionMessage(e))))
  X0 <- tryCatch(stats::model.matrix(tt, data = newdata), error = function(e) afs_abort("AFS_E_ARGUMENT", paste0("Prediction data do not provide all trend covariates: ", conditionMessage(e))))
  miss <- setdiff(colnames(X), colnames(X0))
  if (length(miss)) afs_abort("AFS_E_ARGUMENT", paste0("Prediction trend matrix is missing column(s): ", paste(miss, collapse = ", "), "."))
  X0 <- X0[, colnames(X), drop = FALSE]
  list(X = X, X0 = X0, terms = tt)
}

afs_krige_native_one <- function(z, obs_coords, new_coord, model, type, X, x0, beta = NULL,
                                 nmax = Inf, maxdist = Inf, target = "spatial_process") {
  # Neighborhood selection in the anisotropy-transformed metric, matching
  # the covariance distance (not raw Euclidean).
  oc_t <- afs_vgm_transform_coords(obs_coords, model$anisotropy)
  nc_t <- afs_vgm_transform_coords(new_coord, model$anisotropy)
  d0 <- sqrt((oc_t[,1] - nc_t[1,1])^2 + (oc_t[,2] - nc_t[1,2])^2)
  keep <- is.finite(d0) & d0 <= maxdist
  idx <- which(keep)
  if (is.finite(nmax) && length(idx) > nmax) idx <- idx[order(d0[idx])[seq_len(as.integer(nmax))]]
  min_needed <- if (type == "universal") ncol(X) + 1L else 2L
  if (length(idx) < min_needed) return(list(prediction = NA_real_, variance = NA_real_, n_used = length(idx), weights = numeric()))
  oc <- obs_coords[idx, , drop = FALSE]
  zz <- z[idx]
  XX <- X[idx, , drop = FALSE]
  p <- model$parameters
  C <- afs_vgm_covariance(oc, model$family, p$nugget, p$psill, p$range, p$shape, model$anisotropy)
  k <- as.numeric(afs_vgm_cross_covariance(oc, new_coord, model))
  c0 <- p$psill + if (target %in% c("residual", "response")) p$nugget else 0

  if (type == "simple") {
    if (is.null(beta)) afs_abort("AFS_E_ARGUMENT", "Simple kriging requires known `beta` (a scalar mean or a coefficient vector matching the trend matrix).")
    bb <- as.numeric(beta)
    if (length(bb) != ncol(XX)) afs_abort("AFS_E_ARGUMENT", paste0("`beta` must have length ", ncol(XX), " for the simple-kriging trend specification."))
    w <- as.numeric(afs_solve_sym(C, k))
    pred <- as.numeric(x0 %*% bb + sum(w * (zz - as.numeric(XX %*% bb))))
    var <- c0 - sum(k * w)
  } else {
    A <- rbind(cbind(C, XX), cbind(t(XX), matrix(0, ncol(XX), ncol(XX))))
    rhs <- c(k, as.numeric(x0))
    sol <- as.numeric(afs_solve_sym(A, rhs))
    w <- sol[seq_along(idx)]
    pred <- sum(w * zz)
    var <- c0 - 2 * sum(w * k) + as.numeric(crossprod(w, C %*% w))
  }
  if (is.finite(var) && var < 0 && var > -1e-8 * max(1, c0)) var <- 0
  list(prediction = pred, variance = var, n_used = length(idx), weights = w, index = idx)
}

afs_krige_native <- function(train, model, newdata, type, trend, beta, nmax, maxdist, target) {
  if (identical(model$family, "nested")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Native kriging in release 0.4.0 supports one structured covariance family. Use `backend = 'gstat'` for fitted nested models.")
  td <- afs_krige_training_data(train)
  dm <- afs_krige_design_matrices(type, trend, td, newdata)
  ans <- lapply(seq_len(nrow(newdata)), function(i) {
    afs_krige_native_one(train$values, train$coords, newdata[i, c(".afs_x", ".afs_y"), drop = FALSE], model, type,
                         dm$X, dm$X0[i, , drop = FALSE], beta, nmax, maxdist, target)
  })
  tibble::tibble(
    prediction = vapply(ans, `[[`, numeric(1), "prediction"),
    variance = vapply(ans, `[[`, numeric(1), "variance"),
    std_error = sqrt(pmax(0, vapply(ans, `[[`, numeric(1), "variance"))),
    n_used = vapply(ans, `[[`, numeric(1), "n_used")
  )
}

afs_gstat_variogram_model <- function(model) {
  if (!requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  if (identical(model$backend, "gstat") && inherits(model$backend_object, "variogramModel")) return(model$backend_object)
  if (identical(model$family, "nested")) {
    if (identical(model$backend, "gstat") && !is.null(model$backend_object)) return(model$backend_object)
    afs_abort("AFS_E_BACKEND_CAPABILITY", "A nested model must be fitted through `gstat` before kriging.")
  }
  row <- afs_vgm_family_row(model$family)
  short <- row$short[[1L]]
  if (is.na(short) || !nzchar(short)) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`gstat` has no registered parameterization for `", model$family, "`."))
  p <- model$parameters
  kappa <- if (is.finite(p$shape %||% NA_real_)) p$shape else 0.5
  gstat::vgm(psill = p$psill, model = short, range = p$range, nugget = p$nugget, kappa = kappa)
}

afs_gstat_formula <- function(type, trend) {
  if (type %in% c("ordinary", "simple")) return(stats::as.formula(".afs_z ~ 1"))
  if (is.null(trend)) afs_abort("AFS_E_ARGUMENT", "Universal kriging requires an explicit `trend` formula.")
  tt <- if (inherits(trend, "formula")) trend else afs_as_formula(trend, "trend")
  rhs <- if (attr(stats::terms(tt), "response") == 1L) paste(deparse(tt[[3L]]), collapse = "") else paste(deparse(tt[[2L]]), collapse = "")
  stats::as.formula(paste0(".afs_z ~ ", rhs))
}

afs_krige_gstat <- function(train, model, newdata, type, trend, beta, nmax, maxdist, target = "spatial_process") {
  if (!requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  td <- afs_krige_training_data(train)
  # Anisotropy: rotate/scale coordinates into the package convention before
  # calling gstat with an isotropic model. Passing an untransformed model
  # would silently drop anisotropy (gstat's anis angle convention also
  # differs from the package angle-from-x-axis convention).
  tr_xy <- afs_vgm_transform_coords(train$coords, model$anisotropy)
  nd <- as.data.frame(newdata)
  nd_xy <- afs_vgm_transform_coords(nd, model$anisotropy)
  td$.afs_x <- tr_xy[,1]; td$.afs_y <- tr_xy[,2]; td$.afs_z <- train$values
  nd$.afs_x <- nd_xy[,1]; nd$.afs_y <- nd_xy[,2]
  if (identical(target, "spatial_process") && is.finite(model$parameters$nugget %||% NA_real_) && model$parameters$nugget > 0) {
    afs_warn("AFS_W_KRIGING_VARIANCE_TARGET", "gstat prediction variance includes nugget-scale variation and is not the filtered latent-process variance; use backend='native' for the spatial_process target variance.")
  }
  fm <- afs_gstat_formula(type, trend)
  gm <- afs_gstat_variogram_model(model)
  args <- list(formula = fm, locations = ~ .afs_x + .afs_y, data = td, newdata = nd, model = gm,
               nmax = nmax, maxdist = maxdist, debug.level = 0)
  if (type == "simple") {
    if (is.null(beta)) afs_abort("AFS_E_ARGUMENT", "Simple kriging requires known `beta`.")
    args$beta <- beta
  }
  pr <- tryCatch(do.call(gstat::krige, args), error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("gstat kriging failed: ", conditionMessage(e))))
  out <- as.data.frame(pr)
  pred <- if ("var1.pred" %in% names(out)) out$var1.pred else out[[grep("\\.pred$", names(out), value = TRUE)[1L]]]
  vv <- if ("var1.var" %in% names(out)) out$var1.var else out[[grep("\\.var$", names(out), value = TRUE)[1L]]]
  tibble::tibble(prediction = as.numeric(pred), variance = as.numeric(vv), std_error = sqrt(pmax(0, as.numeric(vv))), n_used = NA_integer_)
}

afs_geoR_cov_model <- function(family) {
  row <- afs_vgm_family_row(family)
  z <- row$geoR[[1L]]
  if (is.na(z) || !nzchar(z)) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`geoR` has no registered parameterization for `", family, "`."))
  z
}

afs_krige_geoR <- function(train, model, newdata, type, trend, beta) {
  if (!requireNamespace("geoR", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `geoR` is not installed.")
  if (identical(model$family, "nested")) afs_abort("AFS_E_BACKEND_CAPABILITY", "The geoR adapter does not accept the package nested-model object in release 0.4.0.")
  p <- model$parameters
  cov_model <- afs_geoR_cov_model(model$family)
  td <- afs_krige_training_data(train)
  geod <- list(coords = as.matrix(train$coords), data = train$values)
  class(geod) <- "geodata"
  if (type == "universal") {
    dm <- afs_krige_design_matrices("universal", trend, td, newdata)
    trd <- structure(dm$X, class = c("trend.spatial", class(dm$X)))
    trl <- structure(dm$X0, class = c("trend.spatial", class(dm$X0)))
  } else {
    trd <- trl <- "cte"
  }
  an <- NULL
  if (!is.null(model$anisotropy)) an <- c(model$anisotropy$angle * pi / 180, model$anisotropy$ratio)
  kc <- geoR::krige.control(
    type.krige = if (type == "simple") "sk" else "ok",
    trend.d = trd, trend.l = trl,
    beta = if (type == "simple") beta else NULL,
    cov.model = cov_model, cov.pars = c(p$psill, p$range),
    kappa = if (is.finite(p$shape %||% NA_real_)) p$shape else 0.5,
    nugget = p$nugget, aniso.pars = an
  )
  pr <- tryCatch(geoR::krige.conv(geod, locations = as.matrix(newdata[, c(".afs_x", ".afs_y")]), krige = kc,
                                  output = geoR::output.control(messages = FALSE)),
                 error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("geoR kriging failed: ", conditionMessage(e))))
  tibble::tibble(prediction = as.numeric(pr$predict), variance = as.numeric(pr$krige.var),
                 std_error = sqrt(pmax(0, as.numeric(pr$krige.var))), n_used = NA_integer_)
}

afs_kriging_bundle <- function(prediction_data, predictions, train, model, type, target, backend,
                               routing_log, backend_diagnostics = list(), components = NULL, support = "point") {
  out <- cbind(as.data.frame(prediction_data), as.data.frame(predictions))
  structure(
    list(
      predictions = tibble::as_tibble(out),
      training_target = train$target,
      adjusted = train$adjusted,
      model = model,
      type = type,
      target = target,
      backend = backend,
      support = support,
      coordinate_system = train$coordinate_system,
      coordinate_units = train$coordinate_units,
      components = components,
      routing_log = routing_log,
      backend_diagnostics = backend_diagnostics,
      object_hash = afs_hash(list(model = model$object_hash, prediction_data = prediction_data, type = type, target = target, backend = backend, support = support))
    ),
    class = "afs_kriging"
  )
}
