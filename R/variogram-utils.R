# Internal variogram utilities ------------------------------------------------

.afs_vgm_family_registry <- function() {
  data.frame(
    family = c(
      "nugget", "exponential", "spherical", "gaussian", "matern", "stable",
      "circular", "pentaspherical", "wave", "hole_effect", "bessel",
      "periodic", "linear", "logarithmic", "power", "spline",
      "cauchy", "generalized_cauchy", "gneiting", "gneiting_matern"
    ),
    short = c(
      "Nug", "Exp", "Sph", "Gau", "Mat", "Ste", "Cir", "Pen", "Wav",
      "Hol", "Bes", "Per", "Lin", "Log", "Pow", "Spl", NA, NA, NA, NA
    ),
    geoR = c(
      NA, "exponential", "spherical", "gaussian", "matern", "powered.exponential",
      "circular", NA, "wave", NA, NA, NA, "linear", NA, "power", NA,
      "cauchy", "gencauchy", "gneiting", "gneiting.matern"
    ),
    tier = c(1,1,1,1,1,1,2,2,3,3,3,3,3,3,3,3,2,2,3,3),
    bounded = c(FALSE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE),
    # cos(2*pi*h/range) is not positive definite in R^2 in general: periodic is
    # registered for screening only, never as a kriging/simulation covariance.
    covariance_valid = c(TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE),
    kriging_admissible = c(TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE),
    simulation_admissible = c(TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,TRUE,TRUE),
    recommended = c(FALSE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE),
    native_fit = c(FALSE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,FALSE,FALSE),
    gstat_fit = c(TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE),
    geoR_fit = c(FALSE,TRUE,TRUE,TRUE,TRUE,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,TRUE),
    shape_parameter = c(FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,TRUE,TRUE,TRUE),
    stringsAsFactors = FALSE
  )
}

afs_vgm_family_row <- function(family) {
  if (is.null(family) || !is.character(family) || length(family) != 1L || is.na(family) || !nzchar(family)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "A non-empty variogram family name is required.")
  }
  key <- tolower(gsub("[- .]", "_", family))
  aliases <- c(
    exp="exponential", sph="spherical", gau="gaussian", mat="matern", ste="stable",
    cir="circular", pen="pentaspherical", wav="wave", hol="hole_effect", bes="bessel",
    per="periodic", lin="linear", log="logarithmic", pow="power", spl="spline",
    nug="nugget", gencauchy="generalized_cauchy", generalizedcauchy="generalized_cauchy",
    holeeffect="hole_effect"
  )
  if (key %in% names(aliases)) key <- unname(aliases[[key]])
  reg <- .afs_vgm_family_registry()
  hit <- which(reg$family == key)
  if (!length(hit)) {
    afs_abort(
      "AFS_E_VARIOGRAM_INVALID",
      paste0("Unknown variogram family `", family, "`. Use `afs_variogram_candidates()` to inspect supported families.")
    )
  }
  reg[hit[[1L]], , drop = FALSE]
}

afs_vgm_supported_backend <- function(row, backend) {
  if (backend == "native") return(isTRUE(row$native_fit[[1L]]))
  if (backend == "gstat") return(isTRUE(row$gstat_fit[[1L]]))
  if (backend == "geoR") return(isTRUE(row$geoR_fit[[1L]]))
  FALSE
}

afs_vgm_choose_backend <- function(family, method, backend = "auto") {
  row <- afs_vgm_family_row(family)
  method <- afs_match(method, c("wls", "ols", "ml", "reml"), "method")
  allowed <- c("auto", "native", "gstat", "geoR", "georob")
  backend <- afs_match(backend, allowed, "backend")
  if (backend == "auto") {
    if (isTRUE(row$native_fit[[1L]])) return("native")
    if (method %in% c("wls", "ols") && isTRUE(row$gstat_fit[[1L]]) && requireNamespace("gstat", quietly = TRUE)) return("gstat")
    if (method %in% c("ml", "reml") && isTRUE(row$geoR_fit[[1L]]) && requireNamespace("geoR", quietly = TRUE)) return("geoR")
    afs_abort(
      "AFS_E_BACKEND_MISSING",
      paste0("No installed/validated backend is available for family `", family, "` with method `", method, "`.")
    )
  }
  if (backend == "native" && !isTRUE(row$native_fit[[1L]])) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("The native 0.3.0 fitter does not support family `", family, "`."))
  }
  if (backend == "gstat") {
    if (!isTRUE(row$gstat_fit[[1L]])) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`gstat` is not registered for family `", family, "`."))
    if (!requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
  }
  if (backend == "geoR") {
    if (!isTRUE(row$geoR_fit[[1L]])) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("`geoR` is not registered for family `", family, "`."))
    if (!requireNamespace("geoR", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `geoR` is not installed.")
  }
  if (backend == "georob") {
    if (!requireNamespace("georob", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `georob` is not installed.")
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The `georob` variogram adapter is registered for sensitivity work but is not an automatic 0.3.0 fitting route. Use `native`, `gstat`, or `geoR`.")
  }
  backend
}

afs_vgm_coordinate_target <- function(x, variable = NULL, model = NULL, coordinates = c("auto", "xy", "rowcol"), require_adjusted = FALSE) {
  coordinates <- afs_match(coordinates, c("auto", "xy", "rowcol"), "coordinates")
  target <- afs_model_target(x, model = model, variable = variable, require_adjusted = require_adjusted)
  dat <- target$data
  roles <- attr(dat, "afs_roles", exact = TRUE)
  if (coordinates == "auto") {
    coordinates <- if (!is.null(roles$x) && !is.null(roles$y)) "xy" else "rowcol"
  }
  coord <- afs_coord_data(dat, coordinates)
  pid <- attr(dat, "afs_plot_id", exact = TRUE)
  ok <- stats::complete.cases(coord) & is.finite(target$values)
  if (sum(ok) < 4L) {
    afs_abort("AFS_E_VARIOGRAM_PAIRS", "At least four plots with complete coordinates and finite target values are required for variography.")
  }
  vals <- target$values[ok]
  if (stats::sd(vals) <= sqrt(.Machine$double.eps)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "An empirical variogram is undefined for a constant target.")
  }
  list(
    data = dat,
    values = as.numeric(vals),
    coords = as.data.frame(coord[ok, , drop = FALSE]),
    plot_id = as.character(dat[[pid]][ok]),
    target = target$label,
    adjusted = target$adjusted,
    model = target$model,
    coordinate_system = coordinates,
    coordinate_units = if (coordinates == "xy") afs_prop(afs_field(dat), "coordinate_units") else "row-column index",
    keep = which(ok)
  )
}

afs_vgm_pair_table <- function(target) {
  xy <- as.matrix(target$coords[, c(".afs_x", ".afs_y"), drop = FALSE])
  n <- nrow(xy)
  cmb <- utils::combn(n, 2L)
  dx <- xy[cmb[2L, ], 1L] - xy[cmb[1L, ], 1L]
  dy <- xy[cmb[2L, ], 2L] - xy[cmb[1L, ], 2L]
  dist <- sqrt(dx^2 + dy^2)
  dz <- target$values[cmb[2L, ]] - target$values[cmb[1L, ]]
  angle <- (atan2(dy, dx) * 180 / pi) %% 180
  data.frame(
    i = cmb[1L, ], j = cmb[2L, ],
    plot_i = target$plot_id[cmb[1L, ]], plot_j = target$plot_id[cmb[2L, ]],
    dx = dx, dy = dy, distance = dist, angle = angle,
    difference = dz, semivariance = 0.5 * dz^2,
    stringsAsFactors = FALSE
  )
}

afs_vgm_auto_lags <- function(pairs, cutoff = NULL, width = NULL, n_lags = NULL) {
  maxd <- max(pairs$distance[is.finite(pairs$distance)], na.rm = TRUE)
  if (!is.finite(maxd) || maxd <= 0) afs_abort("AFS_E_COORDINATE_INVALID", "Spatial coordinates do not provide positive pair distances.")
  if (is.null(cutoff)) cutoff <- 0.5 * maxd
  if (!is.numeric(cutoff) || length(cutoff) != 1L || !is.finite(cutoff) || cutoff <= 0) afs_abort("AFS_E_ARGUMENT", "`cutoff` must be NULL or a positive finite scalar.")
  cutoff <- min(cutoff, maxd)
  # A bin width below the smallest pair distance only creates empty leading
  # bins; floor the automatic width at that distance.
  min_pos <- min(pairs$distance[pairs$distance > 0], na.rm=TRUE)
  if (is.null(width) && is.null(n_lags)) {
    nobs <- max(pairs$i, pairs$j)
    n_lags <- max(6L, min(15L, as.integer(round(sqrt(nobs)))))
  }
  requested_n_lags <- n_lags
  if (!is.null(n_lags)) {
    if (!is.numeric(n_lags) || length(n_lags) != 1L || !is.finite(n_lags) || n_lags < 2 || n_lags != as.integer(n_lags)) afs_abort("AFS_E_ARGUMENT", "`n_lags` must be NULL or an integer >= 2.")
    n_lags <- as.integer(n_lags)
    # An explicit n_lags is honoured exactly (width = cutoff / n_lags), even
    # when that width is below the smallest pair distance and some leading
    # bins are empty; flooring the width silently returned fewer lags.
    if (is.null(width)) width <- cutoff / n_lags
    else if (abs(width * n_lags - cutoff) > 1e-8 * max(1, cutoff)) {
      afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0(
        "Both `width` (", signif(width, 4), ") and `n_lags` (", n_lags,
        ") were supplied but width * n_lags != cutoff (", signif(cutoff, 4),
        "); bins follow `width` and the realised lag count may differ from `n_lags`."))
    }
  }
  if (!is.numeric(width) || length(width) != 1L || !is.finite(width) || width <= 0) afs_abort("AFS_E_ARGUMENT", "`width` must be NULL or a positive finite scalar.")
  if (is.null(n_lags)) n_lags <- max(2L, as.integer(ceiling(cutoff / width)))
  list(cutoff = cutoff, width = width, n_lags = n_lags,
       requested_n_lags = if (is.null(requested_n_lags)) NULL else as.integer(requested_n_lags))
}

afs_vgm_direction_distance <- function(angle, alpha) {
  d <- abs(angle - alpha) %% 180
  pmin(d, 180 - d)
}

afs_vgm_estimate_bin <- function(diff, estimator) {
  n <- length(diff)
  if (!n) return(NA_real_)
  if (estimator == "matheron") return(0.5 * mean(diff^2))
  if (estimator == "cressie") {
    # Cressie-Hawkins: gamma = 0.5 * (mean |diff|^0.5)^4 / (0.457 + ...).
    # The 0.5 factor is essential; without it the estimator is ~2x gamma.
    den <- 0.457 + 0.494 / n + 0.045 / (n^2)
    return(0.5 * (mean(sqrt(abs(diff)))^4) / den)
  }
  if (estimator == "modulus") {
    # Under Gaussian differences E[(mean|diff|)^2] = 4*gamma/pi, hence the
    # pi/4 correction (0.5 would estimate 2*gamma/pi ~ 0.64*gamma).
    return((pi / 4) * mean(abs(diff))^2)
  }
  afs_abort("AFS_E_ARGUMENT", paste0("Unsupported native empirical estimator `", estimator, "`."))
}

afs_vgm_bin_pairs <- function(pairs, lag, estimator, alpha = NULL, tol.hor = 22.5, bandwidth = NULL) {
  work <- pairs[is.finite(pairs$distance) & pairs$distance > 0 & pairs$distance <= lag$cutoff, , drop = FALSE]
  if (!is.null(alpha)) {
    dd <- afs_vgm_direction_distance(work$angle, alpha)
    keep <- dd <= tol.hor
    if (!is.null(bandwidth)) {
      perpendicular <- abs(work$distance * sin(dd * pi / 180))
      keep <- keep & perpendicular <= bandwidth
    }
    work <- work[keep, , drop = FALSE]
  }
  if (!nrow(work)) return(tibble::tibble())
  br <- seq(0, lag$cutoff, by = lag$width)
  if (tail(br, 1L) < lag$cutoff) br <- c(br, lag$cutoff)
  work$lag <- cut(work$distance, breaks = br, include.lowest = FALSE, right = TRUE, labels = FALSE)
  work <- work[!is.na(work$lag), , drop = FALSE]
  if (!nrow(work)) return(tibble::tibble())
  spl <- split(work, work$lag)
  out <- lapply(names(spl), function(k) {
    z <- spl[[k]]
    idx <- as.integer(k)
    data.frame(
      lag = idx,
      distance = mean(z$distance),
      lower = br[idx],
      upper = br[idx + 1L],
      np = nrow(z),
      gamma = afs_vgm_estimate_bin(z$difference, estimator),
      direction = if (is.null(alpha)) NA_real_ else as.numeric(alpha),
      stringsAsFactors = FALSE
    )
  })
  tibble::as_tibble(do.call(rbind, out))
}

afs_vgm_fraction <- function(h, family, range, shape = NULL) {
  dm <- dim(h)
  h <- pmax(as.numeric(h), 0)
  if (!is.null(dm)) dim(h) <- dm
  range <- max(as.numeric(range), sqrt(.Machine$double.eps))
  u <- h / range
  family <- afs_vgm_family_row(family)$family[[1L]]
  if (family == "exponential") return(1 - exp(-u))
  if (family == "gaussian") return(1 - exp(-(u^2)))
  if (family == "spherical") return(ifelse(u < 1, 1.5 * u - 0.5 * u^3, 1))
  if (family == "circular") {
    z <- pmin(u, 1)
    corr <- (2 / pi) * (acos(z) - z * sqrt(pmax(0, 1 - z^2)))
    return(ifelse(u < 1, 1 - corr, 1))
  }
  if (family == "pentaspherical") return(ifelse(u < 1, 1.875 * u - 1.25 * u^3 + 0.375 * u^5, 1))
  if (family == "matern") {
    kappa <- if (is.null(shape)) 0.5 else max(as.numeric(shape), 0.05)
    corr <- rep(1, length(u))
    pos <- u > 0
    if (any(pos)) {
      up <- u[pos]
      corr[pos] <- (2^(1 - kappa) / gamma(kappa)) * (up^kappa) * besselK(up, nu = kappa)
      corr[!is.finite(corr)] <- 0
    }
    return(pmin(pmax(1 - corr, 0), 2))
  }
  if (family == "stable") {
    alpha <- if (is.null(shape)) 1 else min(max(as.numeric(shape), 0.05), 2)
    return(1 - exp(-(u^alpha)))
  }
  if (family == "wave") {
    corr <- rep(1, length(u)); pos <- u > 0; corr[pos] <- sin(u[pos]) / u[pos]
    return(1 - corr)
  }
  if (family == "hole_effect") {
    corr <- exp(-u) * cos(u)
    return(1 - corr)
  }
  if (family == "periodic") return(1 - cos(2 * pi * u))
  if (family == "cauchy") {
    alpha <- if (is.null(shape)) 1 else max(as.numeric(shape), 0.05)
    return(1 - (1 + u^2)^(-alpha))
  }
  if (family == "generalized_cauchy") {
    alpha <- if (is.null(shape)) 1 else max(as.numeric(shape), 0.05)
    return(1 - (1 + u^alpha)^(-1))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("No native covariance fraction is implemented for family `", family, "`."))
}

afs_vgm_gamma <- function(h, family, nugget, psill, range, shape = NULL) {
  dm <- dim(h)
  out <- as.numeric(nugget) + as.numeric(psill) * afs_vgm_fraction(h, family, range, shape)
  out <- as.numeric(out)
  out[as.numeric(h) == 0] <- 0  # gamma(0) = 0 by definition, not the nugget
  if (!is.null(dm)) dim(out) <- dm
  out
}

afs_vgm_corr <- function(h, family, range, shape = NULL) {
  dm <- dim(h)
  out <- as.numeric(1 - afs_vgm_fraction(h, family, range, shape))
  if (!is.null(dm)) dim(out) <- dm
  out
}

afs_vgm_initial <- function(vgm, family) {
  emp <- vgm$empirical
  emp <- emp[is.finite(emp$gamma) & is.finite(emp$distance) & emp$np > 0, , drop = FALSE]
  if (nrow(emp) < 3L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "At least three informative lag bins are required to fit a theoretical variogram.")
  g <- emp$gamma
  nug <- max(0, min(g, na.rm = TRUE) * 0.5)
  sill <- max(stats::quantile(g, 0.8, names = FALSE, na.rm = TRUE), max(g, na.rm = TRUE) * 0.6)
  psill <- max(sill - nug, stats::var(vgm$values, na.rm = TRUE) * 0.1, sqrt(.Machine$double.eps))
  rng <- stats::median(emp$distance[emp$distance > 0], na.rm = TRUE)
  if (!is.finite(rng) || rng <= 0) rng <- max(emp$distance, na.rm = TRUE) / 3
  shape <- if (family == "matern") 0.5 else if (family == "stable") 1 else if (family %in% c("cauchy", "generalized_cauchy")) 1 else NA_real_
  list(nugget = nug, psill = psill, range = rng, shape = shape)
}

afs_vgm_transform_coords <- function(coords, anisotropy = NULL) {
  xy <- as.matrix(coords[, c(".afs_x", ".afs_y"), drop = FALSE])
  if (is.null(anisotropy)) return(xy)
  angle <- as.numeric(anisotropy$angle %||% 0)
  ratio <- as.numeric(anisotropy$ratio %||% 1)
  if (!is.finite(angle) || !is.finite(ratio) || ratio < 1) afs_abort("AFS_E_VARIOGRAM_INVALID", "Anisotropy requires a finite angle and ratio >= 1.")
  th <- angle * pi / 180
  R <- matrix(c(cos(th), sin(th), -sin(th), cos(th)), nrow = 2L, byrow = TRUE)
  z <- xy %*% t(R)
  z[, 2L] <- z[, 2L] * ratio
  z
}

afs_vgm_distance_matrix <- function(coords, anisotropy = NULL) {
  xy <- afs_vgm_transform_coords(coords, anisotropy)
  as.matrix(stats::dist(xy))
}

afs_vgm_covariance <- function(coords, family, nugget, psill, range, shape = NULL, anisotropy = NULL, jitter = 1e-9) {
  D <- afs_vgm_distance_matrix(coords, anisotropy)
  C <- psill * afs_vgm_corr(D, family, range, shape)
  C <- matrix(C, nrow = nrow(D), ncol = ncol(D))
  diag(C) <- diag(C) + nugget + jitter * max(1, nugget + psill)
  C
}

afs_vgm_unpack_theta <- function(theta, family) {
  nugget <- exp(theta[[1L]])
  psill <- exp(theta[[2L]])
  range <- exp(theta[[3L]])
  shape <- NULL
  if (family == "matern") shape <- 0.05 + exp(theta[[4L]])
  if (family == "stable") shape <- 2 / (1 + exp(-theta[[4L]]))
  if (family %in% c("cauchy", "generalized_cauchy")) shape <- 0.05 + exp(theta[[4L]])
  list(nugget = nugget, psill = psill, range = range, shape = shape)
}

afs_vgm_pack_start <- function(start, family) {
  tiny <- sqrt(.Machine$double.eps)
  out <- c(log(max(start$nugget, tiny)), log(max(start$psill, tiny)), log(max(start$range, tiny)))
  if (family == "matern") out <- c(out, log(max(start$shape %||% 0.5, 0.05) - 0.05 + tiny))
  if (family == "stable") {
    a <- min(max(start$shape %||% 1, 0.05), 1.95)
    out <- c(out, qlogis(a / 2))
  }
  if (family %in% c("cauchy", "generalized_cauchy")) out <- c(out, log(max(start$shape %||% 1, 0.05) - 0.05 + tiny))
  out
}

afs_vgm_theta_bounds <- function(bounds, family) {
  npar <- 3L + as.integer(family %in% c("matern", "stable", "cauchy", "generalized_cauchy"))
  lower <- rep(-Inf, npar)
  upper <- rep(Inf, npar)
  names(lower) <- names(upper) <- c("nugget", "psill", "range", if (npar == 4L) "shape")
  if (is.null(bounds)) return(list(lower = lower, upper = upper, supplied = FALSE))
  if (!is.list(bounds) || is.null(names(bounds)) || any(!nzchar(names(bounds)))) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "`bounds` must be NULL or a named list of length-two numeric lower/upper limits.")
  }
  unknown <- setdiff(names(bounds), names(lower))
  if (length(unknown)) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Unknown native variogram bound(s): ", paste(unknown, collapse = ", "), "."))
  for (nm in names(bounds)) {
    b <- bounds[[nm]]
    if (!is.numeric(b) || length(b) != 2L || any(is.na(b)) || b[[1L]] > b[[2L]]) {
      afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Bound `", nm, "` must be numeric c(lower, upper) with lower <= upper."))
    }
    lo <- b[[1L]]; hi <- b[[2L]]
    if (nm %in% c("nugget", "psill", "range")) {
      if (is.finite(hi) && hi <= 0) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Upper bound for `", nm, "` must be positive."))
      lower[[nm]] <- if (!is.finite(lo) || lo <= 0) -Inf else log(lo)
      upper[[nm]] <- if (!is.finite(hi)) Inf else log(hi)
    } else if (family == "stable") {
      if (is.finite(hi) && hi <= 0 || is.finite(lo) && lo >= 2) afs_abort("AFS_E_VARIOGRAM_INVALID", "Stable shape bounds must intersect the open interval (0, 2).")
      lower[[nm]] <- if (!is.finite(lo) || lo <= 0) -Inf else qlogis(min(lo, 2 - 1e-10) / 2)
      upper[[nm]] <- if (!is.finite(hi) || hi >= 2) Inf else qlogis(max(hi, 1e-10) / 2)
    } else {
      # Native Matern/Cauchy shape transform is 0.05 + exp(theta).
      if (is.finite(hi) && hi <= 0.05) afs_abort("AFS_E_VARIOGRAM_INVALID", "Matern/Cauchy shape upper bounds must exceed 0.05 in the native parameterization.")
      lower[[nm]] <- if (!is.finite(lo) || lo <= 0.05) -Inf else log(lo - 0.05)
      upper[[nm]] <- if (!is.finite(hi)) Inf else log(hi - 0.05)
    }
  }
  if (any(lower > upper)) afs_abort("AFS_E_VARIOGRAM_INVALID", "Transformed variogram bounds are internally inconsistent.")
  list(lower = lower, upper = upper, supplied = TRUE)
}

afs_vgm_gaussian_nll <- function(theta, vgm, family, method = "ml", anisotropy = NULL) {
  par <- afs_vgm_unpack_theta(theta, family)
  y <- as.numeric(vgm$values)
  ok <- is.finite(y)
  y <- y[ok]
  coords <- vgm$coords[ok, , drop = FALSE]
  if (length(y) < 4L) return(1e100)
  C <- tryCatch(afs_vgm_covariance(coords, family, par$nugget, par$psill, par$range, par$shape, anisotropy), error = function(e) NULL)
  if (is.null(C)) return(1e100)
  R <- tryCatch(chol(C), error = function(e) NULL)
  if (is.null(R)) return(1e100)
  logdet <- 2 * sum(log(diag(R)))
  Ci_y <- tryCatch(chol2inv(R) %*% y, error = function(e) NULL)
  if (is.null(Ci_y)) return(1e100)
  n <- length(y)
  if (method == "ml") {
    mu_num <- sum(chol2inv(R) %*% y)
    mu_den <- sum(chol2inv(R))
    mu <- if (is.finite(mu_den) && mu_den > 0) mu_num / mu_den else mean(y)
    e <- y - mu
    q <- as.numeric(crossprod(e, chol2inv(R) %*% e))
    return(0.5 * (n * log(2 * pi) + logdet + q))
  }
  X <- matrix(1, n, 1L)
  Ci <- chol2inv(R)
  XtCiX <- as.numeric(crossprod(X, Ci %*% X))
  if (!is.finite(XtCiX) || XtCiX <= 0) return(1e100)
  beta <- as.numeric(crossprod(X, Ci %*% y) / XtCiX)
  e <- y - beta
  q <- as.numeric(crossprod(e, Ci %*% e))
  0.5 * ((n - 1) * log(2 * pi) + logdet + log(XtCiX) + q)
}

afs_vgm_loocv <- function(fit) {
  if (!inherits(fit, "afs_vgm_fit") || !identical(fit$status, "ok")) return(NULL)
  row <- afs_vgm_family_row(fit$family)
  if (!isTRUE(row$covariance_valid[[1L]]) || !isTRUE(row$native_fit[[1L]])) return(NULL)
  vgm <- fit$variogram
  y <- as.numeric(vgm$values)
  ok <- is.finite(y)
  y <- y[ok]
  coords <- vgm$coords[ok, , drop = FALSE]
  n <- length(y)
  if (n < 5L) return(NULL)
  if (n > 1500L) {
    return(list(cv_rmse=NA_real_, cv_mae=NA_real_, bias=NA_real_, std_error=NA_real_,
                coverage=NA_real_, n=n, mode="not computed: n > 1500 (declared cap)"))
  }
  p <- fit$parameters
  C <- tryCatch(afs_vgm_covariance(coords, fit$family, p$nugget, p$psill, p$range, p$shape, fit$anisotropy), error = function(e) NULL)
  if (is.null(C)) return(NULL)
  K <- tryCatch(solve(C), error = function(e) NULL)
  if (is.null(K)) return(NULL)
  # Exact ordinary-kriging leave-one-out (unknown constant mean estimated by
  # GLS), not centering at the arithmetic mean:
  #   e_i = [K (y - mu_gls)]_i / (K_ii - (K1)_i^2 / (1'K1)), var = 1/denom.
  K1 <- rowSums(K)
  denom <- diag(K) - K1^2 / sum(K)
  if (any(!is.finite(denom) | denom <= 0)) return(NULL)
  mu <- sum(K %*% y) / sum(K)
  loo_error <- as.numeric((K %*% (y - mu)) / denom)
  pred <- y - loo_error
  se <- sqrt(1 / denom)
  std <- loo_error / se
  coverage <- mean(abs(loo_error) <= stats::qnorm(0.975) * se)
  list(
    cv_rmse = sqrt(mean(loo_error^2)),
    cv_mae = mean(abs(loo_error)),
    bias = mean(loo_error),
    std_error = stats::sd(std),
    coverage = coverage,
    n = n,
    mode = "native ordinary-kriging LOOCV (plug-in parameters, GLS mean)"
  )
}

afs_vgm_spec <- function(family, estimator = NULL, cutoff = NULL, width = NULL,
                         direction = NULL, tolerance = NULL, nugget_policy = "estimate",
                         anisotropy = NULL, nested_components = NULL, fit_method = NULL,
                         selection_metrics = NULL, backend = "auto", metadata = list()) {
  row <- afs_vgm_family_row(family)
  AfsVariogramSpec(
    family = row$family[[1L]], estimator = estimator, cutoff = cutoff, width = width,
    lag_definition = NULL, direction = direction, tolerance = tolerance,
    nugget_policy = nugget_policy, anisotropy = anisotropy,
    nested_components = nested_components, fit_method = fit_method,
    selection_metrics = selection_metrics,
    kriging_admissibility = list(
      covariance_valid = isTRUE(row$covariance_valid[[1L]]),
      kriging = isTRUE(row$kriging_admissible[[1L]]),
      simulation = isTRUE(row$simulation_admissible[[1L]])
    ),
    backend = backend,
    parameterization = list(
      native = isTRUE(row$native_fit[[1L]]), gstat = row$short[[1L]], geoR = row$geoR[[1L]],
      bounded = isTRUE(row$bounded[[1L]]), shape_parameter = isTRUE(row$shape_parameter[[1L]])
    ),
    metadata = metadata
  )
}
