#' Fit a continuous-space Matern field through the INLA SPDE framework
#'
#' This is an advanced Tier-2 route. The mesh and PC-prior settings are retained
#' in the fitted object so that the analysis is auditable and reproducible.
#'
#' @param formula Fixed-effects formula.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`.
#' @param coordinates Length-two coordinate column names.
#' @param mesh Optional prebuilt INLA mesh.
#' @param prior_range PC prior pair passed to `inla.spde2.pcmatern()`.
#' @param prior_sigma PC prior pair passed to `inla.spde2.pcmatern()`.
#' @param family INLA response family. Version 0.5.0 supports Gaussian, Poisson, and binary Bernoulli/binomial responses; aggregated binomial trials are not yet routed.
#' @param engine Must be `"INLA"`.
#' @param control Optional list with `max.edge`, `cutoff`, and/or INLA controls.
#' @param ... Additional arguments passed to `INLA::inla()`.
#' @return S3 `afs_model` wrapping the INLA fit and SPDE metadata.
#' @examples
#' \dontrun{m <- afs_fit_spde(yield ~ genotype + factor(block), field_xy, design_xy, coordinates=c("x","y"))}
#' \dontrun{m <- afs_fit_spde(yield ~ genotype, field_xy, design_xy, prior_range=c(20,.05), prior_sigma=c(5,.05))}
#' \dontrun{afs_spatial_trend(m, se=TRUE)}
#' @export
afs_fit_spde <- function(formula, data, design = NULL, coordinates = c("x","y"),
                         mesh = NULL, prior_range = NULL, prior_sigma = NULL,
                         family = "gaussian", engine = "INLA", control = list(), ...) {
  dat <- afs_get_data(data); afs_design_guard_spatial(dat,design,formula)
  if(!identical(engine,"INLA")) afs_abort("AFS_E_ARGUMENT","`engine` must be `INLA` for `afs_fit_spde()`.")
  if(!is.character(family) || length(family) != 1L || is.na(family) || !family %in% c("gaussian","poisson","binomial")) afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.5.0 validates the INLA SPDE adapter only for `gaussian`, `poisson`, and `binomial` families.")
  if(!requireNamespace("INLA",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The INLA backend is not installed. Install it only from the official R-INLA repository when this expert route is required.")
  if(!is.character(coordinates)||length(coordinates)!=2L) afs_abort("AFS_E_COORDINATE_INVALID","`coordinates` must contain exactly two column names.")
  coordinates <- vapply(coordinates,function(z) afs_col(dat,z,"coordinates",TRUE),character(1))
  loc <- as.matrix(dat[,coordinates,drop=FALSE]); storage.mode(loc) <- "double"
  if(any(!is.finite(loc))) afs_abort("AFS_E_COORDINATE_INVALID","SPDE coordinates must be finite and complete.")
  if(anyDuplicated(data.frame(x=signif(loc[,1],14),y=signif(loc[,2],14)))) afs_abort("AFS_E_COORDINATE_INVALID","Duplicate SPDE locations are not accepted by the 0.5.0 adapter without an explicit replicate model.")
  extent <- max(diff(range(loc[,1])),diff(range(loc[,2])))
  if(!is.finite(extent)||extent<=0) afs_abort("AFS_E_COORDINATE_INVALID","SPDE coordinates must span a non-zero two-dimensional domain.")
  family <- as.character(family)[1L]
  if (!family %in% c("gaussian", "poisson", "binomial")) afs_abort("AFS_E_BACKEND_CAPABILITY", "Release 0.5.0 validates the INLA-SPDE adapter only for gaussian, Poisson, and binary binomial responses. Other INLA families require an explicit future adapter.")
  f <- afs_add_design_fixed_terms(formula, design); mf <- stats::model.frame(f,data=as.data.frame(dat),na.action=stats::na.omit)
  rows <- suppressWarnings(as.integer(rownames(mf))); if(anyNA(rows)) rows <- match(rownames(mf),rownames(dat))
  y_raw <- stats::model.response(mf)
  if (is.matrix(y_raw) || is.data.frame(y_raw)) afs_abort("AFS_E_BACKEND_CAPABILITY", "The 0.5.0 INLA-SPDE adapter accepts a one-column response only. Aggregated binomial successes/trials require a dedicated Ntrials adapter and are not converted silently.")
  y <- as.numeric(y_raw)
  if (family == "poisson" && any(y < 0 | abs(y - round(y)) > sqrt(.Machine$double.eps))) afs_abort("AFS_E_ARGUMENT", "Poisson SPDE responses must be non-negative integer counts.")
  if (family == "binomial" && any(!y %in% c(0, 1))) afs_abort("AFS_E_BACKEND_CAPABILITY", "Release 0.5.0 supports binary 0/1 responses for INLA-SPDE binomial models; aggregated/proportion responses require an explicit trials contract.")
  X <- stats::model.matrix(f,data=mf)
  loc_fit <- loc[rows,,drop=FALSE]
  if(is.null(prior_range)) prior_range <- c(extent/5,0.05)
  if(is.null(prior_sigma)) prior_sigma <- c(max(stats::sd(y,na.rm=TRUE),sqrt(.Machine$double.eps)),0.05)
  if(!is.numeric(prior_range)||length(prior_range)!=2L||any(!is.finite(prior_range))||prior_range[1]<=0||prior_range[2]<=0||prior_range[2]>=1) afs_abort("AFS_E_ARGUMENT","`prior_range` must be c(range0, probability) with range0 > 0 and probability in (0,1).")
  if(!is.numeric(prior_sigma)||length(prior_sigma)!=2L||any(!is.finite(prior_sigma))||prior_sigma[1]<=0||prior_sigma[2]<=0||prior_sigma[2]>=1) afs_abort("AFS_E_ARGUMENT","`prior_sigma` must be c(sigma0, probability) with sigma0 > 0 and probability in (0,1).")
  if(is.null(mesh)) {
    max.edge <- control$max.edge %||% c(extent/12,extent/4); cutoff <- control$cutoff %||% extent/100
    mesh <- tryCatch(INLA::inla.mesh.2d(loc=loc_fit,max.edge=max.edge,cutoff=cutoff),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("INLA mesh construction failed: ",conditionMessage(e))))
  }
  spde <- tryCatch(INLA::inla.spde2.pcmatern(mesh,prior.range=prior_range,prior.sigma=prior_sigma),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("INLA SPDE model construction failed: ",conditionMessage(e))))
  A <- INLA::inla.spde.make.A(mesh=mesh,loc=loc_fit); idx <- INLA::inla.spde.make.index(".afs_spatial",spde$n.spde)
  Xdf <- as.data.frame(X); names(Xdf) <- make.names(names(Xdf),unique=TRUE)
  fixed_names <- names(Xdf)
  random_groups <- afs_random_terms_from_design(design)
  overlap_random_fixed <- intersect(random_groups, all.vars(f))
  if (length(overlap_random_fixed)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Role(s) declared random in `AfsDesign` also appear as fixed terms in the SPDE formula: ", paste(overlap_random_fixed, collapse=", "), "."))
  }
  random_terms <- character()
  if (length(random_groups)) {
    for (j in seq_along(random_groups)) {
      g <- random_groups[j]
      code_name <- paste0(".afs_re_", j)
      Xdf[[code_name]] <- as.integer(as.factor(dat[[g]][rows]))
      random_terms <- c(random_terms, paste0("f(", code_name, ", model='iid')"))
    }
  }
  stack <- INLA::inla.stack(data=list(.afs_y=y),A=list(1,A),effects=list(Xdf,.afs_spatial=idx$.afs_spatial),tag="est")
  rhs <- paste(c(fixed_names,random_terms,"f(.afs_spatial, model=spde)"),collapse=" + ")
  finla <- stats::as.formula(paste(".afs_y ~ -1 +",rhs))
  inla_args <- c(list(formula=finla,family=family,data=INLA::inla.stack.data(stack),control.predictor=list(A=INLA::inla.stack.A(stack),compute=TRUE),control.compute=list(dic=TRUE,waic=TRUE,cpo=TRUE),verbose=FALSE),control$inla %||% list(),list(...))
  fit <- tryCatch(do.call(INLA::inla,inla_args),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("INLA SPDE fit failed: ",conditionMessage(e))))
  idx_est <- INLA::inla.stack.index(stack,"est")$data
  fitted_vals <- fit$summary.fitted.values[idx_est,,drop=FALSE]
  spatial_sum <- fit$summary.random$.afs_spatial
  if(!is.null(spatial_sum)) {
    # Mesh-node summaries are retained with node coordinates; this is not silently
    # presented as an observation-grid surface.
    ml <- mesh$loc[,1:2,drop=FALSE]
    spatial_sum <- data.frame(x=ml[,1],y=ml[,2],mean=spatial_sum$mean,sd=spatial_sum$sd,q025=spatial_sum$`0.025quant`,q975=spatial_sum$`0.975quant`)
  }
  dummy <- structure(list(residuals=y-fitted_vals$mean, fitted.values=fitted_vals$mean),class="afs_inla_residual_adapter")
  out <- afs_model_bundle(dummy,dat,design,f,"INLA_spde",role="spde",REML=NULL,
                          routing_log=tibble::tibble(step="fit_spde",selected_engine="INLA",family=as.character(family)[1]),
                          backend_diagnostics=list(prior_range=prior_range,prior_sigma=prior_sigma,mesh_nodes=mesh$n,random_groups=random_groups,validation_tier="tier2",waic=fit$waic$waic %||% NA_real_,dic=fit$dic$dic %||% NA_real_))
  out$fit <- fit; out$analysis_rows <- rows; out$spatial_structure <- "spde_matern"; out$mesh <- mesh; out$spde <- spde; out$stack <- stack; out$spatial_summary <- spatial_sum; out$fitted_summary <- fitted_vals; out$priors <- list(range=prior_range,sigma=prior_sigma)
  afs_warn("AFS_W_EXPERT_TIER","SPDE fitting is a Tier-2 route. Mesh, coordinate scale, priors and posterior diagnostics must be reported.")
  out
}
