#' Fit and diagnose separable AR1 x AR1 field models
#'
#' @param formula Fixed-effects formula retaining design effects.
#' @param data Canonical `afs_data`.
#' @param design `AfsDesign`.
#' @param spec `AfsModelSpec` from `afs_ar1xar1()`.
#' @param engine Optional backend override.
#' @param method `"reml"` or `"bayes"`.
#' @param control Control list.
#' @param ... Additional backend arguments.
#' @details Hessian/Wald standard errors for rho are plug-in and optimistic
#'   on modest grids: in known-truth simulation on a 10x10 lattice, nominal
#'   95% Wald intervals for rho covered about 85-90%. Prefer profile or
#'   bootstrap/Bayesian intervals for rho; the retained diagnostics carry
#'   this coverage note beside `parameter_se`.
#' @return `afs_fit_ar1xar1()` returns S3 `afs_model`.
#' @examples
#' wheat <- read.csv(system.file("extdata", "afs_wheat_grid.csv", package="agriFieldSpatial"))
#' x <- afs_data(wheat,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("genotype","block"))
#' \dontrun{m <- afs_fit_ar1xar1(yield ~ genotype + factor(block), x, d); afs_ar1xar1_diagnose(m)}
#' \dontrun{afs_fit_ar1xar1(yield ~ genotype + factor(block), x, d, spec=afs_ar1xar1(rho_col=.3,estimate="row"))}
#' \dontrun{afs_ar1xar1_profile(afs_ar1xar1(), data=list(formula=yield ~ genotype + factor(block), data=x, design=d), rho_row=seq(0,.8,.2), rho_col=seq(0,.8,.2))}
#' @export
afs_fit_ar1xar1 <- function(formula, data, design = NULL, spec = afs_ar1xar1(),
                             engine = NULL, method = c("reml","bayes"), control = list(), ...) {
  dat <- afs_get_data(data); afs_design_guard_spatial(dat,design,formula)
  if (!afs_is_s7(spec,AfsModelSpec) || !identical(afs_prop(spec,"model_id"),"ar1xar1")) afs_abort("AFS_E_ARGUMENT","`spec` must be an AR1xAR1 `AfsModelSpec` from `afs_ar1xar1()`.")
  method <- afs_match(method,c("reml","bayes"),"method")
  rs <- afs_prop(spec,"residual_structure"); li <- afs_lattice_info(dat,rs$row,rs$col,TRUE)
  # Missing cells are admissible only when they are explicit in the canonical lattice contract.
  if (!li$complete) {
    fld <- afs_field(dat); declared <- afs_prop(fld,"missing_cells")
    if (is.null(declared)) afs_abort("AFS_E_AR1_GRID","Incomplete AR1xAR1 lattices require explicit missing-cell representation in `AfsField`.")
  }
  eng <- engine %||% afs_prop(spec,"backend")
  if (identical(eng,"auto")) eng <- "native_profile"
  if (method == "bayes" && eng != "INLA") afs_abort("AFS_E_BACKEND_CAPABILITY","Bayesian AR1xAR1 is available only through the validation-gated INLA route.")
  if (eng %in% c("INLA","asreml","sommer_profile")) {
    if (eng == "INLA") afs_abort("AFS_E_BACKEND_CAPABILITY","The dedicated INLA AR1xAR1 adapter remains validation-gated in 0.5.0. Use `native_profile` for the open reference fit or validate INLA locally before enabling this route.")
    if (eng == "asreml") afs_abort("AFS_E_BACKEND_MISSING","ASReml-R is a licensed expert validation backend and is never installed or required automatically.")
    if (eng == "sommer_profile" && !requireNamespace("sommer",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`sommer_profile` requires optional package `sommer`; use `native_profile` for the package-native reference solver.")
    if (eng == "sommer_profile") afs_warn("AFS_W_EXPERT_TIER","The 0.5.0 `sommer_profile` route uses the validated native profile objective as its numerical reference; local sommer cross-validation is required before inferential use.")
  }
  formula <- afs_add_design_fixed_terms(formula, design)
  random_groups <- afs_random_terms_from_design(design)
  formula_vars <- all.vars(afs_as_formula(formula))
  overlap_random_fixed <- intersect(random_groups, formula_vars)
  if (length(overlap_random_fixed)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Role(s) declared random in `AfsDesign` also appear as fixed terms in the AR1xAR1 formula: ", paste(overlap_random_fixed, collapse=", "), ". Remove the fixed occurrence or change the design policy explicitly."))
  }
  fit <- afs_ar1xar1_native_fit(afs_as_formula(formula),dat,rho_row=rs$rho_row,rho_col=rs$rho_col,
                                estimate=rs$estimate,nugget=rs$nugget,REML=identical(method,"reml"),
                                random_groups=random_groups,control=control)
  out <- afs_model_bundle(fit,dat,design,afs_as_formula(formula),if (eng=="sommer_profile") "sommer_profile" else "native_ar1xar1",
                          role="ar1xar1",REML=identical(method,"reml"),
                          routing_log=tibble::tibble(step="fit_ar1xar1",selected_engine=eng,method=method),
                          backend_diagnostics=list(rho_row=fit$rho_row,rho_col=fit$rho_col,sigma2=fit$sigma2,nugget=fit$nugget,random_variances=fit$random_variances,objective=fit$objective,convergence=fit$convergence,boundary=fit$boundary,boundary_detail=fit$boundary_detail,parameter_se=fit$parameter_se,parameter_se_coverage_note="Wald/Hessian SEs for rho under-cover on modest grids (about 85-90% for nominal 95% on 10x10 known-truth simulation); prefer profile/bootstrap/Bayesian intervals for rho",optimizer=fit$optimizer,missing_cells=nrow(li$missing_cells)))
  out$analysis_rows <- fit$analysis_rows; out$spatial_structure <- "ar1xar1"; out$spec <- spec
  out$rho_row <- fit$rho_row; out$rho_col <- fit$rho_col; out$spatial_variance <- fit$sigma2; out$nugget <- fit$nugget
  if (isTRUE(fit$boundary)) {
    bd <- fit$boundary_detail
    parts <- c(if (isTRUE(bd$rho_row)) "rho_row near |rho| = 1",
               if (isTRUE(bd$rho_col)) "rho_col near |rho| = 1",
               if (isTRUE(bd$sigma2)) "spatial variance near zero",
               if (isTRUE(bd$nugget)) "nugget near zero",
               if (length(bd$random) && any(bd$random)) paste0("random variance near zero: ", paste(names(bd$random)[bd$random], collapse=", ")),
               if (isTRUE(bd$clamp)) "parameter on the numerical clamp")
    afs_warn("AFS_W_BOUNDARY_ESTIMATE",paste0("AR1xAR1 boundary estimate (",paste(parts,collapse="; "),"); inspect the profile before interpretation and do not read Wald SEs at face value."))
  }
  if (!identical(as.integer(fit$convergence),0L)) afs_warn("AFS_W_OPTIMIZER_CONVERGENCE",paste0("AR1xAR1 optimizer did not report convergence (code ",fit$convergence,") from the selected start; the multi-start audit is in `backend_diagnostics$optimizer`."))
  out
}

#' @rdname afs_fit_ar1xar1
#' @param model_or_spec Fitted AR1xAR1 model or specification.
#' @param rho_row,rho_col Candidate correlation grids.
#' @param refine Refine around the best grid cell.
#' @param parallel Reserved parallel flag.
#' @export
afs_ar1xar1_profile <- function(model_or_spec, data = NULL,
                                 rho_row = seq(-0.9,0.9,0.1),
                                 rho_col = seq(-0.9,0.9,0.1),
                                 refine = TRUE, parallel = FALSE, ...) {
  afs_assert_flag(refine,"refine"); afs_assert_flag(parallel,"parallel")
  if (any(!is.finite(rho_row)) || any(abs(rho_row)>=1) || any(!is.finite(rho_col)) || any(abs(rho_col)>=1)) afs_abort("AFS_E_ARGUMENT","Profile rho grids must lie strictly inside (-1,1).")
  if (afs_is_model(model_or_spec)) {
    model <- model_or_spec; dat <- model$data; formula <- model$formula; design <- model$design
  } else if (afs_is_s7(model_or_spec,AfsModelSpec)) {
    if (!is.list(data) || is.null(data$data) || is.null(data$formula)) afs_abort("AFS_E_ARGUMENT","Profiling an unfitted spec requires `data = list(data=..., formula=..., design=...)`.")
    dat <- afs_get_data(data$data); formula <- afs_as_formula(data$formula); design <- data$design %||% NULL
  } else afs_abort("AFS_E_ARGUMENT","`model_or_spec` must be an AR1xAR1 `afs_model` or `AfsModelSpec`.")
  afs_design_guard_spatial(dat,design,formula)
  formula <- afs_add_design_fixed_terms(formula, design)
  overlap_random_fixed <- intersect(afs_random_terms_from_design(design), all.vars(formula))
  if (length(overlap_random_fixed)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Random design role(s) also occur as fixed terms in the profile formula: ", paste(overlap_random_fixed, collapse=", "), "."))
  grid <- expand.grid(rho_row=sort(unique(rho_row)),rho_col=sort(unique(rho_col)),KEEP.OUT.ATTRS=FALSE)
  val <- rep(NA_real_,nrow(grid)); status <- rep("failed",nrow(grid))
  for (i in seq_len(nrow(grid))) {
    z <- tryCatch(afs_ar1xar1_native_fit(formula,dat,rho_row=grid$rho_row[i],rho_col=grid$rho_col[i],estimate="none",nugget=TRUE,REML=TRUE,random_groups=afs_random_terms_from_design(design)),error=function(e) NULL)
    if (!is.null(z)) { val[i] <- z$objective; status[i] <- "ok" }
  }
  tab <- tibble::as_tibble(cbind(grid,objective=val,status=status))
  ok <- which(is.finite(val)); if (!length(ok)) afs_abort("AFS_E_BACKEND_CAPABILITY","All AR1xAR1 profile grid fits failed.")
  best <- ok[which.min(val[ok])]
  if (refine) {
    step_r <- if (length(unique(rho_row))>1) min(diff(sort(unique(rho_row)))) else .1
    step_c <- if (length(unique(rho_col))>1) min(diff(sort(unique(rho_col)))) else .1
    rr <- seq(max(-.98,grid$rho_row[best]-step_r),min(.98,grid$rho_row[best]+step_r),length.out=9)
    cc <- seq(max(-.98,grid$rho_col[best]-step_c),min(.98,grid$rho_col[best]+step_c),length.out=9)
    fine <- expand.grid(rho_row=rr,rho_col=cc,KEEP.OUT.ATTRS=FALSE); fv <- rep(NA_real_,nrow(fine))
    for(i in seq_len(nrow(fine))) {
      z <- tryCatch(afs_ar1xar1_native_fit(formula,dat,rho_row=fine$rho_row[i],rho_col=fine$rho_col[i],estimate="none",nugget=TRUE,REML=TRUE,random_groups=afs_random_terms_from_design(design)),error=function(e) NULL)
      if(!is.null(z)) fv[i] <- z$objective
    }
    fine$objective <- fv; fine$status <- ifelse(is.finite(fv),"ok","failed"); tab <- dplyr_bind_rows_base(tab,tibble::as_tibble(fine))
  }
  ord <- order(tab$objective,na.last=TRUE); tab <- tab[ord,,drop=FALSE]
  structure(list(table=tab,best=tab[1,,drop=FALSE],formula=formula,data_hash=attr(dat,"afs_hash",exact=TRUE),parallel=parallel),class="afs_ar1xar1_profile")
}

# internal base-only row binder to avoid a dplyr dependency
dplyr_bind_rows_base <- function(a,b) tibble::as_tibble(rbind(as.data.frame(a),as.data.frame(b)))

#' @rdname afs_fit_ar1xar1
#' @param model Fitted AR1xAR1 model.
#' @param profile Optional profile result.
#' @param checks Diagnostics to run.
#' @export
afs_ar1xar1_diagnose <- function(model, profile = NULL,
                                  checks = c("boundary","profile","residual","conditioning","prediction")) {
  if (!afs_is_model(model) || !identical(model$spatial_structure,"ar1xar1")) afs_abort("AFS_E_ARGUMENT","`model` must be an AR1xAR1 `afs_model`.")
  checks <- unique(checks); allowed <- c("boundary","profile","residual","conditioning","prediction")
  bad <- setdiff(checks,allowed); if(length(bad)) afs_abort("AFS_E_ARGUMENT",paste0("Unsupported AR1xAR1 diagnostic(s): ",paste(bad,collapse=", "),"."))
  f <- model$fit; rows <- list()
  if("boundary"%in%checks) rows[[length(rows)+1L]] <- data.frame(check="boundary",value=max(abs(c(model$rho_row,model$rho_col))),status=if(max(abs(c(model$rho_row,model$rho_col)))>=.95)"warning" else "ok",stringsAsFactors=FALSE)
  if("conditioning"%in%checks) {
    kap <- tryCatch(kappa(f$covariance,exact=TRUE),error=function(e) NA_real_)
    rows[[length(rows)+1L]] <- data.frame(check="conditioning",value=kap,status=if(is.finite(kap)&&kap>1e8)"warning" else "ok",stringsAsFactors=FALSE)
  }
  if("profile"%in%checks) {
    if(is.null(profile)) profile <- tryCatch(afs_ar1xar1_profile(model,rho_row=seq(max(-.9,model$rho_row-.3),min(.9,model$rho_row+.3),length.out=7),rho_col=seq(max(-.9,model$rho_col-.3),min(.9,model$rho_col+.3),length.out=7),refine=FALSE),error=function(e) NULL)
    curvature <- NA_real_; stat <- "unavailable"
    if(!is.null(profile) && nrow(profile$table)>=3) {
      z <- profile$table[is.finite(profile$table$objective),,drop=FALSE]; stat <- if(nrow(z)>=5 && diff(range(z$objective))<2) "warning" else "ok"; curvature <- if(nrow(z)) diff(range(z$objective)) else NA_real_
    }
    rows[[length(rows)+1L]] <- data.frame(check="profile",value=curvature,status=stat,stringsAsFactors=FALSE)
  }
  if("residual"%in%checks) {
    r <- f$residuals; rows[[length(rows)+1L]] <- data.frame(check="residual_sd",value=stats::sd(r),status=if(all(is.finite(r)))"ok" else "warning",stringsAsFactors=FALSE)
  }
  if("prediction"%in%checks) rows[[length(rows)+1L]] <- data.frame(check="prediction",value=NA_real_,status="not_scored_in_0.5.0",stringsAsFactors=FALSE)
  out <- tibble::as_tibble(do.call(rbind,rows)); structure(list(results=out,profile=profile,model_hash=model$model_hash),class="afs_ar1xar1_diagnostic")
}
