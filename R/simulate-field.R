#' Simulate realistic field-error components
#'
#' Generates separable global/spatial, random-noise, and extraneous field
#' components. Components and all scaling factors remain in the returned truth
#' object so a user can reconstruct the final plot error exactly.
#'
#' @param layout An `AfsField` or `afs_data` field layout.
#' @param spatial_trend Optional trend/spatial specification. Native types include `linear`, `quadratic`, and a `spatial` list accepted by `afs_simulate_spatial()`.
#' @param noise Optional list with `variance`; defaults to unit raw noise before ratio scaling.
#' @param extraneous Optional list describing row, column, or serpentine strip effects.
#' @param ratio Optional named non-negative proportions for `spatial`, `noise`, and `extraneous`; normalized only when their sum differs from one, with the normalization recorded.
#' @param n Number of fields.
#' @param seed Reproducible seed.
#' @param engine `auto`, `FieldSimR`, or `native`.
#' @param ... Optional FieldSimR arguments when that backend is explicitly selected.
#' @return S3 `afs_simulation` with separable components.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' afs_simulate_field(afs_field(x), spatial_trend=list(type="linear",x=.4,y=-.2), ratio=c(spatial=.5,noise=.4,extraneous=.1), seed=101)
#' afs_simulate_field(afs_field(x), extraneous=list(type="row_strip",sd=1), ratio=c(spatial=.2,noise=.4,extraneous=.4), seed=102)
#' afs_simulate_field(afs_field(x), spatial_trend=list(type="spatial",model="matern",variance=1,range=4), n=2, seed=103, engine="native")
#' @export
afs_simulate_field <- function(layout, spatial_trend = NULL, noise = NULL,
                               extraneous = NULL, ratio = NULL,
                               n = 1, seed = NULL,
                               engine = c("auto","FieldSimR","native"), ...) {
  field <- afs_field(layout); n <- afs_assert_positive_integer(n,"n")
  engine <- afs_match(engine,c("auto","FieldSimR","native"),"engine")
  if (engine == "auto") engine <- "native"
  if (engine == "FieldSimR") {
    if (!requireNamespace("FieldSimR", quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING", "Backend `FieldSimR` is not installed.")
    afs_warn("AFS_W_EXPERT_TIER", "FieldSimR is an optional field-error simulator. Release 1.0.0 stores its raw output and backend call so local validation can confirm component conventions.")
    dots <- list(...)
    if (is.null(dots$fieldSimR_args) || !is.list(dots$fieldSimR_args)) {
      afs_abort("AFS_E_BACKEND_CAPABILITY", "The 1.0.0 FieldSimR adapter requires explicit `fieldSimR_args=list(...)` because FieldSimR supports a broader multi-environment parameterization than the package-level single-field wrapper.")
    }
    val <- tryCatch(do.call(FieldSimR::field_trial_error, dots$fieldSimR_args), error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY", paste0("FieldSimR call failed: ", conditionMessage(e))))
    seeds <- afs_sim_seed_stream(n,seed)
    return(afs_new_simulation(list(val), list(fieldSimR_args=dots$fieldSimR_args), seeds, field=field, engine="FieldSimR", component="field_error", backend_diagnostics=list(raw_backend_object=val)))
  }
  geo <- afs_field_coords(field); g <- geo$grid; N <- nrow(g)
  if (is.null(ratio)) ratio <- c(spatial=.5, noise=.5, extraneous=0)
  if (is.list(ratio)) ratio <- unlist(ratio, use.names=TRUE)
  if (!is.numeric(ratio) || is.null(names(ratio))) afs_abort("AFS_E_ARGUMENT", "`ratio` must be a named numeric vector/list with spatial, noise, and extraneous components.")
  full <- c(spatial=0, noise=0, extraneous=0); bad <- setdiff(names(ratio), names(full)); if(length(bad)) afs_abort("AFS_E_ARGUMENT", paste0("Unknown field-error ratio component(s): ",paste(bad,collapse=", "),"."))
  full[names(ratio)] <- as.numeric(ratio)
  if (any(!is.finite(full)) || any(full < 0) || sum(full) <= 0) afs_abort("AFS_E_ARGUMENT", "Field-error ratios must be finite, non-negative, and sum to a positive value.")
  raw_sum <- sum(full); norm_ratio <- full / raw_sum
  seeds <- afs_sim_seed_stream(n, seed)
  draws <- vector("list",n); scale_log <- vector("list",n)
  for(j in seq_len(n)) {
    sbase <- seeds[[j]]
    spatial <- rep(0,N)
    if (!is.null(spatial_trend)) {
      if (!is.list(spatial_trend)) afs_abort("AFS_E_ARGUMENT", "`spatial_trend` must be NULL or a named list.")
      typ <- as.character(spatial_trend$type %||% "linear")[1L]
      xx <- geo$coords$.afs_x; yy <- geo$coords$.afs_y
      if (typ == "linear") {
        spatial <- as.numeric(spatial_trend$x %||% 1) * scale(xx) + as.numeric(spatial_trend$y %||% 0) * scale(yy)
      } else if (typ == "quadratic") {
        sx <- as.numeric(scale(xx)); sy <- as.numeric(scale(yy)); spatial <- as.numeric(spatial_trend$x %||% 1)*sx + as.numeric(spatial_trend$y %||% 1)*sy + as.numeric(spatial_trend$x2 %||% .3)*sx^2 + as.numeric(spatial_trend$y2 %||% .3)*sy^2
      } else if (typ == "spatial") {
        args <- spatial_trend; args$type <- NULL
        ss <- do.call(afs_simulate_spatial, c(list(layout=field,n=1,seed=sbase+11L,engine="native"), args))
        spatial <- ss$draws[[1L]]$spatial
      } else afs_abort("AFS_E_ARGUMENT", "Native `spatial_trend$type` must be linear, quadratic, or spatial.")
    }
    nvar <- as.numeric((noise %||% list())$variance %||% 1)
    if (!is.finite(nvar) || nvar < 0) afs_abort("AFS_E_ARGUMENT", "`noise$variance` must be non-negative and finite.")
    eps <- afs_with_seed(sbase+23L, stats::rnorm(N, sd=sqrt(nvar)))
    ext <- rep(0,N)
    if (!is.null(extraneous)) {
      if (!is.list(extraneous)) afs_abort("AFS_E_ARGUMENT", "`extraneous` must be NULL or a named list.")
      typ <- as.character(extraneous$type %||% "row_strip")[1L]; sdv <- as.numeric(extraneous$sd %||% 1)
      if (!is.finite(sdv)||sdv<0) afs_abort("AFS_E_ARGUMENT","`extraneous$sd` must be non-negative and finite.")
      if (typ %in% c("row_strip","column_strip")) {
        coord <- if(typ=="row_strip") g$row else g$col
        if (all(!is.finite(coord))) afs_abort("AFS_E_COORDINATE_INVALID", "Row/column extraneous simulation requires row/column geometry.")
        lev <- sort(unique(coord)); vals <- afs_with_seed(sbase+37L, stats::rnorm(length(lev),sd=sdv)); names(vals)<-as.character(lev); ext <- vals[as.character(coord)]
      } else if (typ == "serpentine") {
        ord <- afs_prop(field,"metadata")$acquisition_order %||% seq_len(N); vals <- rep(c(-1,1),length.out=N)*sdv; ext[ord] <- vals
      } else afs_abort("AFS_E_ARGUMENT", "Native extraneous type must be row_strip, column_strip, or serpentine.")
    }
    raws <- list(spatial=as.numeric(spatial),noise=as.numeric(eps),extraneous=as.numeric(ext))
    scaled <- list(); factors <- numeric(3); names(factors)<-names(norm_ratio)
    for(nm in names(norm_ratio)) {
      z <- afs_standardize_component(raws[[nm]]); factors[[nm]] <- sqrt(norm_ratio[[nm]])
      scaled[[nm]] <- factors[[nm]] * z
    }
    total <- Reduce(`+`,scaled)
    draws[[j]] <- data.frame(g, spatial=scaled$spatial, noise=scaled$noise, extraneous=scaled$extraneous, field_error=total, replicate=j, stringsAsFactors=FALSE)
    scale_log[[j]] <- list(raw_sd=vapply(raws,stats::sd,numeric(1)),ratio=norm_ratio,scale_factor=factors)
  }
  truth <- list(ratio_requested=full,ratio_normalized=norm_ratio,ratio_raw_sum=raw_sum,spatial_trend=spatial_trend,noise=noise,extraneous=extraneous,scaling=scale_log,components_remain_separate=TRUE)
  routing <- tibble::tibble(step="simulate_field",selected_engine="native",n=n,ratio=paste(names(norm_ratio),signif(norm_ratio,4),sep="=",collapse=";"))
  afs_new_simulation(draws,truth,seeds,field=field,engine="native",component="field_error",routing_log=routing)
}
