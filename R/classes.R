#' Scientific specification classes
#'
#' Formal S7 classes used to freeze the scientific semantics of a field trial
#' before computational backends are called. Large fitted results remain S3.
#'
#' @name AfsClasses
#' @aliases AfsField AfsDesign AfsSpatialPlan AfsVariogramSpec AfsModelSpec AfsBootstrapSpec AfsBayesSpec AfsDesignTarget
NULL

.afs_any <- S7::new_property(S7::class_any, default = NULL)
.afs_chr <- S7::new_property(S7::class_character, default = character())

#' @rdname AfsClasses
#' @export
AfsField <- S7::new_class(
  "AfsField",
  properties = list(
    field_id = .afs_chr,
    row = .afs_any, col = .afs_any, x = .afs_any, y = .afs_any,
    plot_width = .afs_any, plot_length = .afs_any,
    coordinate_units = .afs_any, orientation = .afs_any, crs = .afs_any,
    missing_cells = .afs_any, metadata = .afs_any
  ),
  validator = function(self) {
    row <- S7::prop(self, "row"); col <- S7::prop(self, "col")
    x <- S7::prop(self, "x"); y <- S7::prop(self, "y")
    pw <- S7::prop(self, "plot_width"); pl <- S7::prop(self, "plot_length")
    problems <- character()
    grid_ok <- !is.null(row) && !is.null(col) && is.numeric(row) && is.numeric(col) && length(row) == length(col) && length(row) > 0L && any(!is.na(row) & !is.na(col))
    xy_ok <- !is.null(x) && !is.null(y) && is.numeric(x) && is.numeric(y) && length(x) == length(y) && length(x) > 0L && any(is.finite(x) & is.finite(y))
    if (!grid_ok && !xy_ok) problems <- c(problems, "@row/@col or @x/@y must define at least one valid coordinate system")
    if (!is.null(pw) && (!is.numeric(pw) || length(pw) != 1L || !is.finite(pw) || pw <= 0)) problems <- c(problems, "@plot_width must be a positive finite scalar")
    if (!is.null(pl) && (!is.numeric(pl) || length(pl) != 1L || !is.finite(pl) || pl <= 0)) problems <- c(problems, "@plot_length must be a positive finite scalar")
    if (grid_ok) {
      ok <- !is.na(row) & !is.na(col)
      if (anyDuplicated(paste(row[ok], col[ok], sep = "::"))) problems <- c(problems, "@row/@col contain duplicated observed field cells")
    }
    if (xy_ok) {
      ok <- is.finite(x) & is.finite(y)
      if (anyDuplicated(paste(signif(x[ok], 14), signif(y[ok], 14), sep = "::"))) problems <- c(problems, "@x/@y contain duplicated observed coordinates")
    }
    if (length(problems)) problems else NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsDesign <- S7::new_class(
  "AfsDesign",
  properties = list(
    type = .afs_chr,
    plot_id = .afs_chr,
    experimental_unit = .afs_chr,
    block = .afs_any, replicate = .afs_any, treatment = .afs_any,
    genotype = .afs_any, check = .afs_any, subplot = .afs_any,
    whole_plot = .afs_any, roles = .afs_any, randomization = .afs_any,
    fixed_random_policy = .afs_any, metadata = .afs_any
  ),
  validator = function(self) {
    pid <- S7::prop(self, "plot_id")
    typ <- S7::prop(self, "type")
    problems <- character()
    if (!length(pid) || anyNA(pid) || any(!nzchar(pid))) problems <- c(problems, "@plot_id must contain non-missing identifiers")
    if (anyDuplicated(pid)) problems <- c(problems, "@plot_id must be unique")
    if (length(typ) != 1L || !typ %in% c("crd","rcbd","row_column","alpha_lattice","augmented","p_rep","custom")) problems <- c(problems, "@type is not a supported design label")
    if (length(problems)) problems else NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsSpatialPlan <- S7::new_class(
  "AfsSpatialPlan",
  properties = list(
    baseline_spec = .afs_any, diagnostic_spec = .afs_any,
    variogram_spec = .afs_any, model_specs = .afs_any,
    comparison_spec = .afs_any, uncertainty_spec = .afs_any,
    prediction_spec = .afs_any, seed = .afs_any, strict = .afs_any,
    metadata = .afs_any
  ),
  validator = function(self) {
    seed <- S7::prop(self, "seed")
    if (!is.null(seed) && (!is.numeric(seed) || length(seed) != 1L || is.na(seed) || seed < 0 || seed != as.integer(seed))) {
      return("@seed must be NULL or a non-negative integer")
    }
    NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsVariogramSpec <- S7::new_class(
  "AfsVariogramSpec",
  properties = list(
    family = .afs_any, estimator = .afs_any, cutoff = .afs_any, width = .afs_any,
    lag_definition = .afs_any, direction = .afs_any, tolerance = .afs_any,
    nugget_policy = .afs_any, anisotropy = .afs_any, nested_components = .afs_any,
    fit_method = .afs_any, selection_metrics = .afs_any,
    kriging_admissibility = .afs_any, backend = .afs_any,
    parameterization = .afs_any, metadata = .afs_any
  ),
  validator = function(self) {
    family <- S7::prop(self, "family")
    cutoff <- S7::prop(self, "cutoff")
    width <- S7::prop(self, "width")
    anis <- S7::prop(self, "anisotropy")
    problems <- character()
    if (!is.null(family) && (!is.character(family) || length(family) != 1L || is.na(family) || !nzchar(family))) {
      problems <- c(problems, "@family must be NULL or one non-empty family label")
    }
    if (!is.null(cutoff) && (!is.numeric(cutoff) || length(cutoff) != 1L || !is.finite(cutoff) || cutoff <= 0)) {
      problems <- c(problems, "@cutoff must be NULL or a positive finite scalar")
    }
    if (!is.null(width) && (!is.numeric(width) || length(width) != 1L || !is.finite(width) || width <= 0)) {
      problems <- c(problems, "@width must be NULL or a positive finite scalar")
    }
    if (!is.null(anis)) {
      if (!is.list(anis) || is.null(anis$angle) || is.null(anis$ratio)) {
        problems <- c(problems, "@anisotropy must be NULL or a list with `angle` and `ratio`")
      } else if (!is.numeric(anis$ratio) || length(anis$ratio) != 1L || !is.finite(anis$ratio) || anis$ratio < 1) {
        problems <- c(problems, "@anisotropy$ratio must be a finite scalar >= 1")
      }
    }
    if (length(problems)) problems else NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsModelSpec <- S7::new_class(
  "AfsModelSpec",
  properties = list(
    model_id = .afs_any, family = .afs_any, fixed = .afs_any, random = .afs_any,
    residual_structure = .afs_any, spatial_structure = .afs_any,
    genotype_role = .afs_any, backend = .afs_any, estimation = .afs_any,
    control = .afs_any, validation_tier = .afs_any, metadata = .afs_any
  )
)

#' @rdname AfsClasses
#' @export
AfsBootstrapSpec <- S7::new_class(
  "AfsBootstrapSpec",
  properties = list(
    method = .afs_any, resampling_unit = .afs_any, block_definition = .afs_any,
    B = .afs_any, seed = .afs_any, parallel = .afs_any, failure_policy = .afs_any,
    store_draws = .afs_any, metadata = .afs_any
  ),
  validator = function(self) {
    method <- S7::prop(self, "method"); B <- S7::prop(self, "B"); seed <- S7::prop(self, "seed")
    problems <- character()
    if (!is.null(method) && (!is.character(method) || length(method)!=1L || !method %in% c("parametric","conditional_spatial","spatial_block","design_cluster"))) problems <- c(problems, "@method is not a supported dependence-aware bootstrap method")
    if (!is.null(B) && (!is.numeric(B) || length(B)!=1L || is.na(B) || B<1 || B!=as.integer(B))) problems <- c(problems, "@B must be a positive integer")
    if (!is.null(seed) && (!is.numeric(seed) || length(seed)!=1L || is.na(seed) || seed<0 || seed!=as.integer(seed))) problems <- c(problems, "@seed must be NULL or a non-negative integer")
    if (length(problems)) problems else NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsBayesSpec <- S7::new_class(
  "AfsBayesSpec",
  properties = list(
    backend = .afs_any, priors = .afs_any, spatial_prior = .afs_any,
    control = .afs_any, seed = .afs_any, diagnostics = .afs_any,
    metadata = .afs_any
  ),
  validator = function(self) {
    backend <- S7::prop(self, "backend"); priors <- S7::prop(self, "priors")
    seed <- S7::prop(self, "seed"); problems <- character()
    if (!is.null(backend) && (!is.character(backend) || length(backend) != 1L || is.na(backend) || !nzchar(backend))) problems <- c(problems, "@backend must be one non-empty backend label")
    if (!is.null(priors) && !is.list(priors)) problems <- c(problems, "@priors must be NULL or a named list retaining explicit prior metadata")
    if (!is.null(seed) && (!is.numeric(seed) || length(seed) != 1L || is.na(seed) || seed < 0 || seed != as.integer(seed))) problems <- c(problems, "@seed must be NULL or a non-negative integer")
    if (length(problems)) problems else NULL
  }
)

#' @rdname AfsClasses
#' @export
AfsDesignTarget <- S7::new_class(
  "AfsDesignTarget",
  properties = list(
    estimand = .afs_any, effect_size = .afs_any, alpha = .afs_any,
    power = .afs_any, cost = .afs_any, constraints = .afs_any,
    uncertainty = .afs_any, metadata = .afs_any
  ),
  validator = function(self) {
    alpha <- S7::prop(self, "alpha"); power <- S7::prop(self, "power")
    effect <- S7::prop(self, "effect_size"); constraints <- S7::prop(self, "constraints")
    problems <- character()
    if (!is.null(alpha) && (!is.numeric(alpha) || length(alpha) != 1L || !is.finite(alpha) || alpha <= 0 || alpha >= 1)) problems <- c(problems, "@alpha must be NULL or a finite scalar in (0,1)")
    if (!is.null(power) && (!is.numeric(power) || length(power) != 1L || !is.finite(power) || power <= 0 || power >= 1)) problems <- c(problems, "@power must be NULL or a finite scalar in (0,1)")
    if (!is.null(effect) && (!is.numeric(effect) || !length(effect) || any(!is.finite(effect)))) problems <- c(problems, "@effect_size must be NULL or finite numeric values")
    if (!is.null(constraints) && !is.list(constraints)) problems <- c(problems, "@constraints must be NULL or a named list")
    if (length(problems)) problems else NULL
  }
)
