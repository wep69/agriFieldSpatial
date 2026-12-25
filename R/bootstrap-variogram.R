#' Bootstrap variogram parameters and family-selection stability
#'
#' @details
#' The bootstrap replicates the WHOLE estimation pipeline, not just the
#' theoretical fit. When the empirical variogram target is baseline residuals
#' (`adjusted = TRUE`), each replicate simulates/resamples a field, adds it
#' to the baseline fitted values, REFITS the baseline model, extracts fresh
#' residuals, recomputes the empirical variogram with the original estimator
#' and lag geometry, and only then refits the candidate families. The
#' bootstrap estimator therefore suffers the same projection `(I - H)` as the
#' original estimator. For an explicitly raw target there is no baseline to
#' refit and the generated field (centred on the observed raw mean) is used
#' directly; that limitation is declared in the object.
#'
#' Parametric DGP is symmetric in the candidate families, never "the first
#' fit": `dgp = "each_candidate"` (default) simulates `B` replicates under
#' each candidate family as plug-in truth and returns the family-selection
#' matrix by `dgp_family`; `dgp = "mixture"` draws the DGP family per
#' replicate with declared `dgp_weights`. `method = "spatial_block"` is a
#' moving-block bootstrap of the target field over contiguous grid blocks
#' (not a toroidal rotation, whose replicates are near-identical), followed
#' by the same baseline-refit pipeline.
#'
#' Candidate refits always run under finite protective bounds (user `bounds`,
#' else template bounds, else bounds derived from the observed sill scale and
#' field extent: nugget/psill at most 20x the sill scale, range at most 3x
#' the field extent), so WLS/likelihood fits cannot explode to parameters
#' orders of magnitude beyond the field. Draws at a bound, with range beyond
#' the field extent, or with negligible structured fraction are flagged
#' `boundary = TRUE`; draws outside the bounds (possible with backends that
#' ignore bounds) are marked `unstable` and excluded from the successful
#' denominator. Failed replicates/candidates stay in the attempted
#' denominator, and selection frequencies / parameter summaries carry Monte
#' Carlo standard errors (MCSE). `B` below 199 per DGP triggers a small-B
#' warning.
#'
#' @param vgm_or_fit Empirical `afs_variogram`, one `afs_vgm_fit`, or an `afs_vgm_fit_list`.
#' @param data Optional original canonical data; normally recovered from the variogram.
#' @param method Parametric covariance simulation or moving spatial-block bootstrap.
#' @param B Number of replicates per DGP family (`dgp = "each_candidate"`) or
#'   in total (mixture / spatial-block).
#' @param refit_candidates Refit the supplied candidate family/families.
#' @param seed Reproducibility seed.
#' @param dgp Parametric DGP: `"each_candidate"` (default) or `"mixture"`.
#' @param dgp_weights Mixture weights named by candidate id (see
#'   `dgp_declaration`) or in candidate order; only for `dgp = "mixture"`.
#' @param bounds Optional named list of `c(lower, upper)` bounds for
#'   `nugget`/`psill`/`range`/`shape`, applied to every candidate refit.
#'   `NULL` uses template bounds if present, else derived protective bounds.
#' @param ... Reserved.
#' @return S3 `afs_bootstrap` with parameter draws (including boundary flags),
#'   parameter summaries and attempted/successful selection frequencies by
#'   DGP family, with MCSE and retained failures.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' v <- afs_variogram(m,n_lags=8); f <- afs_variogram_fit(v,family="exponential")
#' afs_variogram_boot(f,B=5,seed=9)
#' afs_variogram_boot(f,method="spatial_block",B=5,seed=9)
#' \dontrun{afs_variogram_boot(f,B=999,seed=260901)}
#' @export
afs_variogram_boot <- function(vgm_or_fit, data = NULL, method = c("parametric","spatial_block"),
                               B = 999, refit_candidates = TRUE, seed = NULL,
                               dgp = c("each_candidate", "mixture"),
                               dgp_weights = NULL, bounds = NULL, ...) {
  method <- afs_match(method, c("parametric","spatial_block"), "method")
  dgp <- afs_match(dgp, c("each_candidate", "mixture"), "dgp")
  afs_assert_flag(refit_candidates, "refit_candidates")
  invisible(afs_seed_stream(B, seed))  # validates B
  afs_boot_warn_small_B(B, "afs_variogram_boot",
                        per_dgp = identical(method, "parametric") && identical(dgp, "each_candidate"))

  fits <- NULL
  if (inherits(vgm_or_fit, "afs_vgm_fit")) {
    fits <- list(vgm_or_fit); vgm <- vgm_or_fit$variogram
  } else if (inherits(vgm_or_fit, "afs_vgm_fit_list")) {
    fits <- unclass(vgm_or_fit); vgm <- fits[[1L]]$variogram
  } else if (inherits(vgm_or_fit, "afs_variogram")) {
    vgm <- vgm_or_fit
  } else {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "`vgm_or_fit` must be an empirical/fitted agriFieldSpatial variogram object.")
  }
  dat <- if (!is.null(data)) afs_get_data(data) else vgm$source_data
  if (is.null(dat)) afs_abort("AFS_E_VARIOGRAM_INVALID", "Original canonical data are required for variogram bootstrap.")
  if (is.null(fits) && refit_candidates) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "`refit_candidates=TRUE` requires one or more fitted variogram candidates so family/parameter recipes are frozen.")
  }
  if (method == "parametric" && is.null(fits)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "Parametric variogram bootstrap requires fitted covariance parameters.")
  }
  if (isTRUE(vgm$adjusted) && is.null(vgm$source_model)) {
    afs_abort("AFS_E_VARIOGRAM_INVALID", "The variogram target is declared baseline-adjusted but does not retain its source model, so the baseline-refit pipeline cannot be replicated.")
  }
  roles <- attr(dat, "afs_roles", exact = TRUE)
  pid_col <- attr(dat, "afs_plot_id", exact = TRUE)
  resp <- attr(dat, "afs_response", exact = TRUE)
  target_idx <- match(vgm$plot_id, as.character(dat[[pid_col]]))
  if (anyNA(target_idx)) afs_abort("AFS_E_VARIOGRAM_INVALID", "Variogram plot IDs cannot be aligned to the canonical data state.")

  candidate_ids <- character()
  if (!is.null(fits)) {
    candidate_ids <- names(fits)
    if (is.null(candidate_ids)) candidate_ids <- rep("", length(fits))
    fam <- vapply(fits, function(z) z$family %||% "candidate", character(1))
    candidate_ids[!nzchar(candidate_ids)] <- fam[!nzchar(candidate_ids)]
    candidate_ids <- make.unique(candidate_ids)
    names(fits) <- candidate_ids
  }

  # Protective bounds, common scale for every candidate refit.
  coords <- vgm$coords
  dmat <- as.matrix(stats::dist(coords[, c(".afs_x", ".afs_y"), drop = FALSE]))
  extent <- max(dmat[is.finite(dmat)], na.rm = TRUE)
  pos_d <- dmat[upper.tri(dmat) & dmat > 0]
  min_d <- if (length(pos_d)) min(pos_d) else extent / 100
  sill_candidates <- c(
    if (nrow(vgm$empirical)) max(vgm$empirical$gamma, na.rm = TRUE) else NA_real_,
    stats::var(vgm$values, na.rm = TRUE),
    if (!is.null(fits)) vapply(fits, function(z) {
      p <- z$parameters %||% list(); (p$nugget %||% 0) + (p$psill %||% 0)
    }, numeric(1)) else NA_real_
  )
  sill_scale <- max(sill_candidates[is.finite(sill_candidates)], na.rm = TRUE)
  if (!is.finite(sill_scale) || sill_scale <= 0) sill_scale <- 1
  protective_bounds <- list(nugget = c(0, 20 * sill_scale),
                            psill = c(0, 20 * sill_scale),
                            range = c(min_d / 20, 3 * extent))
  shape_families <- c("matern", "stable", "cauchy", "generalized_cauchy")
  bounds_for <- function(template) {
    b <- if (!is.null(bounds)) bounds else template$bounds %||% protective_bounds
    b <- as.list(b)
    if (template$family %in% shape_families) {
      if (is.null(b$shape)) b$shape <- if (identical(template$family, "stable")) c(0.01, 1.99) else c(0.06, 10)
    } else {
      b$shape <- NULL
    }
    b
  }
  bounds_source <- if (!is.null(bounds)) "user" else if (!is.null(fits) && all(vapply(fits, function(z) !is.null(z$bounds), logical(1)))) "template" else "derived_protective"
  if (!is.null(fits)) {
    for (template in fits) {
      # Validate bound structure through the native transform contract.
      tryCatch(afs_vgm_theta_bounds(bounds_for(template), template$family),
               error = function(e) afs_abort("AFS_E_VARIOGRAM_INVALID",
                                             paste0("Invalid bootstrap bounds for family `", template$family, "`: ", conditionMessage(e))))
    }
    if (identical(method, "parametric")) {
      outside <- character()
      for (id in candidate_ids) {
        template <- fits[[id]]; p <- template$parameters %||% list(); b <- bounds_for(template)
        for (nm in c("nugget", "psill", "range")) {
          val <- p[[nm]] %||% NA_real_
          if (is.finite(val) && !is.null(b[[nm]]) && (val > b[[nm]][2L] || val < b[[nm]][1L])) {
            outside <- c(outside, paste0(id, "$", nm, "=", signif(val, 4),
                                         " outside [", signif(b[[nm]][1L], 4), ", ", signif(b[[nm]][2L], 4), "]"))
          }
        }
        fam_row <- tryCatch(afs_vgm_family_row(template$family), error = function(e) NULL)
        if (!is.null(fam_row) && !isTRUE(fam_row$simulation_admissible[[1L]])) {
          outside <- c(outside, paste0(id, " family `", template$family,
                                       "` is not a valid simulation covariance in 2D; its DGP replicates will fail and stay in the denominator"))
        }
      }
      if (length(outside)) {
        afs_warn("AFS_W_BOOTSTRAP_BOUNDARY", paste0(
          "Variogram bootstrap DGP/bounds diagnostic: ", paste(outside, collapse = "; "),
          ". Refit draws at the bounds are flagged `boundary = TRUE`; interpret sill/range as weakly identified."))
      }
    }
  }

  # Spatial-block grid (complete rectangle required), built once.
  block_grid <- NULL
  if (identical(method, "spatial_block")) {
    xs <- sort(unique(coords$.afs_x)); ys <- sort(unique(coords$.afs_y))
    if (length(xs) * length(ys) != length(vgm$values)) {
      afs_abort("AFS_E_REPLICATION", "Spatial-block variogram bootstrap requires the variogram target to form a complete rectangular grid.")
    }
    row_idx <- match(coords$.afs_y, ys); col_idx <- match(coords$.afs_x, xs)
    if (anyNA(row_idx) || anyNA(col_idx) || anyDuplicated(paste(row_idx, col_idx, sep = "::"))) {
      afs_abort("AFS_E_REPLICATION", "Spatial-block variogram bootstrap requires the variogram target to form a complete rectangular grid.")
    }
    block_grid <- list(row_idx = row_idx, col_idx = col_idx,
                       n_row = length(ys), n_col = length(xs))
  }

  weights <- NULL
  tasks <- list()
  if (identical(method, "spatial_block")) {
    if (!is.null(dgp_weights)) afs_abort("AFS_E_ARGUMENT", "`dgp_weights` only applies to the parametric mixture DGP.")
    s <- afs_seed_stream(B, seed)
    for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp_family = "spatial_block", seed = s[[i]])
    B_per_dgp <- as.integer(B)
  } else if (identical(dgp, "each_candidate")) {
    if (!is.null(dgp_weights)) {
      afs_abort("AFS_E_ARGUMENT", "`dgp_weights` only applies to `dgp = 'mixture'`; with `dgp = 'each_candidate'` every family is simulated as DGP with the same B.")
    }
    for (id in candidate_ids) {
      template <- fits[[id]]
      key <- paste(id, template$family, template$method, template$backend,
                   template$object_hash %||% "", sep = "|")
      s <- afs_boot_stream_seeds(B, seed, key)
      for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp_family = id, seed = s[[i]])
    }
    B_per_dgp <- as.integer(B)
  } else {
    weights <- afs_boot_validate_weights(dgp_weights, candidate_ids)
    mix <- afs_boot_mixture_tasks(B, seed, candidate_ids, weights)
    for (i in seq_len(B)) tasks[[length(tasks) + 1L]] <- list(dgp_family = mix$dgp[[i]], seed = mix$seeds[[i]])
    B_per_dgp <- NA_integer_
  }

  make_variogram <- function(vals, s, dgp_lab) {
    yy <- as.numeric(dat[[resp]])
    if (isTRUE(vgm$adjusted)) {
      fitted_target <- afs_model_fitted_aligned(vgm$source_model)[target_idx]
      yy[target_idx] <- fitted_target + vals
      tmp <- afs_recanonicalize_response(dat, response_values = yy,
                                         metadata_note = paste0("variogram bootstrap method=", method, " dgp=", dgp_lab, " seed=", s))
      refit_baseline <- afs_refit_model_template(vgm$source_model, tmp)
      vb <- afs_variogram(refit_baseline, coordinates = vgm$coordinate_system,
                          estimator = vgm$estimator, cutoff = vgm$cutoff,
                          width = vgm$width, n_lags = vgm$n_lags, backend = "native")
    } else {
      yy[target_idx] <- vals
      tmp <- afs_recanonicalize_response(dat, response_values = yy,
                                         metadata_note = paste0("variogram bootstrap method=", method, " dgp=", dgp_lab, " seed=", s))
      vb <- afs_variogram(tmp, variable = resp, coordinates = vgm$coordinate_system,
                          estimator = vgm$estimator, cutoff = vgm$cutoff,
                          width = vgm$width, n_lags = vgm$n_lags, backend = "native")
    }
    if (!identical(as.character(vb$plot_id), as.character(vgm$plot_id))) {
      afs_abort("AFS_E_VARIOGRAM_INVALID", "Bootstrap variogram plot IDs do not match the original target alignment.")
    }
    vb
  }

  refit_one <- function(vb, template, candidate_id) {
    eng <- template$backend %||% "native"
    b <- bounds_for(template)
    res <- afs_boot_try(afs_variogram_fit(vb, family = template$family, method = template$method,
                                         anisotropy = template$anisotropy, bounds = b,
                                         backend = eng))
    if (!res$ok) {
      return(list(candidate = candidate_id, family = template$family, status = "failed",
                  parameters = list(), boundary = FALSE, boundary_parameters = NA_character_,
                  message = res$error, warnings = res$warnings, fit = NULL))
    }
    f <- res$value
    if (inherits(f, "afs_vgm_fit_list")) f <- f[[1L]]
    p <- f$parameters %||% list()
    at_bounds <- character(); out_of_bounds <- character()
    for (nm in c("nugget", "psill", "range", "shape")) {
      val <- p[[nm]] %||% NA_real_
      if (is.null(b[[nm]])) next
      if (nm == "shape" && !template$family %in% shape_families) next
      if (!is.finite(val)) {
        if (nm != "shape") out_of_bounds <- c(out_of_bounds, paste0(nm, " non-finite"))
        next
      }
      lo <- b[[nm]][1L]; hi <- b[[nm]][2L]
      if (is.finite(hi) && val > hi * (1 + 1e-6)) out_of_bounds <- c(out_of_bounds, paste0(nm, " above upper bound"))
      if (is.finite(lo) && lo > 0 && val < lo * (1 - 1e-6)) out_of_bounds <- c(out_of_bounds, paste0(nm, " below lower bound"))
      if ((is.finite(lo) && val <= lo + 1e-6 * (1 + abs(lo))) ||
          (is.finite(hi) && val >= hi - 1e-4 * max(1, abs(hi)))) {
        at_bounds <- c(at_bounds, nm)
      }
    }
    weak <- character()
    if (is.finite(p$range %||% NA_real_) && p$range > extent) weak <- c(weak, "range>extent")
    sill <- (p$nugget %||% NA_real_) + (p$psill %||% NA_real_)
    if (is.finite(sill) && sill > 0 && is.finite(p$psill %||% NA_real_) && p$psill / sill < 0.01) {
      weak <- c(weak, "psill_fraction<0.01")
    }
    boundary <- isTRUE(f$backend_diagnostics$boundary) || length(at_bounds) > 0L || length(weak) > 0L
    boundary_parameters <- paste(unique(c(at_bounds, weak)), collapse = ";")
    status <- f$status %||% "failed"
    message <- paste(c(f$warnings %||% character(), out_of_bounds), collapse = "; ")
    if (identical(status, "ok") && length(out_of_bounds)) status <- "unstable"
    list(candidate = candidate_id, family = template$family, status = status,
         parameters = p, boundary = boundary,
         boundary_parameters = if (nzchar(boundary_parameters)) boundary_parameters else NA_character_,
         message = if (nzchar(message)) message else NA_character_,
         warnings = res$warnings, fit = f)
  }

  sim_one <- function(task) {
    s <- task$seed; dgp_lab <- task$dgp_family
    res <- afs_boot_try(afs_with_seed(s, {
      if (identical(method, "parametric")) {
        base <- fits[[dgp_lab]]; p <- base$parameters
        C <- afs_vgm_covariance(coords, base$family, p$nugget, p$psill, p$range,
                                p$shape, base$anisotropy, jitter = 1e-10)
        field <- afs_chol_sim(rep(0, length(vgm$values)), C)
        vals <- if (isTRUE(vgm$adjusted)) field else mean(vgm$values) + field
      } else {
        M <- matrix(NA_real_, nrow = block_grid$n_row, ncol = block_grid$n_col)
        M[cbind(block_grid$row_idx, block_grid$col_idx)] <- vgm$values
        M2 <- afs_boot_block_resample_matrix(M)
        vals <- M2[cbind(block_grid$row_idx, block_grid$col_idx)]
      }
      vb <- make_variogram(vals, s, dgp_lab)
      if (!refit_candidates) {
        return(list(status = "ok", seed = s, dgp_family = dgp_lab, vgm = vb,
                    fits = NULL, selected = NA_character_,
                    selection_status = "not_requested", message = NA_character_))
      }
      fl <- lapply(candidate_ids, function(id) refit_one(vb, fits[[id]], id))
      names(fl) <- candidate_ids
      ok_ids <- candidate_ids[vapply(fl, function(z) identical(z$status, "ok"), logical(1))]
      selected <- character(); selection_status <- "ok"; selection_message <- NA_character_
      if (length(ok_ids) == 1L) {
        selected <- ok_ids
      } else if (length(ok_ids) > 1L) {
        ok_fits <- lapply(fl[ok_ids], `[[`, "fit"); names(ok_fits) <- ok_ids
        rank_res <- afs_boot_try(afs_variogram_rank(ok_fits))
        if (rank_res$ok) {
          selected <- intersect(rank_res$value$selected, candidate_ids)
        } else {
          selection_status <- "failed"; selection_message <- rank_res$error
        }
      } else {
        selection_status <- "failed"
        selection_message <- "no candidate family refitted successfully"
      }
      list(status = if (length(ok_ids) == length(candidate_ids) && identical(selection_status, "ok")) "ok" else "partial",
           seed = s, dgp_family = dgp_lab, vgm = vb, fits = fl,
           selected = if (length(selected)) paste(selected, collapse = ";") else NA_character_,
           selection_status = selection_status, message = selection_message)
    }))
    if (res$ok) {
      out <- res$value; out$warnings <- res$warnings; out
    } else {
      list(status = "failed", seed = s, dgp_family = dgp_lab, vgm = NULL, fits = NULL,
           selected = NA_character_, selection_status = "failed",
           message = res$error, warnings = res$warnings)
    }
  }
  reps <- lapply(tasks, sim_one)

  rows <- list()
  if (refit_candidates && !is.null(fits)) {
    for (i in seq_along(reps)) {
      z <- reps[[i]]
      for (id in candidate_ids) {
        template <- fits[[id]]
        if (is.null(z$fits)) {
          rows[[length(rows) + 1L]] <- data.frame(
            replicate = i, seed = z$seed, dgp_family = z$dgp_family,
            candidate = id, family = template$family, status = "failed",
            nugget = NA_real_, psill = NA_real_, range = NA_real_, shape = NA_real_,
            boundary = FALSE, boundary_parameters = NA_character_,
            selected = FALSE, message = z$message, stringsAsFactors = FALSE)
        } else {
          f <- z$fits[[id]]; p <- f$parameters %||% list()
          rows[[length(rows) + 1L]] <- data.frame(
            replicate = i, seed = z$seed, dgp_family = z$dgp_family,
            candidate = id, family = f$family, status = f$status,
            nugget = p$nugget %||% NA_real_, psill = p$psill %||% NA_real_,
            range = p$range %||% NA_real_, shape = p$shape %||% NA_real_,
            boundary = isTRUE(f$boundary),
            boundary_parameters = f$boundary_parameters %||% NA_character_,
            selected = id %in% strsplit(z$selected %||% "", ";", fixed = TRUE)[[1L]],
            message = f$message %||% NA_character_, stringsAsFactors = FALSE)
        }
      }
    }
  }
  draws <- if (length(rows)) tibble::as_tibble(do.call(rbind, rows)) else tibble::tibble()
  status <- tibble::tibble(
    replicate = seq_along(reps),
    dgp_family = vapply(reps, `[[`, character(1), "dgp_family"),
    seed = vapply(reps, function(z) as.integer(z$seed), integer(1)),
    status = vapply(reps, `[[`, character(1), "status"),
    selected = vapply(reps, function(z) z$selected %||% NA_character_, character(1)),
    selection_status = vapply(reps, `[[`, character(1), "selection_status"),
    message = vapply(reps, function(z) z$message %||% NA_character_, character(1)),
    warnings = vapply(reps, function(z) paste(z$warnings %||% character(), collapse = " | "), character(1))
  )
  fail <- status[status$status != "ok", , drop = FALSE]

  attempted_by_dgp <- table(status$dgp_family)
  sf_rows <- list(); param_rows <- list()
  if (refit_candidates && !is.null(fits)) {
    dgp_levels <- if (identical(method, "parametric") && identical(dgp, "mixture")) {
      c("mixture", names(attempted_by_dgp))
    } else names(attempted_by_dgp)
    for (dl in dgp_levels) {
      attempted <- if (identical(dl, "mixture")) length(reps) else as.integer(attempted_by_dgp[[dl]])
      d_sub <- if (identical(dl, "mixture")) draws else draws[draws$dgp_family == dl, , drop = FALSE]
      for (id in candidate_ids) {
        d <- d_sub[d_sub$candidate == id, , drop = FALSE]
        successful <- sum(d$status == "ok")
        selected_n <- sum(d$selected, na.rm = TRUE)
        boundary_n <- sum(d$boundary & d$status == "ok", na.rm = TRUE)
        p_att <- if (attempted > 0L) selected_n / attempted else NA_real_
        p_suc <- if (successful > 0L) selected_n / successful else NA_real_
        p_bnd <- if (successful > 0L) boundary_n / successful else NA_real_
        sf_rows[[length(sf_rows) + 1L]] <- data.frame(
          dgp_family = dl, candidate = id, family = fits[[id]]$family,
          attempted = attempted, successful = successful,
          failed = attempted - successful, selected = selected_n,
          selection_frequency_attempted = p_att,
          selection_mcse_attempted = afs_boot_mcse_prop(p_att, attempted),
          selection_frequency_successful = p_suc,
          selection_mcse_successful = afs_boot_mcse_prop(p_suc, successful),
          boundary = boundary_n, boundary_fraction = p_bnd,
          boundary_mcse = afs_boot_mcse_prop(p_bnd, successful),
          stringsAsFactors = FALSE)
        d_ok <- d[d$status == "ok", , drop = FALSE]
        for (par in c("nugget", "psill", "range", "shape")) {
          v <- d_ok[[par]][is.finite(d_ok[[par]])]
          param_rows[[length(param_rows) + 1L]] <- data.frame(
            dgp_family = dl, candidate = id, family = fits[[id]]$family,
            parameter = par, attempted = attempted, n_success = length(v),
            median = if (length(v)) stats::median(v) else NA_real_,
            median_mcse = afs_boot_quantile_mcse(v, 0.5),
            lower = if (length(v)) unname(stats::quantile(v, .025)) else NA_real_,
            lower_mcse = afs_boot_quantile_mcse(v, .025),
            upper = if (length(v)) unname(stats::quantile(v, .975)) else NA_real_,
            upper_mcse = afs_boot_quantile_mcse(v, .975),
            mean = if (length(v)) mean(v) else NA_real_,
            mean_mcse = afs_boot_mean_mcse(v),
            interval_level = 0.95,
            interval_type = "percentile bootstrap interval (2.5%/97.5% quantiles)",
            interval_source = "variogram_bootstrap",
            stringsAsFactors = FALSE)
        }
      }
    }
  }
  sf <- if (length(sf_rows)) tibble::as_tibble(do.call(rbind, sf_rows)) else tibble::tibble()
  parameter_summary <- if (length(param_rows)) tibble::as_tibble(do.call(rbind, param_rows)) else tibble::tibble()

  n_boundary <- if (nrow(draws)) sum(draws$boundary & draws$status == "ok", na.rm = TRUE) else 0L
  if (nrow(fail)) {
    msgs <- c(fail$message[!is.na(fail$message)],
              if (nrow(draws)) draws$message[!is.na(draws$message)] else character())
    afs_warn("AFS_W_BOOTSTRAP_FAILURES", paste0(
      nrow(fail), " of ", length(reps), " variogram bootstrap replicates were partial/failed and remain in the ",
      "attempted denominator. First message: ", if (length(msgs)) msgs[[1L]] else "candidate refit failure"))
  }
  if (n_boundary > 0L) {
    afs_warn("AFS_W_BOOTSTRAP_BOUNDARY", paste0(
      n_boundary, " successful variogram candidate refits hit a fitting bound or weak-identification flag ",
      "(`boundary = TRUE` in `draws`); percentile summaries for those parameters are bound-dependent."))
  }
  pipeline <- if (isTRUE(vgm$adjusted)) {
    paste0("baseline-refit pipeline: generated field + baseline fitted values -> refit baseline (",
           vgm$source_model$engine, ") -> fresh residuals -> empirical variogram (",
           vgm$estimator, ") -> bounded candidate refits")
  } else {
    "raw-target pipeline: generated field centred on the observed raw mean -> empirical variogram -> bounded candidate refits (no baseline projection exists for a raw target)"
  }
  dgp_declaration <- if (!is.null(fits)) {
    tibble::tibble(
      candidate = candidate_ids,
      family = vapply(fits, function(z) z$family, character(1)),
      method = vapply(fits, function(z) z$method %||% NA_character_, character(1)),
      backend = vapply(fits, function(z) z$backend %||% NA_character_, character(1)),
      nugget = vapply(fits, function(z) z$parameters$nugget %||% NA_real_, numeric(1)),
      psill = vapply(fits, function(z) z$parameters$psill %||% NA_real_, numeric(1)),
      range = vapply(fits, function(z) z$parameters$range %||% NA_real_, numeric(1)),
      shape = vapply(fits, function(z) z$parameters$shape %||% NA_real_, numeric(1)),
      weight = if (is.null(weights)) NA_real_ else as.numeric(weights[candidate_ids])
    )
  } else tibble::tibble()
  structure(
    list(method = method, dgp = if (identical(method, "parametric")) dgp else "spatial_block",
         dgp_weights = weights,
         B = as.integer(B), B_per_dgp = B_per_dgp, B_total = length(reps),
         seeds = status$seed, replicates = reps, status = status, draws = draws,
         selection_frequency = sf, parameter_summary = parameter_summary,
         failures = fail,
         n_attempted = length(reps), n_success = sum(status$status == "ok"),
         n_failed = nrow(fail),
         failure_rate = if (length(reps)) nrow(fail) / length(reps) else NA_real_,
         failure_rate_mcse = afs_boot_mcse_prop(if (length(reps)) nrow(fail) / length(reps) else NA_real_, length(reps)),
         bounds = if (!is.null(fits)) stats::setNames(lapply(fits, bounds_for), candidate_ids) else list(),
         bounds_source = bounds_source,
         bounds_scale = list(sill_scale = sill_scale, extent = extent, min_distance = min_d),
         pipeline = pipeline, dgp_declaration = dgp_declaration,
         source_hash = vgm$object_hash,
         routing_log = tibble::tibble(step = "variogram_bootstrap", method = method,
                                      dgp = if (identical(method, "parametric")) dgp else "spatial_block",
                                      B = as.integer(B), B_total = length(reps),
                                      rule = pipeline)),
    class = "afs_bootstrap")
}
