#' Plots for result objects (autoplot/plot methods)
#'
#' Every method returns a ggplot (kriging with `panel = "both"` returns an
#' `afs_ggpair` holding the prediction and kriging-SD ggplots side by side,
#' because the two fills must not share one colour scale). Figures carry a
#' title, subtitle declaring the estimand/interval, axis units when declared
#' in the source object, a declared colourblind-safe palette
#' ([afs_palettes()]), and attributes `afs_plot_data` (the exact plotted
#' table), `afs_alt_text` and `afs_palette` for accessibility/audit.
#'
#' @param object,x A result object.
#' @param ... Method-specific arguments (e.g. `title`).
#' @return A ggplot, or an `afs_ggpair` for two-panel kriging.
#' @examples
#' g <- structure(list(estimates = tibble::tibble(level = c("A", "B", "C"),
#'   estimate = c(5, 6, 5.5), se = c(.2, .3, .25),
#'   lower = c(4.6, 5.4, 5.0), upper = c(5.4, 6.6, 6.0)),
#'   term = "genotype", type = "BLUE", engine = "classical", level = 0.95),
#'   class = "afs_genetic")
#' autoplot(g)
#' cmp <- structure(list(table = tibble::tibble(model = c("base", "spatial"),
#'   engine = c("classical", "native"), convergence = c(TRUE, TRUE),
#'   aicc = c(100, 96)), criteria_used = "aicc",
#'   directions = c(aicc = "min"), selected = "spatial", baseline = "base"),
#'   class = "afs_comparison")
#' autoplot(cmp)
#' @name afs_autoplot
NULL

#' @importFrom ggplot2 autoplot
#' @export
ggplot2::autoplot

afs_plot_title <- function(dots, default) {
  ttl <- dots$title %||% default
  as.character(ttl)[1L]
}

# Two ggplots side by side without a patchwork/gridExtra dependency.
#' @export
print.afs_ggpair <- function(x, ...) {
  grid::grid.newpage()
  grid::pushViewport(grid::viewport(layout = grid::grid.layout(1L, length(x$plots))))
  for (i in seq_along(x$plots)) {
    grid::pushViewport(grid::viewport(layout.pos.col = i))
    print(x$plots[[i]], newpage = FALSE)
    grid::popViewport()
  }
  grid::popViewport()
  invisible(x)
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_variogram <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  unit <- afs_unit_suffix(object$coordinate_units %||% NULL)
  if (identical(object$type, "cloud")) {
    pdat <- as.data.frame(object$empirical)
    ycol <- intersect(c("semivariance", "gamma", "difference"), names(pdat))[1L]
    if (is.na(ycol)) afs_abort("AFS_E_ARGUMENT", "Variogram cloud has no semivariance column to plot.")
    p <- ggplot2::ggplot(pdat, ggplot2::aes(x = distance, y = .data[[ycol]])) +
      ggplot2::geom_point(alpha = 0.35, colour = .afs_pal_cat[1L], size = 1) +
      ggplot2::labs(title = afs_plot_title(dots, "Variogram cloud"),
        subtitle = paste0("Target: ", object$target, "; adjusted: ", isTRUE(object$adjusted)),
        x = paste0("Distance", unit), y = "Pair semivariance",
        caption = "Each point is one plot pair; a sampled cloud is visualisation only.") +
      theme_afs()
    return(afs_attach_plot(p, pdat, "Scatter of pair semivariance against distance (variogram cloud).", "categorical (single hue)"))
  }
  dat$direction_label <- if ("direction" %in% names(dat) && any(is.finite(dat$direction)))
    factor(paste0(dat$direction, " degrees"),
           levels = paste0(sort(unique(dat$direction[is.finite(dat$direction)])), " degrees"))
    else "omnidirectional"
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = distance, y = gamma)) +
    ggplot2::geom_line(colour = .afs_pal_cat[1L]) +
    ggplot2::geom_point(ggplot2::aes(size = np), colour = .afs_pal_cat[1L]) +
    ggplot2::scale_size_area(name = "Pairs (np)", max_size = 5) +
    ggplot2::labs(title = afs_plot_title(dots, "Empirical semivariogram"),
      subtitle = paste0("Estimator: ", object$estimator, "; target: ", object$target,
                        "; design-adjusted: ", isTRUE(object$adjusted)),
      x = paste0("Distance", unit), y = "Semivariance gamma(h)",
      caption = "Point size is the pair count per lag bin; bin bounds are in the attached plot data (bin_lower/bin_upper).") +
    ggplot2::expand_limits(y = 0) +
    theme_afs()
  if (length(unique(dat$direction_label)) > 1L)
    p <- p + ggplot2::facet_wrap(~direction_label)
  afs_attach_plot(p, dat, "Empirical semivariogram: semivariance against distance, point size proportional to pair count.", "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_vgm_fit <- function(object, ...) {
  dots <- list(...)
  vgm <- object$variogram
  emp <- if (!is.null(vgm)) tidy(vgm) else as.data.frame(object$fitted_empirical)
  unit <- afs_unit_suffix(if (!is.null(vgm)) vgm$coordinate_units else NULL)
  pars <- object$parameters %||% list()
  curve <- NULL
  if (length(pars) && !is.null(object$family) && object$family != "nested" &&
      exists("afs_vgm_gamma", mode = "function")) {
    hmax <- max(emp$distance[is.finite(emp$distance)], na.rm = TRUE)
    hh <- seq(0, hmax, length.out = 100L)
    curve <- data.frame(distance = hh,
      gamma = afs_vgm_gamma(hh, object$family, pars$nugget %||% 0, pars$psill %||% 0,
                            pars$range %||% 1, pars$shape))
    curve <- curve[is.finite(curve$gamma), , drop = FALSE]
  }
  if (is.null(curve) && nrow(object$fitted_empirical %||% data.frame())) {
    fe <- as.data.frame(object$fitted_empirical)
    curve <- data.frame(distance = fe$distance, gamma = fe$fitted)
  }
  p <- ggplot2::ggplot(emp, ggplot2::aes(x = distance, y = gamma)) +
    ggplot2::geom_point(ggplot2::aes(size = np), colour = .afs_pal_cat[1L])
  if (!is.null(curve) && nrow(curve))
    p <- p + ggplot2::geom_line(data = curve, colour = .afs_pal_cat[6L], linewidth = 1)
  sill <- (pars$nugget %||% NA_real_) + (pars$psill %||% NA_real_)
  p <- p + ggplot2::scale_size_area(name = "Pairs (np)", max_size = 5) +
    ggplot2::labs(title = afs_plot_title(dots, paste0("Variogram fit: ", object$family)),
      subtitle = paste0("Method: ", object$method, "; backend: ", object$backend,
        "; status: ", object$status, "; converged: ", isTRUE(object$convergence),
        if (is.finite(sill)) paste0("; nugget ", signif(pars$nugget, 4),
          ", psill ", signif(pars$psill, 4), ", range ", signif(pars$range, 4)) else ""),
      x = paste0("Distance", unit), y = "Semivariance gamma(h)",
      caption = "Points: empirical semivariogram (size = pair count). Line: fitted theoretical model; gamma(0) = 0 by definition, the nugget is the limit as h -> 0+.") +
    theme_afs()
  plot_data <- emp
  if (!is.null(curve)) { curve$series <- "fitted"; emp$series <- "empirical"
    plot_data <- merge(emp, curve, by = c("distance", "gamma", "series"), all = TRUE) }
  afs_attach_plot(p, plot_data,
    paste0("Empirical semivariogram points with the fitted ", object$family, " model curve."),
    "categorical (Okabe-Ito)")
}

afs_kriging_xy <- function(tab) {
  xcol <- intersect(c(".afs_x", "col", "x"), names(tab))[1L]
  ycol <- intersect(c(".afs_y", "row", "y"), names(tab))[1L]
  if (is.na(xcol) || is.na(ycol))
    afs_abort("AFS_E_ARGUMENT", "Kriging predictions carry no x/y or row/col coordinates to map.")
  list(x = as.numeric(tab[[xcol]]), y = as.numeric(tab[[ycol]]),
       grid = xcol %in% c("col") || ycol %in% c("row"))
}

#' @rdname afs_autoplot
#' @param panel For kriging: `both`, `prediction`, or `sd`.
#' @export
autoplot.afs_kriging <- function(object, panel = c("both", "prediction", "sd"), ...) {
  panel <- afs_match(panel, c("both", "prediction", "sd"), "panel")
  dots <- list(...)
  dat <- tidy(object)
  xy <- afs_kriging_xy(dat)
  dat$plot_x <- xy$x; dat$plot_y <- xy$y
  unit <- afs_unit_suffix(object$coordinate_units %||% NULL)
  mk <- function(value, ttl, legend, palette) {
    p <- ggplot2::ggplot(dat, ggplot2::aes(x = plot_x, y = plot_y, fill = .data[[value]])) +
      ggplot2::geom_tile(linewidth = 0.2, colour = "grey80") +
      ggplot2::coord_equal() +
      ggplot2::labs(title = ttl,
        subtitle = paste0(object$type, " kriging; target: ", object$target,
                          "; backend: ", object$backend),
        x = paste0("x / column", unit), y = paste0("y / row", unit),
        caption = "Prediction and kriging SD use separate colour scales; never read the prediction map without the SD map.") +
      theme_afs()
    if (xy$grid) p <- p + ggplot2::scale_y_reverse()
    p <- p + if (palette == "diverging") afs_div_scale(legend, dat[[value]]) else afs_seq_scale(legend)
    afs_attach_plot(p, dat, paste0(ttl, " map over the prediction locations."), palette, wrap_width = 54L)
  }
  # Signed targets (residual/spatial process centred near zero) get the
  # zero-centred diverging scale; response predictions get sequential.
  pred_palette <- if (identical(object$target, "response")) "sequential (viridis)" else "diverging (centred at zero)"
  p_pred <- mk("prediction", afs_plot_title(dots, "Kriging prediction"), "Prediction",
               if (pred_palette == "sequential (viridis)") "sequential" else "diverging")
  p_sd <- mk("kriging_sd", "Kriging standard deviation", "Kriging SD", "sequential")
  if (panel == "prediction") return(p_pred)
  if (panel == "sd") return(p_sd)
  structure(list(plots = list(prediction = p_pred, kriging_sd = p_sd),
                 data = dat,
                 alt_text = "Two maps side by side: kriging prediction and kriging standard deviation at the same locations, each with its own colour scale."),
            class = "afs_ggpair")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_comparison <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  if (!nrow(dat)) afs_abort("AFS_E_ARGUMENT", "Comparison has no usable criterion to plot.")
  dat$criterion_label <- paste0(dat$criterion, " (", ifelse(dat$direction == "min",
                                "lower is better", "higher is better"), ")")
  dat$model <- factor(dat$model, levels = rev(unique(dat$model)))
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = delta_vs_baseline, y = model,
                                         colour = selected_or_equivalent)) +
    ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40") +
    ggplot2::geom_point(size = 3) +
    ggplot2::scale_colour_manual(name = "Selected/equivalent",
      values = c(`TRUE` = .afs_pal_cat[3L], `FALSE` = .afs_pal_cat[1L])) +
    ggplot2::facet_wrap(~criterion_label, scales = "free_x") +
    ggplot2::labs(title = afs_plot_title(dots, "Model comparison: delta vs baseline"),
      subtitle = paste0("Baseline: ", unique(dat$baseline), "; delta = candidate - baseline on each criterion's own scale"),
      x = "Delta vs baseline (criterion units)", y = "Model",
      caption = "Dashed line is the baseline (delta = 0). Criteria are point values; uncertainty in selection belongs to the bootstrap layer.") +
    theme_afs()
  afs_attach_plot(p, dat, "Delta of each candidate model against the baseline, faceted by criterion.", "categorical (Okabe-Ito)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_genetic <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  if (!"estimate" %in% names(dat) || !nrow(dat))
    afs_abort("AFS_E_ARGUMENT", "Genetic object carries no estimates to plot.")
  if (!"term_level" %in% names(dat)) dat$term_level <- dat$method %||% seq_len(nrow(dat))
  dat <- dat[order(dat$estimate), , drop = FALSE]
  dat$term_level <- factor(dat$term_level, levels = dat$term_level)
  has_int <- any(is.finite(dat$interval_lower) & is.finite(dat$interval_upper))
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = estimate, y = term_level))
  # A zero reference only when it is inside/near the estimand range (e.g.
  # centred BLUPs); for response-scale BLUE means it compresses every
  # interval into a sliver of the axis.
  rng <- range(c(dat$estimate, dat$interval_lower, dat$interval_upper), na.rm = TRUE)
  if (is.finite(rng[1L]) && rng[1L] <= 0 && rng[2L] >= 0)
    p <- p + ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40")
  if (has_int)
    p <- p + ggplot2::geom_errorbar(ggplot2::aes(xmin = interval_lower, xmax = interval_upper),
                                    orientation = "y", width = 0.25, colour = .afs_pal_cat[1L])
  p <- p + ggplot2::geom_point(size = 2.5, colour = .afs_pal_cat[1L]) +
    ggplot2::labs(title = afs_plot_title(dots, paste0(object$type, " estimates: ", object$term)),
      subtitle = if (has_int) paste0(100 * (object$level %||% 0.95), "% ",
                   unique(dat$interval_type), "; engine: ", object$engine %||% "derived")
                 else paste0("No interval stored for this estimand/engine; points only. Engine: ",
                             object$engine %||% "derived"),
      x = paste0(object$type, " estimate"), y = object$term %||% "Level",
      caption = "Intervals use plug-in covariance parameters; covariance-parameter uncertainty is not propagated (see bootstrap/Bayes layer).") +
    theme_afs()
  afs_attach_plot(p, dat, paste0("Forest plot of ", object$type, " estimates",
    if (has_int) " with intervals." else " without intervals (none stored)."),
    "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_precision <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  ycol <- intersect(c("gain_percent", "gain", "value"), names(dat))[1L]
  if (is.na(ycol)) afs_abort("AFS_E_ARGUMENT", "Precision table has no gain column to plot.")
  dat$metric_label <- dat$metric %||% seq_len(nrow(dat))
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = .data[[ycol]], y = metric_label,
                                         fill = .data[[ycol]] > 0)) +
    ggplot2::geom_col() +
    ggplot2::geom_vline(xintercept = 0, colour = "grey40") +
    ggplot2::scale_fill_manual(name = "Gain > 0",
      values = c(`TRUE` = .afs_pal_cat[3L], `FALSE` = .afs_pal_cat[6L])) +
    ggplot2::labs(title = afs_plot_title(dots, "Precision gain vs reference"),
      subtitle = "Positive gain means the candidate improves on the reference for that metric",
      x = ycol, y = "Metric",
      caption = "Point gains only; use afs_precision_boot() for the bootstrap distribution and percentile interval.") +
    theme_afs()
  afs_attach_plot(p, dat, "Precision gain by metric against the reference model.", "categorical (Okabe-Ito)")
}

afs_boot_hist <- function(values, group, title, subtitle, xlab, caption,
                          facet_scales = "free", zero_line = TRUE,
                          x_transform = "identity", x_limits = NULL) {
  dat <- data.frame(value = values, group = group, stringsAsFactors = FALSE)
  dat <- dat[is.finite(dat$value), , drop = FALSE]
  if (!nrow(dat)) afs_abort("AFS_E_ARGUMENT", "No finite bootstrap draws are stored to plot; the distribution is not invented.")
  med <- stats::aggregate(value ~ group, data = dat, FUN = stats::median)
  names(med)[2L] <- "median"
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = value)) +
    ggplot2::geom_histogram(bins = 30L, fill = .afs_pal_cat[1L], colour = "white", linewidth = 0.2)
  if (isTRUE(zero_line))
    p <- p + ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40")
  p <- p +
    ggplot2::geom_vline(data = med, ggplot2::aes(xintercept = median),
                        colour = .afs_pal_cat[6L], linewidth = 0.9) +
    ggplot2::facet_wrap(~group, scales = facet_scales)
  if (identical(x_transform, "pseudo_log"))
    p <- p + ggplot2::scale_x_continuous(transform = "pseudo_log")
  if (!is.null(x_limits))
    p <- p + ggplot2::coord_cartesian(xlim = x_limits)
  p <- p +
    ggplot2::labs(title = title, subtitle = subtitle, x = xlab, y = "Bootstrap replicates",
                  caption = caption) +
    theme_afs()
  afs_attach_plot(p, dat, paste0("Histogram of bootstrap draws: ", title, "."),
                  "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_precision_bootstrap <- function(object, ...) {
  dots <- list(...)
  draws <- as.data.frame(object$draws %||% data.frame())
  if (!nrow(draws) || !"gain_percent" %in% names(draws))
    afs_abort("AFS_E_ARGUMENT", "Precision bootstrap object stores no gain draws to plot.")
  group <- paste0(draws$metric %||% "gain", " | DGP: ", draws$dgp %||% object$dgp)
  afs_boot_hist(draws$gain_percent, group,
    afs_plot_title(dots, "Bootstrap distribution of precision gain"),
    paste0("B = ", object$B, "; successful = ", object$n_success,
           "; 95% percentile interval and frequency_gain_positive are in tidy()"),
    "Gain (%)",
    "Orange line: bootstrap median. Dashed line: zero gain. Frequencies are bootstrap frequencies, not posterior probabilities.")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_rank_bootstrap <- function(object, ...) {
  dots <- list(...)
  draws <- as.data.frame(object$draws %||% data.frame())
  if (nrow(draws) && "rank" %in% names(draws)) {
    return(afs_boot_hist(draws$rank, as.character(draws$level),
      afs_plot_title(dots, paste0("Bootstrap rank distribution: ", object$term)),
      paste0("B = ", object$B, "; successful = ", object$n_success,
             "; lower rank is better; frequency_top_k is in tidy(type = 'top_k')"),
      "Rank", "Orange line: bootstrap median rank per level. All panels share the rank scale.",
      facet_scales = "free_y", zero_line = FALSE,
      x_limits = c(1, max(draws$rank, na.rm = TRUE))))
  }
  dat <- tidy(object)
  if (!nrow(dat)) afs_abort("AFS_E_ARGUMENT", "Rank bootstrap stores neither draws nor a summary to plot (all replicates may have failed).")
  dat$level <- factor(dat$level, levels = dat$level[order(dat$mean_rank, decreasing = TRUE)])
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = mean_rank, y = level)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = interval_lower, xmax = interval_upper),
                           orientation = "y", width = 0.25, colour = .afs_pal_cat[1L]) +
    ggplot2::geom_point(size = 2.5, colour = .afs_pal_cat[1L]) +
    ggplot2::labs(title = afs_plot_title(dots, "Bootstrap mean rank (95% percentile interval)"),
      x = "Mean rank (lower is better)", y = object$term %||% "Level") + theme_afs()
  afs_attach_plot(p, dat, "Bootstrap mean rank per level with 95% percentile interval.", "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_model_bootstrap <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  if (!nrow(dat)) afs_abort("AFS_E_ARGUMENT", "Model bootstrap stores no selection frequencies to plot.")
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = selection_frequency, y = candidate, fill = dgp)) +
    ggplot2::geom_col(position = "dodge") +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = pmax(0, selection_frequency - 1.96 * selection_mcse),
                                        xmax = pmin(1, selection_frequency + 1.96 * selection_mcse)),
                           orientation = "y", width = 0.25) +
    ggplot2::scale_x_continuous(limits = c(0, 1)) +
    ggplot2::labs(title = afs_plot_title(dots, "Bootstrap model-selection frequency"),
      subtitle = paste0("B = ", object$B, "; compared = ", object$n_compared,
                        "; error bars are +/- 1.96 MCSE"),
      x = "Selection frequency (bootstrap, not posterior probability)", y = "Candidate",
      fill = "DGP",
      caption = "Selection = membership in the non-dominated/equivalent set; frequencies within a DGP can sum to more than one.") +
    theme_afs()
  nlev <- length(unique(dat$dgp))
  p <- p + ggplot2::scale_fill_manual(values = rep(.afs_pal_cat, length.out = max(nlev, 1L)))
  afs_attach_plot(p, dat, "Bootstrap selection frequency per candidate and DGP, with MCSE error bars.", "categorical (Okabe-Ito)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_bootstrap <- function(object, ...) {
  dots <- list(...)
  draws <- as.data.frame(object$draws %||% data.frame())
  if (nrow(draws) && any(c("nugget", "psill", "range") %in% names(draws))) {
    ok <- if ("status" %in% names(draws)) draws$status == "ok" else rep(TRUE, nrow(draws))
    rows <- list()
    for (par in intersect(c("nugget", "psill", "range", "shape"), names(draws))) {
      rows[[length(rows) + 1L]] <- data.frame(
        value = as.numeric(draws[[par]][ok]),
        group = paste0(draws$candidate[ok] %||% "candidate", " | ", par),
        stringsAsFactors = FALSE)
    }
    long <- do.call(rbind, rows)
    return(afs_boot_hist(long$value, long$group,
      afs_plot_title(dots, "Bootstrap distribution of variogram parameters"),
      paste0("B = ", object$B, "; successful = ", object$n_success,
             "; 95% percentile intervals are in tidy()"),
      "Parameter value (pseudo-log scale)",
      "Orange line: bootstrap median. Pseudo-log x scale: boundary/weak-identification replicates (e.g. very large range) remain visible without compressing the bulk; exact values are in tidy()/draws.",
      x_transform = "pseudo_log"))
  }
  dat <- tidy(object)
  if (!nrow(dat))
    afs_abort("AFS_E_ARGUMENT", "This bootstrap object stores no distributional summary to plot; only replicate accounting is available (see glance()).")
  if ("selection_frequency_attempted" %in% names(dat)) {
    p <- ggplot2::ggplot(dat, ggplot2::aes(x = selection_frequency_attempted,
                                           y = candidate, fill = dgp_family)) +
      ggplot2::geom_col(position = "dodge") +
      ggplot2::scale_x_continuous(limits = c(0, 1)) +
      ggplot2::labs(title = afs_plot_title(dots, "Bootstrap candidate-selection frequency"),
        x = "Selection frequency over attempted replicates", y = "Candidate", fill = "DGP family") +
      theme_afs() +
      ggplot2::scale_fill_manual(values = rep(.afs_pal_cat,
        length.out = max(length(unique(dat$dgp_family)), 1L)))
    return(afs_attach_plot(p, dat, "Bootstrap selection frequency per candidate.", "categorical (Okabe-Ito)"))
  }
  afs_abort("AFS_E_ARGUMENT", "No plottable bootstrap distribution is stored in this object.")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_bayes <- function(object, ...) {
  dots <- list(...)
  post <- object$posterior %||% list()
  # Rho-grid posterior: marginal densities from the stored grid weights.
  if (is.data.frame(post$grid) && nrow(post$grid) &&
      all(c("rho_row", "rho_col", "posterior_weight") %in% names(post$grid))) {
    grid <- as.data.frame(post$grid)
    rows <- list()
    for (par in c("rho_row", "rho_col")) {
      agg <- stats::aggregate(grid$posterior_weight, by = list(value = grid[[par]]), FUN = sum)
      names(agg) <- c("value", "weight")
      agg$parameter <- par
      rows[[length(rows) + 1L]] <- agg
    }
    dat <- do.call(rbind, rows)
    dat$parameter <- factor(dat$parameter, levels = c("rho_row", "rho_col"))
    p <- ggplot2::ggplot(dat, ggplot2::aes(x = value, y = weight, colour = parameter)) +
      ggplot2::geom_line(linewidth = 1) + ggplot2::geom_point(size = 1.5) +
      ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40") +
      ggplot2::scale_colour_manual(values = .afs_pal_cat[1:2]) +
      ggplot2::labs(title = afs_plot_title(dots, "Posterior marginals: AR1xAR1 correlations"),
        subtitle = paste0("Engine: ", object$engine, "; 95% credible intervals are in tidy(); priors are in $priors"),
        x = "rho", y = "Posterior weight (grid marginal)", colour = "Parameter",
        caption = "Finite-grid integration: mass on a grid edge is a truncation warning, not evidence.") +
      theme_afs()
    return(afs_attach_plot(p, dat, "Posterior marginal weights for rho_row and rho_col over the integration grid.", "categorical (Okabe-Ito)"))
  }
  # MCMC samples: histograms per parameter.
  samples <- post$samples %||% NULL
  if (is.list(samples) && length(samples) && is.matrix(samples[[1L]])) {
    mat <- do.call(rbind, samples[vapply(samples, is.matrix, logical(1))])
    if (ncol(mat) > 12L) mat <- mat[, seq_len(12L), drop = FALSE]
    long <- data.frame(value = as.numeric(mat),
                       parameter = rep(colnames(mat) %||% paste0("par", seq_len(ncol(mat))),
                                       each = nrow(mat)), stringsAsFactors = FALSE)
    p <- ggplot2::ggplot(long, ggplot2::aes(x = value)) +
      ggplot2::geom_histogram(bins = 30L, fill = .afs_pal_cat[1L], colour = "white", linewidth = 0.2) +
      ggplot2::facet_wrap(~parameter, scales = "free") +
      ggplot2::labs(title = afs_plot_title(dots, "Posterior draws"),
        subtitle = paste0("Engine: ", object$engine, "; max R-hat ",
          signif(object$diagnostics$max_rhat %||% NA_real_, 4), "; min ESS ",
          signif(object$diagnostics$min_ess %||% NA_real_, 4),
          "; gate passed: ", isTRUE(object$diagnostics$gate_passed)),
        x = "Parameter value", y = "Draws",
        caption = "Do not report posterior summaries as converged when the R-hat/ESS gate failed.") +
      theme_afs()
    return(afs_attach_plot(p, long, "Histograms of posterior draws per parameter.", "categorical (single hue)"))
  }
  dat <- tidy(object)
  if (!nrow(dat))
    afs_abort("AFS_E_ARGUMENT", "Bayesian object stores no posterior summary, grid or draws to plot.")
  dat <- dat[order(dat$estimate), , drop = FALSE]
  dat$parameter <- factor(dat$parameter, levels = dat$parameter)
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = estimate, y = parameter)) +
    ggplot2::geom_vline(xintercept = 0, linetype = "dashed", colour = "grey40") +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = interval_lower, xmax = interval_upper),
                           orientation = "y", width = 0.25, colour = .afs_pal_cat[1L]) +
    ggplot2::geom_point(size = 2.5, colour = .afs_pal_cat[1L]) +
    ggplot2::labs(title = afs_plot_title(dots, "Posterior summary (95% credible interval)"),
      subtitle = paste0("Engine: ", object$engine, "; approximation: ",
                        object$approximation$type %||% "backend_native"),
      x = "Posterior mean", y = "Parameter") + theme_afs()
  afs_attach_plot(p, dat, "Posterior means with 95% credible intervals.", "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_power <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  dat$mcse_lower <- dat$estimate - 1.96 * dat$mcse
  dat$mcse_upper <- dat$estimate + 1.96 * dat$mcse
  dat$metric <- factor(dat$metric, levels = dat$metric)
  # Metrics live on different scales/units (power, RMSE, bias, SED,
  # failure rate): one shared axis misleads, so each gets its own panel.
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = estimate, y = 1)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = mcse_lower, xmax = mcse_upper),
                           orientation = "y", width = 0.25, colour = .afs_pal_cat[1L]) +
    ggplot2::geom_point(size = 2.5, colour = .afs_pal_cat[1L]) +
    ggplot2::facet_wrap(~metric, scales = "free_x", ncol = 1L) +
    ggplot2::labs(title = afs_plot_title(dots, paste0("Operating characteristics: ", object$target)),
      subtitle = paste0("alpha = ", object$alpha, "; n_sim = ", object$n_sim,
                        "; successful = ", object$n_success,
                        "; failure rate = ", signif(object$failure_rate, 4)),
      x = "Estimate (+/- 1.96 MCSE, simulation uncertainty only; each panel has its own scale)", y = NULL,
      caption = paste0("Coverage is nominal at level 1 - alpha = ", 1 - (object$alpha %||% NA_real_),
                       " when present. Denominators are declared per row in tidy().")) +
    theme_afs() +
    ggplot2::theme(axis.text.y = ggplot2::element_blank(),
                   axis.ticks.y = ggplot2::element_blank(),
                   strip.text = ggplot2::element_text(face = "bold", hjust = 0))
  afs_attach_plot(p, dat, "Operating-characteristic estimates with Monte Carlo standard error bars.", "categorical (single hue)")
}

#' @rdname afs_autoplot
#' @export
autoplot.afs_design_evaluation <- function(object, ...) {
  dots <- list(...)
  dat <- tidy(object)
  if (!nrow(dat)) afs_abort("AFS_E_ARGUMENT", "Design evaluation stores no metric summary to plot.")
  p <- ggplot2::ggplot(dat, ggplot2::aes(x = estimate, y = candidate_id, colour = candidate_id)) +
    ggplot2::geom_errorbar(ggplot2::aes(xmin = interval_lower, xmax = interval_upper),
                           orientation = "y", width = 0.25) +
    ggplot2::geom_point(size = 2.5) +
    ggplot2::facet_wrap(~metric, scales = "free_x") +
    ggplot2::labs(title = afs_plot_title(dots, "Future-design evaluation (estimate +/- 1.96 MCSE)"),
      subtitle = paste0("Paired truth: ", isTRUE(object$paired_truth),
                        "; truth states per candidate: ", object$n_sim),
      x = "Metric estimate (Monte Carlo interval)", y = "Candidate design",
      caption = "Error bars are Monte Carlo uncertainty only; they do not include truth-state misspecification.") +
    theme_afs() + ggplot2::theme(legend.position = "none")
  nlev <- length(unique(dat$candidate_id))
  if (nlev > 12L) afs_warn("AFS_W_PALETTE_LEVELS",
    "More than 12 candidate designs: colours repeat; candidate identity is on the axis, not in colour alone.")
  p <- p + ggplot2::scale_colour_manual(values = rep(.afs_pal_cat, length.out = max(nlev, 1L)))
  afs_attach_plot(p, dat, "Design-evaluation metric estimates per candidate with Monte Carlo error bars, faceted by metric.", "categorical (Okabe-Ito)")
}

# plot() methods draw the autoplot and return it invisibly -------------------
afs_plot_method <- function(x, ...) {
  p <- autoplot(x, ...)
  print(p)
  invisible(p)
}
#' @export
plot.afs_variogram <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_vgm_fit <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_kriging <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_comparison <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_genetic <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_precision <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_precision_bootstrap <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_rank_bootstrap <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_model_bootstrap <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_bootstrap <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_bayes <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_power <- function(x, ...) afs_plot_method(x, ...)
#' @export
plot.afs_design_evaluation <- function(x, ...) afs_plot_method(x, ...)
