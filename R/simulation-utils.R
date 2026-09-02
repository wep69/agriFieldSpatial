# Internal simulation/design-decision utilities --------------------------------

afs_assert_positive_integer <- function(x, arg) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || x < 1 || x != as.integer(x)) {
    afs_abort("AFS_E_REPLICATION", paste0("`", arg, "` must be a positive integer."))
  }
  as.integer(x)
}

afs_sim_seed_stream <- function(n, seed = NULL) {
  n <- afs_assert_positive_integer(n, "n")
  if (is.null(seed)) seed <- 260901L
  if (!is.numeric(seed) || length(seed) != 1L || is.na(seed) || seed < 0 || seed != as.integer(seed)) {
    afs_abort("AFS_E_ARGUMENT", "`seed` must be NULL or a non-negative integer.")
  }
  # A deterministic stream independent of the ambient RNG state. The modulus
  # keeps values in the integer range accepted by set.seed().
  m <- 2147483647
  z <- (as.double(seed) + 104729 * seq_len(n) + 1009 * seq_len(n)^2) %% m
  as.integer(pmax(1, z))
}

afs_design_support_data <- function(design) {
  if (!afs_is_s7(design, AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED", "A valid `AfsDesign` is required.")
  dat <- afs_prop(design, "metadata")$support_data
  if (is.null(dat) || !is.data.frame(dat) || !nrow(dat)) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", "The design does not retain plot-level support data required for simulation.")
  }
  as.data.frame(dat, stringsAsFactors = FALSE)
}

afs_design_field <- function(design) {
  md <- afs_prop(design, "metadata") %||% list()
  if (!is.null(md$field) && afs_is_s7(md$field, AfsField)) return(md$field)
  dat <- afs_design_support_data(design)
  roles <- afs_prop(design, "roles") %||% list()
  rr <- if (!is.null(roles$row) && roles$row %in% names(dat)) dat[[roles$row]] else NULL
  cc <- if (!is.null(roles$col) && roles$col %in% names(dat)) dat[[roles$col]] else NULL
  xx <- if (!is.null(roles$x) && roles$x %in% names(dat)) dat[[roles$x]] else NULL
  yy <- if (!is.null(roles$y) && roles$y %in% names(dat)) dat[[roles$y]] else NULL
  if (is.null(rr) && is.null(xx)) {
    afs_abort("AFS_E_COORDINATE_INVALID", "The design does not retain row/column or x/y coordinates required for spatial simulation.")
  }
  grid <- data.frame(
    plot_id = as.character(afs_prop(design, "plot_id")),
    row = if (is.null(rr)) NA_real_ else as.numeric(rr),
    col = if (is.null(cc)) NA_real_ else as.numeric(cc),
    x = if (is.null(xx)) NA_real_ else as.numeric(xx),
    y = if (is.null(yy)) NA_real_ else as.numeric(yy),
    stringsAsFactors = FALSE
  )
  AfsField(
    field_id = paste0("field-", substr(afs_hash(grid), 1, 12)),
    row = rr, col = cc, x = xx, y = yy,
    plot_width = NULL, plot_length = NULL,
    coordinate_units = NULL, orientation = NULL, crs = NULL,
    missing_cells = afs_empty_df(),
    metadata = list(plot_id = grid$plot_id, grid = grid, generated_from_design = TRUE)
  )
}

afs_field_grid <- function(field) {
  field <- afs_field(field)
  md <- afs_prop(field, "metadata") %||% list()
  if (!is.null(md$grid) && is.data.frame(md$grid)) {
    g <- as.data.frame(md$grid, stringsAsFactors = FALSE)
  } else {
    n <- max(length(afs_prop(field, "row") %||% numeric()), length(afs_prop(field, "x") %||% numeric()))
    if (!n) afs_abort("AFS_E_COORDINATE_INVALID", "The field does not contain plot geometry.")
    g <- data.frame(
      plot_id = as.character(md$plot_id %||% seq_len(n)),
      row = afs_prop(field, "row") %||% rep(NA_real_, n),
      col = afs_prop(field, "col") %||% rep(NA_real_, n),
      x = afs_prop(field, "x") %||% rep(NA_real_, n),
      y = afs_prop(field, "y") %||% rep(NA_real_, n),
      stringsAsFactors = FALSE
    )
  }
  if (!"plot_id" %in% names(g)) g$plot_id <- as.character(seq_len(nrow(g)))
  g
}

afs_field_coords <- function(field) {
  field <- afs_field(field)
  g <- afs_field_grid(field)
  use_xy <- all(c("x", "y") %in% names(g)) && any(is.finite(g$x) & is.finite(g$y))
  if (use_xy) {
    out <- data.frame(.afs_x = as.numeric(g$x), .afs_y = as.numeric(g$y))
    system <- "xy"
  } else if (all(c("row", "col") %in% names(g)) && any(is.finite(g$row) & is.finite(g$col))) {
    out <- data.frame(.afs_x = as.numeric(g$col), .afs_y = as.numeric(g$row))
    system <- "rowcol"
  } else {
    afs_abort("AFS_E_COORDINATE_INVALID", "Spatial simulation requires complete metric x/y or row/column plot coordinates.")
  }
  if (any(!stats::complete.cases(out))) {
    afs_abort("AFS_E_COORDINATE_INVALID", "Release 1.0.0 native spatial simulation requires a coordinate pair for every candidate plot.")
  }
  list(coords = out, grid = g, system = system)
}

afs_rmvnorm_cov <- function(C, n = 1L, seed = NULL, tol = 1e-9) {
  C <- as.matrix(C)
  if (!is.numeric(C) || nrow(C) != ncol(C) || !nrow(C) || any(!is.finite(C))) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "The requested covariance matrix is not a finite square matrix.")
  }
  C <- (C + t(C)) / 2
  ee <- eigen(C, symmetric = TRUE)
  scale <- max(1, max(abs(ee$values)))
  if (min(ee$values) < -tol * scale) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "The requested spatial parameters do not define a positive-semidefinite covariance on the declared plot coordinates.")
  }
  vals <- pmax(ee$values, 0)
  A <- ee$vectors %*% diag(sqrt(vals), nrow = length(vals))
  draw <- afs_with_seed(seed, matrix(stats::rnorm(nrow(C) * n), nrow = nrow(C), ncol = n))
  A %*% draw
}

afs_standardize_component <- function(z) {
  z <- as.numeric(z)
  if (!length(z) || any(!is.finite(z))) return(z)
  z <- z - mean(z)
  s <- stats::sd(z)
  if (!is.finite(s) || s <= sqrt(.Machine$double.eps)) return(rep(0, length(z)))
  z / s
}

afs_truth_effect <- function(dat, design, truth, genetic = NULL) {
  truth <- truth %||% list()
  if (!is.list(truth)) afs_abort("AFS_E_ARGUMENT", "`truth` must be a named list of explicit simulation parameters.")
  roles <- afs_prop(design, "roles") %||% list()
  eta <- rep(as.numeric(truth$intercept %||% 0), nrow(dat))
  components <- list(intercept = rep(as.numeric(truth$intercept %||% 0), nrow(dat)))

  add_named <- function(role_name, effects, label) {
    if (is.null(effects)) return(NULL)
    col <- roles[[role_name]]
    if (is.null(col) || !col %in% names(dat)) afs_abort("AFS_E_DESIGN_UNDEFINED", paste0("Simulation truth supplies `", label, "` but the design does not declare `", role_name, "`."))
    lev <- as.character(dat[[col]])
    if (is.null(names(effects))) afs_abort("AFS_E_ARGUMENT", paste0("`", label, "` must be a named numeric vector aligned to design labels."))
    miss <- setdiff(unique(lev), names(effects))
    if (length(miss)) afs_abort("AFS_E_ARGUMENT", paste0("`", label, "` is missing truth for: ", paste(miss, collapse = ", "), "."))
    as.numeric(effects[lev])
  }

  tr <- add_named("treatment", truth$treatment_effects, "treatment_effects")
  if (!is.null(tr)) { eta <- eta + tr; components$treatment <- tr }
  gt <- add_named("genotype", truth$genotype_effects, "genotype_effects")
  if (!is.null(gt)) { eta <- eta + gt; components$genotype <- gt }

  if (!is.null(genetic)) {
    if (is.numeric(genetic) && !is.null(names(genetic))) {
      gz <- add_named("genotype", genetic, "genetic")
    } else if (is.list(genetic) && !is.null(genetic$effects)) {
      gz <- add_named("genotype", genetic$effects, "genetic$effects")
    } else if (is.list(genetic) && !is.null(genetic$variance)) {
      col <- roles$genotype
      if (is.null(col) || !col %in% names(dat)) afs_abort("AFS_E_DESIGN_UNDEFINED", "A genotype role is required for random genetic simulation.")
      vg <- as.numeric(genetic$variance)
      if (length(vg) != 1L || !is.finite(vg) || vg < 0) afs_abort("AFS_E_ARGUMENT", "`genetic$variance` must be one non-negative finite scalar.")
      levs <- unique(as.character(dat[[col]]))
      gseed <- genetic$seed %||% 7919L
      vals <- afs_with_seed(gseed, stats::rnorm(length(levs), sd = sqrt(vg)))
      names(vals) <- levs
      gz <- vals[as.character(dat[[col]])]
      components$genetic_truth <- vals
    } else {
      afs_abort("AFS_E_ARGUMENT", "`genetic` must be a named effect vector or a list with `effects` or `variance`.")
    }
    eta <- eta + as.numeric(gz); components$genetic <- as.numeric(gz)
  }
  list(eta = eta, components = components)
}

afs_response_draw <- function(eta, response, seed = NULL) {
  response <- response %||% list(family = "gaussian")
  if (!is.list(response)) afs_abort("AFS_E_ARGUMENT", "`response` must be a list declaring at least the response family.")
  fam <- tolower(as.character(response$family %||% "gaussian")[1L])
  if (!fam %in% c("gaussian", "poisson", "binomial")) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "Native 1.0.0 response generation supports gaussian, poisson, and binomial families.")
  }
  if (fam == "gaussian") {
    sd <- as.numeric(response$sd %||% 1)
    if (length(sd) != 1L || !is.finite(sd) || sd < 0) afs_abort("AFS_E_ARGUMENT", "Gaussian `response$sd` must be a non-negative finite scalar.")
    y <- afs_with_seed(seed, eta + stats::rnorm(length(eta), sd = sd))
    return(list(value = y, family = fam, mean = eta, response_noise = y - eta, metadata = list(sd = sd, link = "identity")))
  }
  if (fam == "poisson") {
    link <- as.character(response$link %||% "log")[1L]
    if (!identical(link, "log")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Native Poisson simulation uses the log link in release 1.0.0.")
    mu <- exp(eta)
    y <- afs_with_seed(seed, stats::rpois(length(mu), lambda = mu))
    return(list(value = y, family = fam, mean = mu, response_noise = y - mu, metadata = list(link = link)))
  }
  link <- as.character(response$link %||% "logit")[1L]
  if (!identical(link, "logit")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Native binomial simulation uses the logit link in release 1.0.0.")
  size <- as.integer(response$size %||% 1L)
  if (length(size) != 1L || is.na(size) || size < 1L) afs_abort("AFS_E_ARGUMENT", "Binomial `response$size` must be a positive integer.")
  pr <- stats::plogis(eta)
  y <- afs_with_seed(seed, stats::rbinom(length(pr), size = size, prob = pr))
  list(value = y, family = fam, mean = pr * size, response_noise = y - pr * size, metadata = list(link = link, size = size))
}

afs_new_simulation <- function(draws, truth, seeds, design = NULL, field = NULL, engine = "native", component = "combined", routing_log = NULL, backend_diagnostics = list()) {
  structure(
    list(
      draws = draws,
      truth = truth,
      seeds = as.integer(seeds),
      design = design,
      field = field,
      engine = engine,
      component = component,
      routing_log = routing_log,
      backend_diagnostics = backend_diagnostics,
      simulation_hash = afs_hash(list(draws = draws, truth = truth, seeds = seeds, component = component))
    ),
    class = "afs_simulation"
  )
}

afs_truth_state_list <- function(x, n_sim) {
  n_sim <- afs_assert_positive_integer(n_sim, "n_sim")
  if (inherits(x, "afs_simulation")) {
    if (!is.null(x$truth$draws) && is.list(x$truth$draws)) states <- x$truth$draws
    else states <- list(x$truth)
  } else if (inherits(x, "afs_bootstrap") && !is.null(x$truth_draws)) {
    states <- x$truth_draws
  } else if (inherits(x, "afs_bayes") && !is.null(x$posterior$truth_draws)) {
    states <- x$posterior$truth_draws
  } else if (is.list(x) && length(x) && is.list(x[[1L]]) && is.null(x$intercept) && is.null(x$spatial)) {
    states <- x
  } else if (is.list(x)) {
    states <- list(x)
  } else {
    afs_abort("AFS_E_POWER_TARGET", "`truth`/`spatial_uncertainty` must provide an explicit simulation specification or a list of plausible truth states.")
  }
  if (!length(states)) afs_abort("AFS_E_POWER_TARGET", "No plausible truth states were supplied.")
  states[rep(seq_along(states), length.out = n_sim)]
}

afs_metric_direction <- function(metric) {
  dirs <- c(power = "max", type1_error = "target", bias = "minabs", rmse = "min",
            coverage = "target", pev = "min", sed = "min", rank_accuracy = "max",
            selection_accuracy = "max", failure_rate = "min", cost = "min")
  unname(dirs[metric])
}

afs_normalized_regret <- function(v, direction, target = NULL) {
  v <- as.numeric(v)
  if (direction == "target") {
    if (is.null(target) || !is.finite(target)) target <- 0.95
    v <- abs(v - target)
    direction <- "min"
  } else if (direction == "minabs") {
    v <- abs(v); direction <- "min"
  }
  if (direction == "max") v <- -v
  lo <- min(v, na.rm = TRUE); hi <- max(v, na.rm = TRUE)
  if (!is.finite(lo) || !is.finite(hi)) return(rep(NA_real_, length(v)))
  if (abs(hi - lo) <= sqrt(.Machine$double.eps)) return(rep(0, length(v)))
  (v - lo) / (hi - lo)
}
