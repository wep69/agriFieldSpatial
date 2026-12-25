# Fase 2 (presentation): plots, tidy/glance, print, report.
fase2_wheat <- function() {
  data(afs_wheat_grid, envir = environment())
  afs_data(afs_wheat_grid, "yield", "plot_id", row = "row", col = "col",
           block = "block", genotype = "genotype")
}

test_that("declared palettes are colourblind-safe sets with a neutral centre", {
  pal <- afs_palettes()
  expect_named(pal, c("sequential", "diverging", "categorical"))
  expect_equal(pal$diverging[4], "#F7F7F7")
  expect_length(pal$categorical, 12L)
})

test_that("field map: missing legend entry, >12 categorical warning, show_design overlay", {
  d <- data.frame(plot = 1:6, row = c(1, 1, 1, 2, 2, 3), col = c(1, 2, 3, 1, 3, 1),
                  block = rep(1:2, each = 3), trt = rep(c("A", "B", "C"), 2), y = 1:6)
  x <- afs_data(d, "y", "plot", row = "row", col = "col", block = "block", treatment = "trt")
  p <- afs_field_map(x, fill = "trt")
  expect_true("missing" %in% levels(attr(p, "afs_plot_data")$.afs_fill))
  expect_true(nzchar(attr(p, "afs_alt_text")))
  # show_design overlays block labels: one extra text layer vs FALSE
  p_off <- afs_field_map(x, fill = "trt", show_design = FALSE)
  expect_gt(length(p$layers), length(p_off$layers))
  big <- data.frame(plot = 1:30, row = rep(1:5, each = 6), col = rep(1:6, 5),
                    g = paste0("G", 1:30), y = rnorm(30))
  xb <- afs_data(big, "y", "plot", row = "row", col = "col", genotype = "g")
  expect_warning(afs_field_map(xb, fill = "g"), class = "AFS_W_PALETTE_LEVELS")
})

test_that("heatmap statistic='mean' is real and errors without a grouping role", {
  d <- data.frame(plot = 1:9, row = rep(1:3, each = 3), col = rep(1:3, 3),
                  trt = rep(letters[1:3], 3), y = as.numeric(1:9))
  x <- afs_data(d, "y", "plot", row = "row", col = "col", treatment = "trt")
  pv <- afs_heatmap(x, "y", statistic = "value")
  pm <- afs_heatmap(x, "y", statistic = "mean")
  expect_false(isTRUE(all.equal(attr(pv, "afs_heatmap_data")$value_raw,
                                attr(pm, "afs_heatmap_data")$value_display)))
  expect_equal(attr(pm, "afs_heatmap_data")$value_display,
               as.numeric(tapply(d$y, d$trt, mean)[d$trt]))
  x2 <- afs_data(d, "y", "plot", row = "row", col = "col")
  expect_error(afs_heatmap(x2, "y", statistic = "mean"), class = "AFS_E_ARGUMENT")
  # centred heatmap: diverging scale symmetric about zero
  pc <- afs_heatmap(x, "y", scale = "center")
  lim <- ggplot2::ggplot_build(pc)$plot$scales$scales[[1]]$limits
  expect_equal(lim[1], -lim[2])
  expect_match(attr(pc, "afs_palette"), "diverging")
})

test_that("residual map uses zero-centred diverging scale", {
  d <- data.frame(plot = 1:12, block = rep(1:3, each = 4), row = rep(1:3, each = 4),
                  col = rep(1:4, 3), trt = rep(letters[1:4], 3),
                  y = c(4, 5, 6, 7, 5, 6, 7, 8, 4.5, 5.4, 6.7, 7.4))
  x <- afs_data(d, "y", "plot", row = "row", col = "col", block = "block", treatment = "trt")
  m <- afs_fit_classical(y ~ block + trt, x)
  p <- afs_residual_map(m)
  lim <- ggplot2::ggplot_build(p)$plot$scales$scales[[1]]$limits
  expect_equal(lim[1], -lim[2])
  expect_true(nzchar(p$labels$title))
})

test_that("variogram/fit/kriging autoplot + tidy carry bin bounds and intervals", {
  x <- fase2_wheat()
  m <- afs_fit_classical(yield ~ block + genotype, x)
  v <- afs_variogram(m, n_lags = 8)
  tv <- tidy(v)
  expect_true(all(c("bin_lower", "bin_upper") %in% names(tv)))
  expect_false(any(c("lower", "upper") %in% names(tv)))
  pv <- autoplot(v)
  expect_s3_class(pv, "ggplot")
  expect_true(nzchar(attr(pv, "afs_alt_text")))
  f <- afs_variogram_fit(v, family = "exponential", method = "wls")
  pf <- autoplot(f)
  expect_s3_class(pf, "ggplot")
  expect_true(all(c("term", "estimate", "interval_type") %in% names(tidy(f))))
  expect_equal(glance(f)$family, "exponential")
  k <- afs_krige(m, f, newdata = data.frame(row = c(2.5, 5.5), col = c(3.5, 8.5)),
                 backend = "native")
  tk <- tidy(k)
  expect_true(all(c("kriging_sd", "interval_lower", "interval_upper",
                    "interval_level", "interval_type", "interval_source") %in% names(tk)))
  expect_true(all(tk$interval_lower < tk$prediction & tk$prediction < tk$interval_upper))
  pk <- autoplot(k)
  expect_s3_class(pk, "afs_ggpair")
  expect_named(pk$plots, c("prediction", "kriging_sd"))
  expect_s3_class(autoplot(k, panel = "sd"), "ggplot")
})

test_that("comparison/genetic autoplot and tidy label delta, direction, interval", {
  x <- fase2_wheat()
  m0 <- afs_fit_classical(yield ~ block + genotype, x)
  m1 <- afs_fit_classical(yield ~ genotype, x)
  cmp <- afs_compare(base = m0, reduced = m1, criteria = "residual_variance",
                     baseline = "base")
  tc <- tidy(cmp)
  expect_true(all(c("delta_vs_baseline", "direction", "baseline") %in% names(tc)))
  expect_equal(tc$delta_vs_baseline[tc$model == "base"], 0)
  expect_s3_class(autoplot(cmp), "ggplot")
  g <- afs_blue(m0, "genotype")
  tg <- tidy(g)
  expect_true(all(c("term_level", "interval_lower", "interval_upper",
                    "interval_level", "interval_type", "interval_source") %in% names(tg)))
  expect_equal(unique(tg$interval_level), 0.95)
  expect_s3_class(autoplot(g), "ggplot")
  out <- capture.output(print(g, n = 3))
  expect_true(any(grepl("interval level=0.95", out)))
  expect_true(any(grepl("showing 3 of", out)))
})

test_that("bootstrap/Bayes/power/design presentation uses frequency and MCSE labels", {
  pb <- structure(list(method = "parametric", B = 20L, n_attempted = 20L,
    n_success = 19L, n_failed = 1L, failure_rate = 0.05, dgp = "candidate",
    draws = tibble::tibble(metric = "sed", dgp = "candidate",
                           gain_percent = rnorm(19, 5, 2)),
    summary = tibble::tibble(dgp = "candidate", metric = "sed", median = 5,
      lower = 1, upper = 9, frequency_gain_positive = 0.9,
      probability_gain_positive = 0.9)),
    class = "afs_precision_bootstrap")
  tp <- tidy(pb)
  expect_equal(tp$frequency_gain_positive, tp$probability_gain_positive)
  expect_equal(tp$interval_level, 0.95)
  expect_match(tp$interval_type, "percentile bootstrap")
  expect_s3_class(autoplot(pb), "ggplot")
  out <- capture.output(print(pb))
  expect_true(any(grepl("frequency_gain_positive is a bootstrap frequency", out)))

  rb <- structure(list(method = "parametric", B = 10L, n_attempted = 10L,
    n_success = 10L, n_failed = 0L, failure_rate = 0, term = "genotype",
    draws = tibble::tibble(level = rep(c("A", "B"), each = 10),
                           rank = rep(1:2, each = 10), estimate = rnorm(20)),
    summary = tibble::tibble(level = c("A", "B"), mean_rank = c(1.2, 1.8),
      rank_lower = c(1, 1), rank_upper = c(2, 2)),
    top_k = tibble::tibble(level = c("A", "B"), k = 1L,
      frequency_top_k = c(0.8, 0.2), probability_top_k = c(0.8, 0.2))),
    class = "afs_rank_bootstrap")
  expect_equal(tidy(rb, type = "top_k")$frequency_top_k, c(0.8, 0.2))
  expect_true("interval_lower" %in% names(tidy(rb)))
  expect_s3_class(autoplot(rb), "ggplot")

  bayes <- structure(list(engine = "INLA", role = "ar1xar1",
    approximation = list(type = "grid"), priors = list(rho = c(0, 0.4)),
    posterior = list(rho_summary = tibble::tibble(
      parameter = c("rho_row", "rho_col"), mean = c(0.4, 0.2),
      q025 = c(0.1, -0.1), q975 = c(0.7, 0.5))),
    diagnostics = list(max_rhat = NA_real_, min_ess = NA_real_)),
    class = c("afs_bayes", "afs_bayes_INLA"))
  tb <- tidy(bayes)
  expect_match(unique(tb$interval_type), "credible")
  expect_s3_class(autoplot(bayes), "ggplot")
  out <- capture.output(print(bayes))
  expect_true(any(grepl("95% credible", out)))

  pw <- structure(list(target = "test", alpha = 0.05, n_sim = 100L,
    n_success = 98L, failure_rate = 0.02,
    summary = tibble::tibble(metric = c("power_or_type1", "coverage"),
      estimate = c(0.8, 0.94), mcse = c(0.04, 0.024),
      n_success = c(98L, 98L), n_attempted = c(100L, 100L))),
    class = "afs_power")
  expect_equal(tidy(pw)$interval_level[2], 0.95)
  expect_s3_class(autoplot(pw), "ggplot")
  out <- capture.output(print(pw))
  expect_true(any(grepl("alpha=0.05", out)))

  ev <- structure(list(summary = tibble::tibble(candidate_id = c("A", "B"),
      power = c(.8, .85), power_mcse = c(.03, .03),
      n_attempted = c(100L, 100L), n_success = c(99L, 100L)),
    metrics = "power", paired_truth = TRUE, n_sim = 100L),
    class = "afs_design_evaluation")
  te <- tidy(ev)
  expect_true(all(te$interval_lower < te$estimate & te$estimate < te$interval_upper))
  expect_match(unique(te$interval_type), "Monte Carlo")
  expect_s3_class(autoplot(ev), "ggplot")
})

test_that("print declares truncation and honours digits", {
  x <- fase2_wheat()
  m <- afs_fit_classical(yield ~ block + genotype, x)
  v <- suppressWarnings(afs_variogram(m, n_lags = 14))
  out <- capture.output(print(v, n = 5))
  expect_true(any(grepl("showing 5 of", out)))
  expect_true(any(grepl("bin_lower", out)))
  out_all <- capture.output(print(v, n = Inf))
  expect_false(any(grepl("showing", out_all)))
  out_d <- capture.output(print(m, digits = 2))
  expect_true(any(grepl("convergence:", out_d)))
})

test_that("report: sections validated/honoured, real tables, embedded figure, teaching warning", {
  ev <- structure(list(summary = tibble::tibble(candidate_id = c("A", "B"),
      power = c(.8, .85), power_mcse = c(.03, .03),
      n_attempted = c(100L, 100L), n_success = c(99L, 100L)),
    metrics = "power", paired_truth = TRUE, n_sim = 100L,
    routing_log = tibble::tibble(step = "demo")),
    class = "afs_design_evaluation")
  expect_error(afs_report(ev, file = tempfile(fileext = ".md"),
                          sections = "nonexistent_section_xyz"),
               class = "AFS_E_ARGUMENT")
  f <- tempfile(fileext = ".md")
  man <- afs_report(ev, file = f, sections = c("table", "figure"))
  txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
  expect_match(txt, "\\| candidate_id \\| metric \\|", fixed = FALSE)
  expect_match(txt, "data:image/png;base64,", fixed = TRUE)
  expect_false(grepl("## Session", txt, fixed = TRUE))
  expect_false(grepl("capture.output", txt, fixed = TRUE))
  expect_equal(man$sections, c("table", "figure"))
  expect_true(nzchar(man$figure_alt))

  # Teaching warning for a non-workflow class derived from teaching data
  x <- fase2_wheat()
  m0 <- afs_fit_classical(yield ~ block + genotype, x)
  m1 <- afs_fit_classical(yield ~ genotype, x)
  cmp <- afs_compare(base = m0, reduced = m1, criteria = "residual_variance",
                     baseline = "base")
  f2 <- tempfile(fileext = ".md")
  man2 <- afs_report(cmp, file = f2, sections = "table")
  txt2 <- paste(readLines(f2, warn = FALSE), collapse = "\n")
  expect_true(man2$teaching)
  expect_match(txt2, "Teaching/simulation data", fixed = TRUE)
  expect_match(txt2, "delta_vs_baseline", fixed = TRUE)
})

test_that("report supports bootstrap/Bayes/kriging/genetic/power classes in md", {
  objs <- list(
    structure(list(method = "parametric", B = 5L, n_attempted = 5L, n_success = 5L,
      n_failed = 0L, failure_rate = 0, dgp = "candidate",
      draws = tibble::tibble(metric = "sed", dgp = "candidate", gain_percent = 1:5),
      summary = tibble::tibble(dgp = "candidate", metric = "sed", median = 3,
        lower = 1, upper = 5, frequency_gain_positive = 1,
        probability_gain_positive = 1)), class = "afs_precision_bootstrap"),
    structure(list(engine = "INLA", role = "ar1xar1", approximation = list(type = "grid"),
      priors = list(), posterior = list(rho_summary = tibble::tibble(
        parameter = "rho_row", mean = .4, q025 = .1, q975 = .7)),
      diagnostics = list()), class = c("afs_bayes", "afs_bayes_INLA")),
    structure(list(estimates = tibble::tibble(level = c("A", "B"), estimate = c(5, 6),
        se = c(.2, .3), lower = c(4.6, 5.4), upper = c(5.4, 6.6)),
      term = "genotype", type = "BLUE", engine = "classical", level = 0.95),
      class = "afs_genetic"),
    structure(list(target = "test", alpha = 0.05, n_sim = 10L, n_success = 10L,
      failure_rate = 0, summary = tibble::tibble(metric = "power_or_type1",
        estimate = .8, mcse = .1, n_success = 10L, n_attempted = 10L)),
      class = "afs_power"))
  for (o in objs) {
    f <- tempfile(fileext = ".md")
    man <- afs_report(o, file = f, sections = c("summary", "table", "figure",
                                                "reproducibility"))
    txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
    expect_true(file.exists(f))
    expect_match(txt, "data:image/png;base64,", fixed = TRUE)
    expect_match(txt, "No call is stored", fixed = TRUE)
    expect_false(man$recomputed)
  }
  # include_code with a supplied call
  f <- tempfile(fileext = ".md")
  afs_report(objs[[3]], file = f, sections = "reproducibility",
             call = quote(afs_blue(m, "genotype")))
  expect_match(paste(readLines(f, warn = FALSE), collapse = "\n"),
               "afs_blue", fixed = TRUE)
})

test_that("report html/docx embed the figure when rmarkdown is available", {
  skip_if_not_installed("rmarkdown")
  skip_if_not(rmarkdown::pandoc_available())
  ev <- structure(list(summary = tibble::tibble(candidate_id = c("A", "B"),
      power = c(.8, .85), power_mcse = c(.03, .03),
      n_attempted = c(100L, 100L), n_success = c(99L, 100L)),
    metrics = "power", paired_truth = TRUE, n_sim = 100L,
    routing_log = tibble::tibble(step = "demo")),
    class = "afs_design_evaluation")
  for (fmt in c("html", "docx")) {
    f <- tempfile(fileext = paste0(".", fmt))
    man <- afs_report(ev, file = f, format = fmt, sections = c("table", "figure"))
    expect_true(file.exists(man$file))
    expect_gt(file.info(man$file)$size, 5000)
  }
})
