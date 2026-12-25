#' Generate a reproducible report from an existing analysis object
#'
#' Reporting extracts already-computed values and never refits an analytical
#' model. Tables are real Markdown tables built from [tidy()]/stored summary
#' tables (never `capture.output()` of a printed tibble, so column names are
#' never abbreviated by the terminal width), and a figure is embedded
#' (PNG, with alternative text and the plotted data summarised in the table
#' section) whenever the source object carries plottable data. Markdown
#' embeds the figure as a data URI; HTML/DOCX are renderings of the same
#' frozen Markdown via `rmarkdown`.
#'
#' @param x A supported result object: `afs_workflow`, `afs_comparison`,
#'   `afs_model`, `afs_design_evaluation`, `afs_design_recommendation`,
#'   bootstrap objects (`afs_bootstrap`, `afs_precision_bootstrap`,
#'   `afs_rank_bootstrap`, `afs_model_bootstrap`), `afs_bayes`, `afs_kriging`,
#'   `afs_genetic`, `afs_power`, `afs_variogram`, `afs_vgm_fit`, or
#'   `afs_precision`.
#' @param file Output path; when `NULL`, a deterministic name in the working
#'   directory is chosen.
#' @param format `md`, `html`, or `docx`.
#' @param sections `"recommended"` (default set for the class) or explicit
#'   section names. Known sections: `summary`, `table`, `figure`,
#'   `provenance`, `routing`, `reproducibility`, `session`, `boundary`, plus
#'   class-specific `settings`, `validation`, `comparison`, `failures`,
#'   `diagnostics`, `uncertainty`, `estimates`. An unknown section is an
#'   error listing the available sections; requested sections are honoured
#'   exactly (the teaching-data warning, when it applies, is always shown).
#' @param include_code Include the stored/supplied call and provenance
#'   metadata. When the object stores no call, that absence is declared and
#'   the source class/hash provenance is reported instead of invented code.
#'   A call can be supplied via `...$call`.
#' @param include_routing Include routing/decision logs.
#' @param include_session Include R/package session metadata.
#' @param ... Optional `title`, `call`, and `digits` (significant digits in
#'   tables, default 6).
#' @return Invisibly returns an `afs_report_manifest`; the report path is
#'   stored in `$file`, with `$sections`, `$teaching` and `$figure_alt`.
#' @examples
#' ev <- structure(list(summary=tibble::tibble(candidate_id=c("A","B"),power=c(.8,.85),power_mcse=c(.03,.03),sed=c(.4,.45),sed_mcse=c(.02,.02),n_attempted=c(100L,100L),n_success=c(99L,100L)),metrics=c("power","sed"),paired_truth=TRUE,n_sim=100,routing_log=tibble::tibble(step="demo")),class="afs_design_evaluation")
#' afs_report(ev,file=tempfile(fileext=".md"),format="md")
#' cmp <- structure(list(table=tibble::tibble(model=c("baseline","spatial"),engine=c("classical","native"),convergence=c(TRUE,TRUE),aicc=c(100,96)),selected="spatial",criteria_used="aicc",directions=c(aicc="min"),baseline="baseline",routing_log=tibble::tibble(step="compare")),class="afs_comparison")
#' afs_report(cmp,file=tempfile(fileext=".md"),sections=c("table","figure"))
#' \dontrun{afs_report(ev,file="design_evaluation.docx",format="docx")}
#' @export
afs_report <- function(x, file = NULL, format = c("md", "html", "docx"),
                       sections = "recommended", include_code = TRUE,
                       include_routing = TRUE, include_session = TRUE, ...) {
  format <- afs_match(format, c("md", "html", "docx"), "format")
  afs_assert_flag(include_code, "include_code")
  afs_assert_flag(include_routing, "include_routing")
  afs_assert_flag(include_session, "include_session")
  supported <- inherits(x, c("afs_workflow", "afs_comparison",
    "afs_design_evaluation", "afs_design_recommendation", "afs_bootstrap",
    "afs_precision_bootstrap", "afs_rank_bootstrap", "afs_model_bootstrap",
    "afs_bayes", "afs_kriging", "afs_genetic", "afs_power", "afs_variogram",
    "afs_vgm_fit", "afs_precision")) || afs_is_model(x)
  if (!supported) afs_abort("AFS_E_MODEL_COMPARISON",
    "The source object does not contain a supported report contract; report components will not be invented.")
  dots <- list(...)
  title <- as.character(dots$title %||% "agriFieldSpatial scientific analysis report")[1L]
  digits <- as.integer(dots$digits %||% 6L)
  available <- afs_report_sections(x)
  if (identical(sections, "recommended")) {
    chosen <- available$recommended
  } else {
    sections <- as.character(sections)
    unknown <- setdiff(sections, available$all)
    if (length(unknown)) afs_abort("AFS_E_ARGUMENT", paste0(
      "Unknown report section(s): ", paste(unknown, collapse = ", "),
      ". Available sections for this object: ", paste(available$all, collapse = ", "),
      " (or \"recommended\")."))
    chosen <- sections
  }
  if (!include_routing) chosen <- setdiff(chosen, "routing")
  if (!include_session) chosen <- setdiff(chosen, "session")
  if (!include_code) chosen <- setdiff(chosen, "reproducibility")

  basefile <- file %||% file.path(getwd(), paste0("agriFieldSpatial_report.", format))
  ext <- tolower(tools::file_ext(basefile))
  if (!identical(ext, format)) basefile <- paste0(tools::file_path_sans_ext(basefile), ".", format)
  dir.create(dirname(normalizePath(basefile, mustWork = FALSE)), recursive = TRUE, showWarnings = FALSE)

  teaching <- afs_teaching_provenance(x)
  lines <- c(paste0("# ", title), "",
    paste0("Generated by `agriFieldSpatial` ", afs_pkg_version(),
           " from an already-computed `", paste(class(x), collapse = "/"), "` object."), "",
    "**No analytical estimator was rerun to create this report.**", "")
  if (teaching) lines <- c(lines,
    "> **Teaching/simulation data:** this object derives from frozen simulated teaching data. Numerical values are not field evidence and must not be interpreted as agronomic findings.", "")

  figure_alt <- NA_character_
  for (sec in chosen) {
    block <- afs_report_section(x, sec, format, digits, dots, teaching)
    if (sec == "figure") figure_alt <- attr(block, "alt") %||% NA_character_
    lines <- c(lines, block)
  }

  mdfile <- if (format == "md") basefile else tempfile(fileext = ".Rmd")
  writeLines(lines, mdfile, useBytes = TRUE)
  final <- basefile
  if (format != "md") {
    if (!requireNamespace("rmarkdown", quietly = TRUE) || !requireNamespace("knitr", quietly = TRUE))
      afs_abort("AFS_E_BACKEND_CAPABILITY", paste0(
        "Rich report format `", format, "` requires optional packages `rmarkdown` and `knitr`."))
    yaml <- c("---", paste0("title: \"", gsub('"', '\\\\"', title), "\""),
              paste0("output: ", if (format == "html") "html_document" else "word_document"), "---", "")
    body <- readLines(mdfile, warn = FALSE)
    writeLines(c(yaml, body), mdfile, useBytes = TRUE)
    outdir <- dirname(normalizePath(basefile, mustWork = FALSE))
    rendered <- tryCatch(
      rmarkdown::render(mdfile, output_file = basename(basefile), output_dir = outdir,
                        quiet = TRUE, envir = new.env(parent = globalenv())),
      error = function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",
        paste0("Report rendering failed: ", conditionMessage(e))))
    final <- normalizePath(rendered, mustWork = FALSE)
  }
  manifest <- structure(list(
    file = normalizePath(final, mustWork = FALSE), format = format,
    source_class = class(x), source_hash = afs_hash(x),
    report_hash = afs_hash(readBin(final, "raw", n = file.info(final)$size)),
    recomputed = FALSE, sections = chosen, teaching = teaching,
    figure_alt = figure_alt,
    include_routing = include_routing, include_session = include_session),
    class = "afs_report_manifest")
  invisible(manifest)
}

afs_report_sections <- function(x) {
  generic <- c("summary", "table", "figure", "provenance", "routing",
               "reproducibility", "session", "boundary")
  extra <- character()
  if (inherits(x, "afs_workflow"))
    extra <- c("settings", "validation", "comparison", "diagnostics",
               "uncertainty", "estimates", "failures")
  if (inherits(x, c("afs_bootstrap", "afs_precision_bootstrap",
                    "afs_rank_bootstrap", "afs_model_bootstrap", "afs_power")))
    extra <- c("failures", "uncertainty")
  if (inherits(x, "afs_bayes")) extra <- c("diagnostics", "uncertainty")
  all <- c(generic, extra)
  recommended <- c(if (inherits(x, "afs_workflow"))
                     c("settings", "validation", "comparison", "diagnostics",
                       "uncertainty", "estimates", "failures")
                   else c("summary", "table", "figure"),
                   "provenance", "routing", "reproducibility", "session", "boundary")
  list(all = all, recommended = intersect(recommended, all))
}

# Real Markdown table: full column names, declared row truncation.
afs_md_table <- function(tab, digits = 6L, max_rows = 50L) {
  if (is.null(tab) || !is.data.frame(tab) || !nrow(tab))
    return(c("_Unavailable in the source object; not reconstructed._", ""))
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  total <- nrow(tab)
  shown <- tab[seq_len(min(total, max_rows)), , drop = FALSE]
  fmt <- function(v) {
    out <- if (is.numeric(v)) format(signif(v, digits), trim = TRUE, scientific = FALSE)
           else as.character(v)
    out[is.na(v)] <- "NA"
    gsub("\\|", "\\\\|", out)
  }
  cols <- lapply(shown, fmt)
  header <- paste0("| ", paste(names(shown), collapse = " | "), " |")
  sep <- paste0("|", paste(rep("---", ncol(shown)), collapse = "|"), "|")
  rows <- vapply(seq_len(nrow(shown)), function(i)
    paste0("| ", paste(vapply(cols, function(cc) cc[i], character(1)), collapse = " | "), " |"),
    character(1))
  c(header, sep, rows, "",
    if (total > max_rows) c(paste0("_Showing ", max_rows, " of ", total,
      " rows; the full table is in the source object / `tidy()`._"), ""))
}

afs_report_table_for <- function(x) {
  tab <- tryCatch(tidy(x), error = function(e) NULL)
  if (!is.null(tab) && nrow(tab)) return(tab)
  x$table %||% x$summary %||% x$estimates %||% x$predictions %||% NULL
}
afs_report_plot_for <- function(x) {
  p <- tryCatch(
    if (inherits(x, "afs_workflow")) {
      if (!is.null(x$variogram_fit)) autoplot(x$variogram_fit)
      else if (!is.null(x$comparison)) autoplot(x$comparison)
      else if (!is.null(x$diagnostic) && inherits(x$diagnostic, "afs_variogram")) autoplot(x$diagnostic)
      else afs_field_map(x$data)
    } else if (afs_is_model(x)) afs_residual_map(x)
    else autoplot(x),
    error = function(e) e)
  if (inherits(p, "error")) return(p)
  p
}
afs_base64 <- function(raw) {
  tbl <- c(LETTERS, letters, 0:9, "+", "/")
  ints <- as.integer(raw)
  pad <- (3L - length(ints) %% 3L) %% 3L
  ints <- c(ints, rep(0L, pad))
  m <- matrix(ints, nrow = 3L)
  idx <- rbind(m[1L, ] %/% 4L,
               (m[1L, ] %% 4L) * 16L + m[2L, ] %/% 16L,
               (m[2L, ] %% 16L) * 4L + m[3L, ] %/% 64L,
               m[3L, ] %% 64L)
  out <- paste0(tbl[idx + 1L], collapse = "")
  if (pad) substr(out, nchar(out) - pad + 1L, nchar(out)) <- strrep("=", pad)
  out
}
afs_report_figure_lines <- function(x, format) {
  p <- afs_report_plot_for(x)
  if (inherits(p, "error")) {
    block <- c("## Figure", "",
      paste0("_Figure unavailable from the stored object (", conditionMessage(p),
             "); it was not reconstructed by refitting._"), "")
    attr(block, "alt") <- NA_character_
    return(block)
  }
  alt <- attr(p, "afs_alt_text") %||% p$alt_text %||%
    "Figure generated from the stored result object."
  palette <- attr(p, "afs_palette") %||% "declared package palette (see afs_palettes())"
  pngfile <- tempfile(fileext = ".png")
  grDevices::png(pngfile, width = 1400, height = 900, res = 150)
  on.exit(unlink(pngfile), add = TRUE)
  print(p)
  grDevices::dev.off()
  src <- if (format == "md") {
    paste0("data:image/png;base64,", afs_base64(readBin(pngfile, "raw", n = file.info(pngfile)$size)))
  } else {
    keep <- tempfile(fileext = ".png")
    file.copy(pngfile, keep, overwrite = TRUE)
    normalizePath(keep, mustWork = FALSE)
  }
  block <- c("## Figure", "",
    paste0("![", gsub("\\]", "", alt), "](", src, ")"), "",
    paste0("_Figure: ", alt, " Palette: ", palette,
           ". The exact plotted data are in the table section / `tidy()` and in the plot's `afs_plot_data` attribute._"), "")
  attr(block, "alt") <- alt
  block
}

afs_report_section <- function(x, sec, format, digits, dots, teaching) {
  switch(sec,
    summary = {
      g <- tryCatch(glance(x), error = function(e) NULL)
      c("## Summary", "", afs_md_table(g, digits))
    },
    table = c("## Table", "",
      "_Interval columns carry `interval_level`, `interval_type` and `interval_source`; bootstrap frequencies are named `frequency_*` (deprecated `probability_*` aliases are not shown)._", "",
      afs_md_table(afs_drop_probability_aliases(afs_report_table_for(x)), digits)),
    figure = afs_report_figure_lines(x, format),
    provenance = c("## Data provenance", "",
      if (teaching)
        "This object derives from frozen simulated teaching data. Numerical values are not field evidence."
      else
        "Teaching-data provenance was not detected in the source object (no teaching metadata flag and no match to a frozen teaching dataset); provenance beyond the stored hashes is not assumed.",
      paste0("- Source class: `", paste(class(x), collapse = "/"), "`"),
      paste0("- Source SHA-256: `", afs_hash(x), "`"), ""),
    routing = {
      route <- x$routing_log %||% NULL
      c("## Routing log", "",
        if (is.null(route)) c("_Routing metadata unavailable for this source object; it was not invented._", "")
        else afs_md_table(route, digits))
    },
    reproducibility = {
      call <- dots$call %||% x$call %||% NULL
      c("## Reproducibility", "",
        if (!is.null(call)) c("Stored/supplied call:", "", "```r",
                              paste(deparse(call), collapse = "\n"), "```", "")
        else c("_No call is stored in the source object; code is not invented. Provenance below identifies the exact object reported._", ""),
        paste0("- Source class: `", paste(class(x), collapse = "/"), "`"),
        paste0("- Source SHA-256: `", afs_hash(x), "`"),
        paste0("- Package version: `", afs_pkg_version(), "`"), "")
    },
    session = c("## Session", "", "```",
                paste(capture.output(utils::sessionInfo()), collapse = "\n"), "```", ""),
    boundary = c("## Reporting boundary", "",
      "Components absent from the source object are labelled unavailable rather than reconstructed. Heavy bootstrap, Bayesian, simulation, or model-fitting steps are never rerun merely to render this document.", ""),
    settings = c("## Workflow settings", "",
      paste0("- Spatial route: `", x$settings$spatial, "`"),
      paste0("- Uncertainty route: `", x$settings$uncertainty, "`"),
      paste0("- Selected/equivalent model set: ", paste(x$selected_or_equivalent, collapse = ", ")), ""),
    validation = c("## Validation", "",
      afs_md_table(x$validation$results %||% NULL, digits)),
    comparison = c("## Model comparison", "",
      if (is.null(x$comparison)) c("_Comparison unavailable in the workflow object._", "")
      else afs_md_table(afs_drop_probability_aliases(
             tryCatch(tidy(x$comparison), error = function(e) x$comparison$table)), digits)),
    diagnostics = {
      tab <- if (inherits(x, "afs_bayes")) tidy(x)
             else if (!is.null(x$diagnostic) && inherits(x$diagnostic, "afs_variogram"))
               tidy(x$diagnostic)
             else NULL
      c("## Diagnostics", "",
        if (inherits(x, "afs_bayes")) c(
          paste0("- Engine: `", x$engine, "`; approximation: `",
                 x$approximation$type %||% "backend_native", "`"),
          paste0("- Max R-hat: ", x$diagnostics$max_rhat %||% "unavailable",
                 "; min ESS: ", x$diagnostics$min_ess %||% "unavailable",
                 "; gate passed: ", if (is.null(x$diagnostics$gate_passed)) "unknown"
                   else isTRUE(x$diagnostics$gate_passed)),
          "- Priors are declared in `$priors` of the source object and must be reported with any posterior summary.", ""),
        afs_md_table(tab, digits))
    },
    uncertainty = {
      unc <- if (inherits(x, "afs_workflow")) x$uncertainty else x
      tab <- if (!is.null(unc)) tryCatch(tidy(unc), error = function(e) NULL) else NULL
      c("## Uncertainty", "",
        if (is.null(unc)) c("_Uncertainty component unavailable in the source object._", "")
        else afs_md_table(afs_drop_probability_aliases(tab), digits))
    },
    estimates = {
      est <- x$estimates %||% NULL
      if (!is.null(est) && inherits(est, "afs_genetic")) est <- tidy(est)
      c("## Estimates", "",
        if (is.null(est)) c("_Genetic estimates unavailable from the stored workflow object without refitting; not reconstructed._", "")
        else afs_md_table(est, digits))
    },
    failures = {
      fail <- x$failures %||% NULL
      if (inherits(x, "afs_workflow") && length(x$failures %||% list()))
        fail <- tryCatch(tibble::as_tibble(do.call(rbind, lapply(x$failures, as.data.frame))),
                         error = function(e) NULL)
      c("## Recorded failures", "",
        paste0("- Attempted: ", x$n_attempted %||% x$B %||% x$n_sim %||% "unavailable",
               "; successful: ", x$n_success %||% "unavailable",
               "; failed: ", x$n_failed %||% if (!is.null(fail)) nrow(fail) else "unavailable"), "",
        afs_md_table(fail, digits))
    },
    afs_abort("AFS_E_ARGUMENT", paste0("Unknown report section `", sec, "`.")))
}
afs_drop_probability_aliases <- function(tab) {
  if (is.null(tab) || !is.data.frame(tab)) return(tab)
  tab <- as.data.frame(tab, stringsAsFactors = FALSE)
  for (pc in grep("^probability_", names(tab), value = TRUE)) {
    if (sub("^probability_", "frequency_", pc) %in% names(tab)) tab[[pc]] <- NULL
  }
  tab
}
