#' Multivariable cokriging through a linear model of coregionalization
#'
#' @param primary Primary variable name or numeric vector.
#' @param secondary Secondary variable name or numeric vector.
#' @param coordinates Data frame containing coordinates and, when names are used, variables.
#' @param newdata Prediction coordinates.
#' @param models Optional initial `gstat::vgm()` model.
#' @param cross_variogram Cross-variogram policy; `auto` in 0.4.0.
#' @param fit_lmc Fit a positive-semidefinite linear model of coregionalization.
#' @param backend Currently `gstat`.
#' @param ... Additional arguments for `gstat::fit.lmc()`/prediction.
#' @details If the fitted linear model of coregionalization is not a legal
#'   (positive-definite) model -- a common boundary outcome when the cross
#'   structure is nearly perfectly correlated with the direct structures --
#'   each structure's 2x2 coefficient matrix is projected to the nearest
#'   positive-definite matrix (eigenvalues floored at a small relative
#'   value) with an explicit warning, and the projection is recorded in
#'   `backend_diagnostics$lmc_projection`. Prediction never proceeds on an
#'   illegal model silently, and never fails for a boundary-singular LMC
#'   that a declared projection repairs.
#' @return An `afs_kriging` object with primary-variable cokriging predictions and retained LMC diagnostics.
#' @examples
#' \dontrun{
#' df <- data.frame(x=1:10, y=rep(1:2,5), yield=rnorm(10), ec=rnorm(10))
#' afs_cokrige("yield", "ec", df, data.frame(x=5.5,y=1.5))
#' afs_cokrige(df$yield, df$ec, df[c("x","y")], data.frame(x=5.5,y=1.5))
#' afs_cokrige("yield", "ec", df, data.frame(x=c(3,7),y=c(1,2)), fit_lmc=TRUE)
#' }
#' @export
afs_cokrige <- function(primary, secondary, coordinates, newdata, models = NULL,
                        cross_variogram = "auto", fit_lmc = TRUE,
                        backend = "gstat", ...) {
  backend <- afs_match(backend, c("gstat"), "backend")
  afs_assert_flag(fit_lmc, "fit_lmc")
  if (!identical(cross_variogram, "auto")) afs_abort("AFS_E_ARGUMENT", "Release 0.4.0 supports `cross_variogram = 'auto'`; explicit cross-model objects can be supplied through `models`.")
  if (!requireNamespace("gstat", quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Cokriging requires the optional Tier-2 backend `gstat`.")
  df <- as.data.frame(coordinates)
  coord_names <- if (all(c(".afs_x",".afs_y") %in% names(df))) c(".afs_x",".afs_y") else if (all(c("x","y") %in% names(df))) c("x","y") else names(df)[seq_len(min(2,ncol(df)))]
  if (length(coord_names)<2L || !all(vapply(df[coord_names], is.numeric, logical(1)))) afs_abort("AFS_E_COORDINATE_INVALID", "`coordinates` must provide two numeric coordinate columns.")
  getv <- function(v, nm) {
    if (is.character(v) && length(v)==1L) {
      if (!v %in% names(df)) afs_abort("AFS_E_COLUMN", paste0("Column `",v,"` was not found in `coordinates`."))
      z <- df[[v]]
    } else z <- v
    if (!is.numeric(z) || length(z)!=nrow(df)) afs_abort("AFS_E_ARGUMENT", paste0("`",nm,"` must be a numeric vector aligned with coordinates or a numeric column name."))
    as.numeric(z)
  }
  p <- getv(primary,"primary"); s <- getv(secondary,"secondary")
  ok <- is.finite(p) & is.finite(s) & stats::complete.cases(df[coord_names])
  if (sum(ok)<6L) afs_abort("AFS_E_VARIOGRAM_PAIRS", "At least six co-located complete primary/secondary observations are required for the 0.4.0 cokriging adapter.")
  dd <- data.frame(.afs_x=df[[coord_names[1]]][ok], .afs_y=df[[coord_names[2]]][ok], primary=p[ok], secondary=s[ok])
  nd <- as.data.frame(newdata)
  if (all(c(".afs_x",".afs_y") %in% names(nd))) {} else if (all(coord_names %in% names(nd))) { nd$.afs_x <- nd[[coord_names[1]]]; nd$.afs_y <- nd[[coord_names[2]]] } else if (all(c("x","y") %in% names(nd))) { nd$.afs_x<-nd$x; nd$.afs_y<-nd$y } else afs_abort("AFS_E_COORDINATE_INVALID", "`newdata` must contain compatible prediction coordinates.")
  g <- gstat::gstat(id="primary", formula=primary~1, locations=~.afs_x+.afs_y, data=dd)
  g <- gstat::gstat(g, id="secondary", formula=secondary~1, locations=~.afs_x+.afs_y, data=dd)
  vg <- gstat::variogram(g)
  if (is.null(models)) {
    vv <- stats::var(p[ok], na.rm=TRUE); if (!is.finite(vv) || vv <= 0) vv <- stats::var(s[ok], na.rm=TRUE)
    rg <- max(stats::dist(dd[c(".afs_x",".afs_y")]))/3
    models <- gstat::vgm(psill=max(vv*0.8,1e-8), model="Exp", range=max(rg,1e-8), nugget=max(vv*0.2,0))
  }
  gf <- if (fit_lmc) tryCatch(gstat::fit.lmc(vg, g, models, ...), error=function(e) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Linear model of coregionalization fitting failed: ",conditionMessage(e)))) else {
    gstat::gstat(g, model=models, fill.all=TRUE)
  }
  proj <- afs_cokrige_project_lmc(gf); gf <- proj$gf
  if (isTRUE(proj$projected)) {
    afs_warn("AFS_W_VARIOGRAM_UNSTABLE", paste0(
      "The fitted linear model of coregionalization was not positive definite ",
      "(boundary-singular coefficient matrix) and was projected to the nearest ",
      "positive-definite model before prediction; see ",
      "`backend_diagnostics$lmc_projection` for before/after psills. ",
      "Treat cokriging variances as boundary-sensitive."))
  }
  pr0 <- tryCatch(stats::predict(gf, nd, debug.level=0), error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("gstat cokriging failed: ",conditionMessage(e))))
  prd <- as.data.frame(pr0)
  pc <- grep("^primary\\.pred$", names(prd), value=TRUE); vc <- grep("^primary\\.var$", names(prd), value=TRUE)
  if (!length(pc) || !length(vc)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The gstat cokriging output did not expose primary prediction/variance columns.")
  preds <- tibble::tibble(prediction=prd[[pc[1]]], variance=prd[[vc[1]]], std_error=sqrt(pmax(0,prd[[vc[1]]])), n_used=NA_integer_)
  dummy_train <- list(target="primary",adjusted=TRUE,coordinate_system="xy",coordinate_units=NULL)
  dummy_model <- structure(list(object_hash=afs_hash(list(vg=vg,models=models))), class="afs_vgm_fit")
  routing <- tibble::tibble(step="cokriging", requested_backend="gstat", selected_backend="gstat", lmc=fit_lmc, n_predictions=nrow(nd))
  ans <- afs_kriging_bundle(nd,preds,dummy_train,dummy_model,"cokriging","spatial_process","gstat",routing,
                            backend_diagnostics=list(sample_variogram=vg,lmc=gf,lmc_projected=isTRUE(proj$projected),lmc_projection=proj$details),support="point")
  ans$cross_variogram <- vg; ans$lmc <- gf; ans
}
# Project each LMC structure's 2x2 coefficient matrix to positive definite.
# gstat::fit.lmc() routinely returns boundary-singular matrices (cross
# psill at the Cauchy-Schwarz limit) for which predict() refuses with
# "variograms do not satisfy a legal model".  Eigenvalue flooring at a
# small relative level is the nearest-PSD repair; it is declared, never
# silent, and the original psills are retained in the diagnostics.
afs_cokrige_project_lmc <- function(gf) {
  models <- gf$model
  if (is.null(models) || !all(c("primary", "secondary", "primary.secondary") %in% names(models))) {
    return(list(gf = gf, projected = FALSE, details = NULL))
  }
  details <- list(); projected <- FALSE
  for (i in seq_len(nrow(models$primary))) {
    M <- matrix(c(models$primary$psill[i], models$primary.secondary$psill[i],
                  models$primary.secondary$psill[i], models$secondary$psill[i]),
                nrow = 2L)
    ee <- eigen((M + t(M)) / 2, symmetric = TRUE)
    floor_val <- max(1e-10, 1e-6 * max(ee$values))
    if (min(ee$values) < floor_val) {
      vals <- pmax(ee$values, floor_val)
      Mp <- ee$vectors %*% diag(vals) %*% t(ee$vectors)
      Mp <- (Mp + t(Mp)) / 2
      details[[length(details) + 1L]] <- data.frame(
        structure = i, model = as.character(models$primary$model[i]),
        psill_primary_before = M[1L, 1L], psill_cross_before = M[1L, 2L],
        psill_secondary_before = M[2L, 2L],
        psill_primary_after = Mp[1L, 1L], psill_cross_after = Mp[1L, 2L],
        psill_secondary_after = Mp[2L, 2L],
        min_eigenvalue_before = min(ee$values), eigenvalue_floor = floor_val,
        stringsAsFactors = FALSE)
      models$primary$psill[i] <- Mp[1L, 1L]
      models$primary.secondary$psill[i] <- Mp[1L, 2L]
      models$secondary$psill[i] <- Mp[2L, 2L]
      projected <- TRUE
    }
  }
  if (projected) gf$model <- models
  list(gf = gf, projected = projected,
       details = if (length(details)) do.call(rbind, details) else NULL)
}
