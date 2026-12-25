#' Presentation layer: palettes, tidy/glance tables and plots (Fase 2)
#'
#' The presentation layer never recomputes an estimator. It formats values
#' already stored in result objects, keeps interval level/type/source attached
#' to every interval it displays, uses declared colourblind-safe palettes, and
#' attaches the plotted data plus alternative text to every figure so the
#' figure can be audited or read without colour.
#'
#' @name afs_presentation
NULL

# Declared palettes -----------------------------------------------------------
# Sequential: viridis (colourblind-safe, perceptually uniform).
# Diverging: blue-white-orange/red centred at zero (ColorBrewer RdBu ends,
# colourblind-distinguishable blue vs red/orange arms).
# Categorical: Okabe-Ito (colourblind-safe), extended with Tol muted tones;
# beyond 12 levels colour alone is not a defensible encoding and callers warn.
.afs_pal_seq <- c("#440154", "#414487", "#2A788E", "#22A884", "#7AD151", "#FDE725")
.afs_pal_div <- c("#2166AC", "#67A9CF", "#D1E5F0", "#F7F7F7", "#FDDBC7", "#EF8A62", "#B2182B")
.afs_pal_cat <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7", "#56B4E9", "#D55E00",
                  "#F0E442", "#000000", "#332288", "#88CCEE", "#44AA99", "#AA4499")

#' Declared colourblind-safe palettes used by every package figure
#'
#' @return A named list with `sequential` (viridis), `diverging`
#'   (blue-white-red, always centred at zero for signed quantities) and
#'   `categorical` (Okabe-Ito based, at most 12 levels) hex palettes.
#' @examples
#' afs_palettes()
#' @export
afs_palettes <- function() {
  list(sequential = .afs_pal_seq, diverging = .afs_pal_div, categorical = .afs_pal_cat)
}

#' Package ggplot2 theme
#'
#' @param base_size Base font size.
#' @return A ggplot2 theme.
#' @examples
#' ggplot2::ggplot(mtcars, ggplot2::aes(mpg, wt)) + ggplot2::geom_point() + theme_afs()
#' @export
theme_afs <- function(base_size = 11) {
  ggplot2::theme_minimal(base_size = base_size) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold"),
                   plot.subtitle = ggplot2::element_text(colour = "grey30"),
                   plot.caption = ggplot2::element_text(colour = "grey30", hjust = 0),
                   panel.grid.minor = ggplot2::element_blank())
}

afs_seq_scale <- function(name, na.value = "grey85") {
  ggplot2::scale_fill_gradientn(name = name, colours = .afs_pal_seq, na.value = na.value)
}
# Diverging scale with limits symmetric about zero so zero always has the
# neutral colour and maps from different models remain comparable in sign.
afs_div_scale <- function(name, values, na.value = "grey85") {
  lim <- max(abs(values[is.finite(values)]), na.rm = TRUE)
  if (!is.finite(lim) || lim <= 0) lim <- 1
  ggplot2::scale_fill_gradientn(name = name, colours = .afs_pal_div,
                                limits = c(-lim, lim), na.value = na.value)
}
afs_cat_scale <- function(name, n_levels) {
  if (n_levels > 12L) {
    afs_warn("AFS_W_PALETTE_LEVELS", paste0(
      "Categorical fill has ", n_levels, " levels (> 12): colours repeat and are not ",
      "distinguishable, including under colour-vision deficiency. Prefer direct labels, ",
      "faceting, or grouping levels; colour alone does not identify a level here."))
  }
  cols <- rep(.afs_pal_cat, length.out = max(n_levels, 1L))
  ggplot2::scale_fill_manual(name = name, values = cols, na.value = "grey85",
                             na.translate = TRUE)
}

# Attach auditable data + alt text + palette declaration to a ggplot.
afs_wrap_label <- function(txt, width) {
  if (is.null(txt) || !length(txt) || is.na(txt[1L])) return(txt)
  paste(strwrap(as.character(txt[1L]), width = width), collapse = "\n")
}
afs_attach_plot <- function(p, data, alt, palette, wrap_width = 90L) {
  # Long subtitles/captions must wrap instead of being clipped at the
  # device edge at standard figure sizes (blind visual check, Fase 2).
  if (!is.null(p$labels$subtitle)) p$labels$subtitle <- afs_wrap_label(p$labels$subtitle, wrap_width)
  if (!is.null(p$labels$caption)) p$labels$caption <- afs_wrap_label(p$labels$caption, wrap_width)
  if (!is.null(p$labels$title)) p$labels$title <- afs_wrap_label(p$labels$title, wrap_width)
  attr(p, "afs_plot_data") <- tibble::as_tibble(data)
  attr(p, "afs_alt_text") <- alt
  attr(p, "afs_palette") <- palette
  p
}

afs_unit_suffix <- function(unit) {
  if (is.null(unit) || length(unit) != 1L || is.na(unit) || !nzchar(as.character(unit))) "" else
    paste0(" (", as.character(unit), ")")
}
afs_response_unit <- function(dat, variable = NULL) {
  units <- attr(dat, "afs_units", exact = TRUE)
  if (is.list(units) && !is.null(variable)) return(units[[variable]] %||% units$response %||% NULL)
  if (is.character(units) && length(units) == 1L) return(units)
  NULL
}
afs_coord_unit <- function(dat) {
  units <- attr(dat, "afs_units", exact = TRUE)
  if (is.list(units)) return(units[["coordinate_units"]] %||% units[["coordinates"]] %||%
                              units[["coordinate"]] %||% NULL)
  if (is.character(units) && !is.null(names(units)))
    return(unname(units[c("coordinate_units", "coordinates", "coordinate")][
      !is.na(units[c("coordinate_units", "coordinates", "coordinate")])][1L]) %||% NULL)
  NULL
}

# Teaching-data detection for any derived class: explicit metadata flag, or
# the underlying data frame matching a frozen teaching dataset on all common
# columns (examples build afs_data directly from the teaching data frames).
.afs_teaching_cache <- new.env(parent = emptyenv())
afs_teaching_frames <- function() {
  if (!is.null(.afs_teaching_cache$frames)) return(.afs_teaching_cache$frames)
  nms <- c("afs_wheat_grid", "afs_maize_rcbd", "afs_soy_augmented",
           "afs_cotton_anisotropy", "afs_horticulture_irregular",
           "afs_no_spatial_signal", "afs_ar1xar1_truth", "afs_matern_truth",
           "afs_influence_case", "afs_design_history")
  env <- new.env(parent = emptyenv())
  frames <- list()
  for (nm in nms) {
    ok <- tryCatch({ utils::data(list = nm, package = "agriFieldSpatial", envir = env); TRUE },
                   error = function(e) FALSE, warning = function(w) FALSE)
    if (ok && exists(nm, envir = env, inherits = FALSE)) frames[[nm]] <- as.data.frame(get(nm, envir = env))
  }
  .afs_teaching_cache$frames <- frames
  frames
}
afs_is_teaching_data <- function(dat) {
  if (!is.data.frame(dat)) return(FALSE)
  md <- attr(dat, "afs_metadata", exact = TRUE) %||% list()
  if (isTRUE(md$teaching)) return(TRUE)
  plain <- as.data.frame(dat)
  if (nrow(plain) < 20L || ncol(plain) < 4L) return(FALSE)
  for (ref in afs_teaching_frames()) {
    common <- intersect(names(plain), names(ref))
    if (length(common) < 4L || nrow(ref) != nrow(plain)) next
    same <- vapply(common, function(cc) {
      a <- plain[[cc]]; b <- ref[[cc]]
      if (is.factor(a)) a <- as.character(a)
      if (is.factor(b)) b <- as.character(b)
      identical(unname(a), unname(b)) ||
        (is.numeric(a) && is.numeric(b) && isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = 0)))
    }, logical(1))
    if (all(same)) return(TRUE)
  }
  FALSE
}
# Bounded recursive search for teaching provenance inside a result object.
afs_teaching_provenance <- function(x, depth = 0L) {
  if (depth > 7L) return(FALSE)
  if (is.data.frame(x)) return(afs_is_teaching_data(x))
  if (!is.list(x) || is.function(x)) return(FALSE)
  # Do not walk backend fit objects (lm/lme4/INLA/...): provenance lives in
  # the afs_data carried beside them, and fits can hold environments.
  if (inherits(x, c("lm", "glm", "merMod", "lme", "gls", "inla", "gam"))) return(FALSE)
  if (isTRUE(x$teaching)) return(TRUE)
  md <- x$metadata %||% NULL
  if (is.list(md) && isTRUE(md$teaching)) return(TRUE)
  for (el in x) {
    if (is.list(el) || is.data.frame(el)) {
      if (afs_teaching_provenance(el, depth + 1L)) return(TRUE)
    }
  }
  FALSE
}

# tidy / glance generics (own generics; broom is not imported) ----------------

#' Tidy a result object into an analysis-ready table
#'
#' Methods are provided for the main `agriFieldSpatial` result classes.
#' Interval columns are renamed to `interval_lower`/`interval_upper` and are
#' always accompanied by `interval_level`, `interval_type` and
#' `interval_source`, so a copied table cannot lose what kind of interval it
#' carries. Bootstrap frequencies are named `frequency_*`; the historical
#' `probability_*` columns are retained as deprecated aliases with identical
#' values. Variogram distance-bin bounds are `bin_lower`/`bin_upper`.
#'
#' @param x A result object.
#' @param ... Method-specific arguments.
#' @return A tibble.
#' @examples
#' g <- structure(list(estimates = tibble::tibble(level = c("A", "B"),
#'   estimate = c(5, 6), se = c(.2, .3), lower = c(4.6, 5.4), upper = c(5.4, 6.6)),
#'   term = "genotype", type = "BLUE", engine = "classical", level = 0.95),
#'   class = "afs_genetic")
#' tidy(g)
#' glance(g)
#' @export
tidy <- function(x, ...) UseMethod("tidy")

#' @rdname tidy
#' @export
glance <- function(x, ...) UseMethod("glance")

#' @export
tidy.default <- function(x, ...) {
  afs_abort("AFS_E_ARGUMENT", paste0("No `tidy()` method for class `",
            paste(class(x), collapse = "/"), "`; the internal table is not relabelled by guessing."))
}
#' @export
glance.default <- function(x, ...) {
  afs_abort("AFS_E_ARGUMENT", paste0("No `glance()` method for class `",
            paste(class(x), collapse = "/"), "`."))
}

# Rename lower/upper to interval_* and attach level/type/source.
afs_interval_cols <- function(tab, level, type, source,
                              lower = "lower", upper = "upper") {
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  if (lower %in% names(tab)) names(tab)[names(tab) == lower] <- "interval_lower"
  if (upper %in% names(tab)) names(tab)[names(tab) == upper] <- "interval_upper"
  if (!"interval_lower" %in% names(tab)) tab$interval_lower <- NA_real_
  if (!"interval_upper" %in% names(tab)) tab$interval_upper <- NA_real_
  tab$interval_level <- if (is.null(level)) NA_real_ else as.numeric(level)
  tab$interval_type <- as.character(type)
  tab$interval_source <- as.character(source)
  tibble::as_tibble(tab)
}
afs_add_frequency_aliases <- function(tab) {
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  for (nm in grep("^probability_", names(tab), value = TRUE)) {
    freq <- sub("^probability_", "frequency_", nm)
    if (!freq %in% names(tab)) tab[[freq]] <- tab[[nm]]
  }
  tibble::as_tibble(tab)
}

#' @export
tidy.afs_variogram <- function(x, ...) {
  emp <- as.data.frame(x$empirical, stringsAsFactors = FALSE)
  if ("lower" %in% names(emp)) names(emp)[names(emp) == "lower"] <- "bin_lower"
  if ("upper" %in% names(emp)) names(emp)[names(emp) == "upper"] <- "bin_upper"
  emp$estimator <- x$estimator %||% NA_character_
  emp$target <- x$target %||% NA_character_
  emp$adjusted <- isTRUE(x$adjusted)
  emp$coordinate_units <- x$coordinate_units %||% NA_character_
  emp$interval_level <- NA_real_
  emp$interval_type <- "none (bin bounds are distance classes, not an interval estimate)"
  emp$interval_source <- "empirical_variogram"
  tibble::as_tibble(emp)
}
#' @export
glance.afs_variogram <- function(x, ...) {
  tibble::tibble(class = "afs_variogram", type = x$type, target = x$target,
                 adjusted = isTRUE(x$adjusted), estimator = x$estimator,
                 coordinate_system = x$coordinate_system,
                 coordinate_units = x$coordinate_units %||% NA_character_,
                 n_bins = nrow(x$empirical), n_pairs = nrow(x$pairs %||% data.frame()))
}

#' @export
tidy.afs_vgm_fit <- function(x, type = c("parameters", "fitted"), ...) {
  type <- afs_match(type, c("parameters", "fitted"), "type")
  if (type == "fitted") {
    tab <- as.data.frame(x$fitted_empirical, stringsAsFactors = FALSE)
    tab$family <- x$family; tab$method <- x$method
    return(tibble::as_tibble(tab))
  }
  pars <- x$parameters %||% list()
  tibble::tibble(term = names(pars) %||% character(),
                 estimate = vapply(pars, function(z) as.numeric(z %||% NA_real_)[1L], numeric(1)),
                 family = x$family, method = x$method, backend = x$backend,
                 status = x$status, convergence = isTRUE(x$convergence),
                 interval_level = NA_real_,
                 interval_type = "none (point estimate; use bootstrap/Bayes layer)",
                 interval_source = "variogram_fit")
}
#' @export
glance.afs_vgm_fit <- function(x, ...) {
  m <- x$metrics %||% list()
  tibble::tibble(class = "afs_vgm_fit", family = x$family, method = x$method,
                 backend = x$backend, status = x$status,
                 convergence = isTRUE(x$convergence),
                 nugget = as.numeric(x$parameters$nugget %||% NA_real_),
                 psill = as.numeric(x$parameters$psill %||% NA_real_),
                 range = as.numeric(x$parameters$range %||% NA_real_),
                 logLik = as.numeric(m$logLik %||% NA_real_),
                 aicc = as.numeric(m$aicc %||% NA_real_),
                 cv_rmse = as.numeric(x$cv$cv_rmse %||% NA_real_))
}

#' @export
tidy.afs_kriging <- function(x, level = 0.95, ...) {
  if (!is.numeric(level) || length(level) != 1L || !is.finite(level) || level <= 0 || level >= 1)
    afs_abort("AFS_E_ARGUMENT", "`level` must lie strictly between 0 and 1.")
  tab <- as.data.frame(x$predictions, stringsAsFactors = FALSE)
  if ("std_error" %in% names(tab) && !"kriging_sd" %in% names(tab))
    tab$kriging_sd <- tab$std_error
  crit <- stats::qnorm(1 - (1 - level) / 2)
  tab$interval_lower <- tab$prediction - crit * tab$kriging_sd
  tab$interval_upper <- tab$prediction + crit * tab$kriging_sd
  tab$interval_level <- level
  tab$interval_type <- "normal plug-in prediction interval (prediction +/- z * kriging SD; covariance parameters fixed)"
  tab$interval_source <- paste0("kriging_", x$type %||% "ordinary")
  tab$coordinate_units <- x$coordinate_units %||% NA_character_
  tibble::as_tibble(tab)
}
#' @export
glance.afs_kriging <- function(x, ...) {
  tibble::tibble(class = "afs_kriging", type = x$type, target = x$target,
                 backend = x$backend, support = x$support,
                 n_predictions = nrow(x$predictions),
                 mean_kriging_sd = mean(x$predictions$std_error, na.rm = TRUE),
                 coordinate_units = x$coordinate_units %||% NA_character_)
}

#' @export
tidy.afs_comparison <- function(x, ...) {
  tab <- as.data.frame(x$table, stringsAsFactors = FALSE)
  criteria <- intersect(x$criteria_used %||% character(), names(tab))
  baseline <- x$baseline %||% tab$model[1L]
  base_row <- tab[tab$model == baseline, , drop = FALSE]
  rows <- list()
  for (cc in criteria) {
    rows[[length(rows) + 1L]] <- data.frame(
      model = tab$model, engine = tab$engine %||% NA_character_,
      criterion = cc, value = as.numeric(tab[[cc]]),
      delta_vs_baseline = as.numeric(tab[[cc]]) - as.numeric(base_row[[cc]][1L]),
      baseline = baseline,
      direction = unname((x$directions %||% c())[cc] %||% NA_character_),
      selected_or_equivalent = tab$model %in% x$selected,
      convergence = tab$convergence %||% NA,
      interval_level = NA_real_,
      interval_type = "none (point criterion; delta is against the declared baseline)",
      interval_source = "model_comparison", stringsAsFactors = FALSE)
  }
  if (!length(rows)) return(tibble::tibble())
  tibble::as_tibble(do.call(rbind, rows))
}
#' @export
glance.afs_comparison <- function(x, ...) {
  tibble::tibble(class = "afs_comparison", n_models = nrow(x$table),
                 baseline = x$baseline %||% NA_character_,
                 criteria_used = paste(x$criteria_used, collapse = ","),
                 selected_or_equivalent = paste(x$selected, collapse = ","))
}

#' @export
tidy.afs_genetic <- function(x, ...) {
  tab <- as.data.frame(x$estimates, stringsAsFactors = FALSE)
  if ("level" %in% names(tab)) names(tab)[names(tab) == "level"] <- "term_level"
  type <- x$type %||% "genetic"
  itype <- switch(type,
    BLUE = if (is.finite(x$df %||% Inf)) "t interval (Wald, plug-in covariance)" else
      "normal interval (Wald, plug-in covariance)",
    BLUP = "normal approximation via conditional PEV (plug-in covariance)",
    heritability = "none (point estimate; interval requires an external/bootstrap source)",
    "declared in source object")
  out <- afs_interval_cols(tab, x$level %||% NA_real_, itype,
                           paste0(type, "_", x$engine %||% "derived"))
  out$term <- x$term %||% NA_character_
  out$estimand_type <- type
  out
}
#' @export
glance.afs_genetic <- function(x, ...) {
  tibble::tibble(class = "afs_genetic", type = x$type, term = x$term,
                 engine = x$engine %||% NA_character_,
                 interval_level = as.numeric(x$level %||% NA_real_),
                 n_levels = nrow(x$estimates))
}

#' @export
tidy.afs_precision <- function(x, ...) {
  tab <- as.data.frame(x$table, stringsAsFactors = FALSE)
  tab$interval_level <- NA_real_
  tab$interval_type <- "none (point gain; use afs_precision_boot for a percentile interval)"
  tab$interval_source <- "precision_gain"
  tibble::as_tibble(tab)
}
#' @export
glance.afs_precision <- function(x, ...) {
  tibble::tibble(class = "afs_precision", n_metrics = nrow(x$table),
                 by = x$by %||% NA_character_)
}

afs_boot_tidy <- function(tab, source) {
  tab <- afs_add_frequency_aliases(tab)
  afs_interval_cols(tab, 0.95, "percentile bootstrap interval (2.5%/97.5% quantiles of successful replicates)", source)
}
#' @export
tidy.afs_precision_bootstrap <- function(x, ...) afs_boot_tidy(x$summary, "precision_bootstrap")
#' @export
tidy.afs_rank_bootstrap <- function(x, type = c("summary", "top_k"), ...) {
  type <- afs_match(type, c("summary", "top_k"), "type")
  if (type == "top_k") {
    tab <- afs_add_frequency_aliases(x$top_k)
    tab$interval_level <- NA_real_
    tab$interval_type <- "none (bootstrap frequency with MCSE columns; not a posterior probability)"
    tab$interval_source <- "rank_bootstrap"
    return(tibble::as_tibble(tab))
  }
  tab <- as.data.frame(x$summary, stringsAsFactors = FALSE)
  names(tab)[names(tab) == "rank_lower"] <- "lower"
  names(tab)[names(tab) == "rank_upper"] <- "upper"
  afs_boot_tidy(tab, "rank_bootstrap")
}
#' @export
tidy.afs_model_bootstrap <- function(x, ...) {
  tab <- as.data.frame(x$frequencies, stringsAsFactors = FALSE)
  tab$interval_level <- NA_real_
  tab$interval_type <- "none (bootstrap selection/equivalence frequency with MCSE; not a posterior probability)"
  tab$interval_source <- "model_bootstrap"
  tibble::as_tibble(tab)
}
#' @export
tidy.afs_bootstrap <- function(x, ...) {
  if (!is.null(x$parameter_summary) && nrow(x$parameter_summary))
    return(afs_boot_tidy(x$parameter_summary, "variogram_bootstrap"))
  if (!is.null(x$selection_frequency) && nrow(x$selection_frequency)) {
    tab <- as.data.frame(x$selection_frequency, stringsAsFactors = FALSE)
    tab$interval_level <- NA_real_
    tab$interval_type <- "none (bootstrap selection frequency with MCSE; not a posterior probability)"
    tab$interval_source <- "variogram_bootstrap"
    return(tibble::as_tibble(tab))
  }
  tab <- as.data.frame(x$summary %||% tibble::tibble(), stringsAsFactors = FALSE)
  tab$interval_level <- NA_real_
  tab$interval_type <- "none (replicate accounting summary)"
  tab$interval_source <- "bootstrap"
  tibble::as_tibble(tab)
}
afs_boot_glance <- function(x, cls) {
  tibble::tibble(class = cls, method = x$method %||% NA_character_,
                 B = as.integer(x$B %||% NA_integer_),
                 n_attempted = as.integer(x$n_attempted %||% x$B %||% NA_integer_),
                 n_success = as.integer(x$n_success %||% NA_integer_),
                 n_failed = as.integer(x$n_failed %||% NA_integer_),
                 failure_rate = as.numeric(x$failure_rate %||% NA_real_),
                 interval_level = 0.95,
                 interval_type = "percentile bootstrap interval where shown")
}
#' @export
glance.afs_precision_bootstrap <- function(x, ...) afs_boot_glance(x, "afs_precision_bootstrap")
#' @export
glance.afs_rank_bootstrap <- function(x, ...) afs_boot_glance(x, "afs_rank_bootstrap")
#' @export
glance.afs_model_bootstrap <- function(x, ...) afs_boot_glance(x, "afs_model_bootstrap")
#' @export
glance.afs_bootstrap <- function(x, ...) afs_boot_glance(x, "afs_bootstrap")

# Normalise the several Bayesian summary shapes into one tidy table.
afs_bayes_tidy_table <- function(x) {
  post <- x$posterior %||% list()
  pick <- function(tab, estimate_cols, lower_cols, upper_cols, id_cols) {
    if (is.null(tab) || !is.data.frame(tab) || !nrow(tab)) return(NULL)
    tab <- as.data.frame(tab, stringsAsFactors = FALSE)
    get1 <- function(cols) {
      hit <- intersect(cols, names(tab))
      if (length(hit)) as.numeric(tab[[hit[1L]]]) else rep(NA_real_, nrow(tab))
    }
    id <- intersect(id_cols, names(tab))
    data.frame(parameter = if (length(id)) as.character(tab[[id[1L]]]) else
                 rownames(tab) %||% as.character(seq_len(nrow(tab))),
               estimate = get1(estimate_cols),
               interval_lower = get1(lower_cols),
               interval_upper = get1(upper_cols),
               stringsAsFactors = FALSE)
  }
  out <- pick(post$rho_summary, c("mean", "median"), "q025", "q975", "parameter")
  if (is.null(out)) out <- pick(post$summary, c("mean", "median"),
                                c("q025", "0.025quant", "lower"), c("q975", "0.975quant", "upper"),
                                c("parameter", "term", "name"))
  if (is.null(out)) out <- pick(post$fixed_summary, c("mean", "median"),
                                c("q025", "0.025quant", "lower"), c("q975", "0.975quant", "upper"),
                                c("term", "parameter"))
  if (is.null(out)) out <- pick(post$fixed, c("mean", "median"),
                                c("0.025quant", "q025", "lower"), c("0.975quant", "q975", "upper"),
                                c("term", "parameter"))
  if (is.null(out)) return(tibble::tibble())
  out$interval_level <- 0.95
  out$interval_type <- "95% credible interval (posterior quantiles 2.5%/97.5%)"
  out$interval_source <- paste0("bayes_", x$engine %||% "posterior")
  tibble::as_tibble(out)
}
#' @export
tidy.afs_bayes <- function(x, ...) afs_bayes_tidy_table(x)
#' @export
glance.afs_bayes <- function(x, ...) {
  d <- x$diagnostics %||% list()
  tibble::tibble(class = "afs_bayes", engine = x$engine, role = x$role,
                 approximation = x$approximation$type %||% "backend_native",
                 max_rhat = as.numeric(d$max_rhat %||% NA_real_),
                 min_ess = as.numeric(d$min_ess %||% NA_real_),
                 gate_passed = if (is.null(d$gate_passed) || length(d$gate_passed) != 1L || is.na(d$gate_passed)) NA else isTRUE(d$gate_passed),
                 interval_level = 0.95, interval_type = "credible interval")
}

#' @export
tidy.afs_power <- function(x, ...) {
  tab <- as.data.frame(x$summary, stringsAsFactors = FALSE)
  tab$alpha <- x$alpha %||% NA_real_
  tab$interval_level <- ifelse(grepl("^coverage", tab$metric), 1 - (x$alpha %||% NA_real_), NA_real_)
  tab$interval_type <- ifelse(grepl("^coverage", tab$metric),
    "nominal interval coverage at level 1 - alpha (estimate is a proportion with MCSE)",
    "none (operating characteristic estimate with MCSE)")
  tab$interval_source <- "power_simulation"
  tibble::as_tibble(tab)
}
#' @export
glance.afs_power <- function(x, ...) {
  tibble::tibble(class = "afs_power", target = x$target, alpha = x$alpha,
                 n_sim = x$n_sim, n_success = x$n_success,
                 failure_rate = x$failure_rate)
}

#' @export
tidy.afs_design_evaluation <- function(x, ...) {
  tab <- as.data.frame(x$summary, stringsAsFactors = FALSE)
  metrics <- intersect(x$metrics %||% character(), names(tab))
  if (!length(metrics)) {
    metrics <- setdiff(names(tab)[vapply(tab, is.numeric, logical(1))],
                       c("n_attempted", "n_success"))
    metrics <- metrics[!grepl("_mcse$", metrics)]
  }
  rows <- list()
  for (mm in metrics) {
    mcse <- if (paste0(mm, "_mcse") %in% names(tab)) as.numeric(tab[[paste0(mm, "_mcse")]]) else
      rep(NA_real_, nrow(tab))
    est <- as.numeric(tab[[mm]])
    rows[[length(rows) + 1L]] <- data.frame(
      candidate_id = tab$candidate_id, metric = mm, estimate = est, mcse = mcse,
      n_attempted = tab$n_attempted %||% NA_integer_,
      n_success = tab$n_success %||% NA_integer_,
      interval_lower = est - 1.96 * mcse, interval_upper = est + 1.96 * mcse,
      interval_level = 0.95,
      interval_type = "Monte Carlo interval (estimate +/- 1.96 MCSE; simulation uncertainty only)",
      interval_source = "design_evaluation", stringsAsFactors = FALSE)
  }
  if (!length(rows)) return(tibble::tibble())
  tibble::as_tibble(do.call(rbind, rows))
}
#' @export
glance.afs_design_evaluation <- function(x, ...) {
  tibble::tibble(class = "afs_design_evaluation", n_candidates = nrow(x$summary),
                 n_sim = x$n_sim, paired_truth = isTRUE(x$paired_truth),
                 metrics = paste(x$metrics, collapse = ","))
}
#' @export
tidy.afs_design_recommendation <- function(x, ...) {
  tab <- as.data.frame(x$table, stringsAsFactors = FALSE)
  tab$interval_level <- NA_real_
  tab$interval_type <- "none (decision table; see design evaluation for MCSE intervals)"
  tab$interval_source <- "design_recommendation"
  tibble::as_tibble(tab)
}
#' @export
glance.afs_design_recommendation <- function(x, ...) {
  tibble::tibble(class = "afs_design_recommendation", rule = x$rule,
                 selected_or_equivalent = paste(x$selected_or_equivalent, collapse = ","),
                 practical_tolerance = as.numeric(x$practical_tolerance %||% NA_real_))
}
#' @export
glance.afs_model <- function(x, ...) {
  tibble::tibble(class = "afs_model", engine = x$engine, role = x$role,
                 formula = paste(deparse(x$formula), collapse = " "),
                 n_plots = nrow(x$data),
                 convergence = tryCatch(afs_model_converged(x), error = function(e) NA),
                 logLik = tryCatch(afs_model_loglik(x), error = function(e) NA_real_),
                 aicc = tryCatch(afs_model_aicc(x), error = function(e) NA_real_))
}
