#' Simulate a spatial process on a field layout
#'
#' Generates a Gaussian spatial process independently of treatment effects. The
#' native engine is a transparent covariance-matrix reference implementation;
#' `gstat` is an optional Tier-1 simulation backend and GSTools remains Tier 3.
#'
#' @param layout An `AfsField`, `afs_data`, or object accepted by `afs_field()`.
#' @param model Covariance family.
#' @param variance Structured spatial variance.
#' @param range Positive covariance range/scale parameter. If `NULL`, a documented geometry-based default is used.
#' @param nugget Non-negative independent nugget variance.
#' @param anisotropy Optional geometric anisotropy list with `angle` and `ratio`.
#' @param conditional If `TRUE`, condition the native Gaussian simulation on finite values supplied in `data`.
#' @param data Optional numeric vector aligned to the layout, with `NA` at unobserved cells, for conditional simulation.
#' @param n Number of simulated fields.
#' @param seed Reproducible seed.
#' @param engine `gstat`, `GSTools`, or `native`.
#' @param ... Backend-specific controls.
#' @return S3 `afs_simulation` retaining covariance truth and seed streams.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' afs_simulate_spatial(afs_field(x), model="matern", variance=1, range=4, n=2, seed=91, engine="native")
#' afs_simulate_spatial(afs_field(x), model="exponential", variance=.7, range=3, anisotropy=list(angle=90,ratio=2), seed=92, engine="native")
#' z <- rep(NA_real_, nrow(x)); z[c(1,12,80)] <- c(-.2,.8,.1)
#' afs_simulate_spatial(afs_field(x), model="gaussian", variance=1, range=5, conditional=TRUE, data=z, seed=93, engine="native")
#' @export
afs_simulate_spatial <- function(layout, model = "matern", variance = 1,
                                 range = NULL, nugget = 0, anisotropy = NULL,
                                 conditional = FALSE, data = NULL,
                                 n = 1, seed = NULL,
                                 engine = c("gstat","GSTools","native"), ...) {
  field <- afs_field(layout)
  afs_assert_flag(conditional, "conditional")
  n <- afs_assert_positive_integer(n, "n")
  if (!is.numeric(variance) || length(variance) != 1L || !is.finite(variance) || variance < 0) afs_abort("AFS_E_VARIOGRAM_INVALID", "`variance` must be a non-negative finite scalar.")
  if (!is.numeric(nugget) || length(nugget) != 1L || !is.finite(nugget) || nugget < 0) afs_abort("AFS_E_VARIOGRAM_INVALID", "`nugget` must be a non-negative finite scalar.")
  auto_engine <- length(engine) > 1L
  engine <- afs_match(engine, c("gstat","GSTools","native"), "engine")
  fam <- gsub("-", "_", tolower(as.character(model)[1L]))
  supported_native <- c("exponential","gaussian","spherical","matern","stable","cauchy","generalized_cauchy")
  if (!fam %in% supported_native) afs_abort("AFS_E_VARIOGRAM_INVALID", paste0("Release 1.0.0 simulation does not validate covariance family `", fam, "` for Gaussian field generation."))
  geo <- afs_field_coords(field); coords <- geo$coords
  D <- as.matrix(stats::dist(as.matrix(coords)))
  dpos <- D[D > 0 & is.finite(D)]
  if (is.null(range)) range <- if (length(dpos)) stats::median(dpos) else 1
  if (!is.numeric(range) || length(range) != 1L || !is.finite(range) || range <= 0) afs_abort("AFS_E_VARIOGRAM_INVALID", "`range` must be a positive finite scalar.")
  shape <- list(...)$shape %||% if (fam == "matern") 0.5 else if (fam == "stable") 1 else NULL
  C <- afs_vgm_covariance(coords, fam, nugget = nugget, psill = variance, range = range, shape = shape, anisotropy = anisotropy, jitter = 0)
  # Validate before an optional backend call so stable package conditions are raised first.
  invisible(afs_rmvnorm_cov(C, n = 1L, seed = 1L))

  if (auto_engine) engine <- if (requireNamespace("gstat", quietly = TRUE)) "gstat" else "native"
  if (engine == "GSTools") {
    if (!requireNamespace("reticulate", quietly = TRUE) || !reticulate::py_module_available("gstools")) afs_abort("AFS_E_BACKEND_MISSING", "GSTools is not available through the optional reticulate bridge.")
    afs_warn("AFS_W_EXPERT_TIER", "GSTools simulation is Tier 3. Release 1.0.0 requires a locally validated Python bridge before interpreting cross-engine differences.")
    afs_abort("AFS_E_BACKEND_CAPABILITY", "The public GSTools adapter is intentionally not translated automatically in release 1.0.0; use the native or gstat route, or supply an externally validated developer bridge.")
  }
  if (conditional && engine != "native") afs_abort("AFS_E_BACKEND_CAPABILITY", "Conditional simulation in the 1.0.0 public API is validated only for the native Gaussian covariance reference engine.")

  seeds <- afs_sim_seed_stream(n, seed)
  out <- matrix(NA_real_, nrow = nrow(coords), ncol = n)
  backend_diag <- list(covariance_min_eigen = min(eigen((C+t(C))/2, symmetric=TRUE, only.values=TRUE)$values))

  if (engine == "native") {
    if (!conditional) {
      for (j in seq_len(n)) out[,j] <- as.numeric(afs_rmvnorm_cov(C, n=1L, seed=seeds[[j]]))
    } else {
      if (!is.numeric(data) || length(data) != nrow(coords)) afs_abort("AFS_E_ARGUMENT", "Conditional native simulation requires numeric `data` aligned to all layout cells, with NA at cells to simulate.")
      obs <- which(is.finite(data)); mis <- which(!is.finite(data))
      if (!length(obs) || !length(mis)) afs_abort("AFS_E_ARGUMENT", "Conditional simulation requires at least one finite conditioning value and at least one unobserved cell.")
      Coo <- C[obs,obs,drop=FALSE]; Cmo <- C[mis,obs,drop=FALSE]; Cmm <- C[mis,mis,drop=FALSE]
      inv <- tryCatch(solve(Coo), error=function(e) afs_abort("AFS_E_VARIOGRAM_INVALID", "Conditioning covariance is singular under the requested spatial parameters."))
      mu <- as.numeric(Cmo %*% inv %*% as.numeric(data[obs]))
      V <- Cmm - Cmo %*% inv %*% t(Cmo); V <- (V+t(V))/2
      for (j in seq_len(n)) {
        z <- numeric(nrow(coords)); z[obs] <- data[obs]
        z[mis] <- mu + as.numeric(afs_rmvnorm_cov(V, n=1L, seed=seeds[[j]]))
        out[,j] <- z
      }
      backend_diag$conditional_observed <- length(obs)
      backend_diag$conditional_unobserved <- length(mis)
    }
  } else {
    if (!requireNamespace("gstat", quietly = TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `gstat` is not installed.")
    if (!fam %in% c("exponential","gaussian","spherical","matern")) afs_abort("AFS_E_BACKEND_CAPABILITY", "The 1.0.0 public gstat simulation adapter is validated for exponential, Gaussian, spherical, and Matern covariance families.")
    gcode <- c(exponential="Exp", gaussian="Gau", spherical="Sph", matern="Mat")[[fam]]
    kappa <- if (fam == "matern") as.numeric(shape %||% 0.5) else 0.5
    vm <- gstat::vgm(psill=variance, model=gcode, range=range, nugget=nugget, kappa=kappa, anis=if(is.null(anisotropy)) NULL else c(anisotropy$angle, 1/as.numeric(anisotropy$ratio)))
    newd <- data.frame(.afs_x=coords$.afs_x,.afs_y=coords$.afs_y)
    for (j in seq_len(n)) {
      sim <- afs_with_seed(seeds[[j]], {
        gs <- gstat::gstat(id="sim", formula=sim~1, locations=~.afs_x+.afs_y, dummy=TRUE, beta=0, model=vm)
        stats::predict(gs, newdata=newd, nsim=1)
      })
      scol <- grep("sim[0-9]+$|sim\\.sim", names(sim), value=TRUE)
      if (!length(scol)) scol <- grep("sim", names(sim), value=TRUE)
      if (!length(scol)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The gstat simulation adapter did not return a recognizable simulated-field column.")
      out[,j] <- as.numeric(sim[[scol[[length(scol)]]]])
    }
  }
  colnames(out) <- paste0("sim", seq_len(n))
  draws <- lapply(seq_len(n), function(j) data.frame(geo$grid, spatial = out[,j], replicate = j, stringsAsFactors=FALSE))
  truth <- list(model=fam, variance=variance, range=range, nugget=nugget, shape=shape, anisotropy=anisotropy, conditional=conditional, coordinate_system=geo$system, covariance=C)
  routing <- tibble::tibble(step="simulate_spatial", requested_engine=if(auto_engine) "auto" else engine, selected_engine=engine, family=fam, n=n, seed=as.integer(seed %||% 260901L))
  afs_new_simulation(draws, truth, seeds, field=field, engine=engine, component="spatial", routing_log=routing, backend_diagnostics=backend_diag)
}
