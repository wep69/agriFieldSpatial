# Internal likelihood geostatistics ------------------------------------------

afs_geostat_coord_data <- function(data) {
  roles <- attr(data,"afs_roles",exact=TRUE)
  if (!is.null(roles$x) && !is.null(roles$y)) {
    out <- data.frame(.afs_x=as.numeric(data[[roles$x]]),.afs_y=as.numeric(data[[roles$y]])); sys <- "xy"
  } else if (!is.null(roles$row) && !is.null(roles$col)) {
    out <- data.frame(.afs_x=as.numeric(data[[roles$col]]),.afs_y=as.numeric(data[[roles$row]])); sys <- "rowcol"
  } else afs_abort("AFS_E_COORDINATE_INVALID","Geostatistical likelihood fitting requires x/y or row/column coordinates.")
  list(coords=out,system=sys)
}

# Theta holds exactly the estimated covariance parameters.  With
# nugget = FALSE there is no log-nugget component at all: keeping a flat,
# unidentified dimension both wastes the optimizer and overcounts df/AICc
# by one (B5).
afs_geostat_unpack_theta <- function(theta, family, nugget) {
  if (nugget) return(afs_vgm_unpack_theta(theta, family))
  p <- afs_vgm_unpack_theta(c(log(1e-12), theta), family)
  p$nugget <- 0
  p
}

afs_geostat_native_nll <- function(theta, y, X, coords, family, method, nugget, anisotropy) {
  p <- afs_geostat_unpack_theta(theta, family, nugget)
  C <- tryCatch(afs_vgm_covariance(coords,family,p$nugget,p$psill,p$range,p$shape,anisotropy,jitter=1e-10),error=function(e) NULL)
  if (is.null(C)) return(1e100)
  R <- tryCatch(chol(C),error=function(e) NULL); if (is.null(R)) return(1e100)
  logdet <- 2*sum(log(diag(R)))
  CiX <- backsolve(R,forwardsolve(t(R),X)); Ciy <- backsolve(R,forwardsolve(t(R),y))
  XtCiX <- crossprod(X,CiX); XtCiy <- crossprod(X,Ciy)
  beta <- tryCatch(as.numeric(solve(XtCiX,XtCiy)),error=function(e) NULL); if (is.null(beta)) return(1e100)
  r <- y-as.numeric(X%*%beta); Cir <- backsolve(R,forwardsolve(t(R),r)); q <- sum(r*Cir)
  n <- length(y); pp <- ncol(X)
  if (method=="ml") return(0.5*(n*log(2*pi)+logdet+q))
  RX <- tryCatch(chol(XtCiX),error=function(e) NULL); if (is.null(RX)) return(1e100)
  logdetX <- 2*sum(log(diag(RX)))
  0.5*((n-pp)*log(2*pi)+logdet+logdetX+q)
}

afs_geostat_native_fit <- function(formula,data,covariance,nugget,anisotropy,method,control) {
  cc <- afs_geostat_coord_data(data); df <- as.data.frame(data); df$.afs_x<-cc$coords$.afs_x; df$.afs_y<-cc$coords$.afs_y
  mf <- stats::model.frame(formula,data=df,na.action=stats::na.omit)
  rows <- as.integer(rownames(mf)); if (anyNA(rows)) rows <- which(stats::complete.cases(stats::model.frame(formula,data=df,na.action=stats::na.pass)))
  y <- stats::model.response(mf); X <- stats::model.matrix(formula, data=mf); coords <- cc$coords[rows,,drop=FALSE]
  if (nrow(coords)!=length(y) || length(y)<=ncol(X)+3L) afs_abort("AFS_E_DESIGN_UNDEFINED","Too few complete observations remain for the requested joint geostatistical likelihood model.")
  if (anyDuplicated(paste(signif(coords$.afs_x,14),signif(coords$.afs_y,14),sep="::"))) afs_abort("AFS_E_DUPLICATE_CELL","Likelihood geostatistics requires unique observation coordinates.")
  ols <- stats::lm.fit(X,y); rr <- y-as.numeric(X%*%ols$coefficients); vr <- stats::var(rr); dm <- as.matrix(stats::dist(coords)); pos <- dm[upper.tri(dm) & dm>0]
  init <- list(nugget=if(nugget) max(vr*0.15,1e-8) else 1e-12, psill=max(vr*0.85,1e-8), range=max(stats::median(pos),1e-8), shape=if(covariance=="matern")0.5 else if(covariance=="cauchy")1 else NA_real_)
  theta0 <- afs_vgm_pack_start(init,covariance)
  if (!nugget) theta0 <- theta0[-1L]
  obj <- function(th) afs_geostat_native_nll(th,y,X,coords,covariance,method,nugget,anisotropy)
  op <- tryCatch(stats::optim(theta0,obj,method="BFGS",control=control),error=function(e)e); if(inherits(op,"error")) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Native geostatistical optimization failed: ",conditionMessage(op)))
  p <- afs_geostat_unpack_theta(op$par,covariance,nugget)
  C <- afs_vgm_covariance(coords,covariance,p$nugget,p$psill,p$range,p$shape,anisotropy,jitter=1e-10); Ci <- solve(C); XtCiX<-crossprod(X,Ci%*%X); beta<-as.numeric(solve(XtCiX,crossprod(X,Ci%*%y))); names(beta)<-colnames(X)
  fitted <- as.numeric(X%*%beta); resid <- y-fitted; n<-length(y); k<-length(op$par)+length(beta); ll <- -as.numeric(op$value); aic<- -2*ll+2*k; bic<- -2*ll+log(n)*k
  list(coefficients=beta,parameters=p,logLik=ll,aic=aic,bic=bic,objective=op$value,convergence=op$convergence,
       fitted=fitted,residuals=resid,analysis_rows=rows,covariance=C,formula=formula,method=method,family=covariance,anisotropy=anisotropy,
       model_matrix=X,response=y,coords=coords,optimizer=op)
}

#' Fit a joint likelihood geostatistical field model
#'
#' Fits the declared fixed/design mean structure and a continuous-space
#' covariance jointly. This is distinct from two-stage kriging of residuals.
#'
#' @param formula Fixed-effects formula.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign` used to verify data/design identity.
#' @param covariance Exponential, Gaussian, spherical, Matern, or Cauchy covariance.
#' @param nugget Estimate a nugget component.
#' @param anisotropy Optional list with `angle` and `ratio >= 1`.
#' @param method ML or REML.
#' @param engine `auto`, `native`, `nlme`, `georob`, or `geoR`.
#' @param ... Backend/control arguments.
#' @return An S3 `afs_model` with joint geostatistical likelihood diagnostics.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' afs_fit_geostat(yield ~ block + genotype, d, covariance="exponential", engine="native")
#' afs_fit_geostat(yield ~ block + genotype, d, covariance="gaussian", method="ml", engine="native")
#' \dontrun{afs_fit_geostat(yield ~ block + genotype, d, covariance="spherical", engine="nlme")}
#' @export
afs_fit_geostat <- function(formula, data, design = NULL,
                            covariance = c("exponential", "gaussian", "spherical", "matern", "cauchy"),
                            nugget = TRUE, anisotropy = NULL, method = c("reml", "ml"),
                            engine = c("auto", "nlme", "georob", "geoR", "native"), ...) {
  dat <- afs_get_data(data); formula <- afs_as_formula(formula); covariance <- afs_match(covariance,c("exponential","gaussian","spherical","matern","cauchy"),"covariance")
  afs_assert_flag(nugget,"nugget"); method <- afs_match(method,c("reml","ml"),"method"); engine<-afs_match(engine,c("auto","nlme","georob","geoR","native"),"engine")
  afs_assert_design_matches(dat,design)
  if(!is.null(anisotropy)) { if(!is.list(anisotropy)||is.null(anisotropy$angle)||is.null(anisotropy$ratio)||!is.finite(anisotropy$angle)||!is.finite(anisotropy$ratio)||anisotropy$ratio<1) afs_abort("AFS_E_VARIOGRAM_INVALID","`anisotropy` must contain finite `angle` and `ratio >= 1`.") }
  if(!is.null(design)) {
    pol <- afs_prop(design,"fixed_random_policy"); rnd <- pol$random_columns %||% character()
    if(length(rnd)) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("`afs_fit_geostat()` 0.4.0 is a correlated-residual fixed-mean likelihood model and cannot carry the declared random term(s): ",paste(rnd,collapse=", "),". Declare them fixed for this candidate or use a mixed spatial model layer (native AR1xAR1 with random groups, lme4/nlme mixed baselines)."))
  }
  selected <- engine
  if(engine=="auto") selected <- "native"
  dots <- list(...); control <- dots$control %||% list()
  if(selected=="native") {
    fit <- afs_geostat_native_fit(formula,dat,covariance,nugget,anisotropy,method,control)
    obj <- structure(list(coefficients=fit$coefficients, fitted.values=fit$fitted, residuals=fit$residuals,
                          logLik=fit$logLik,aic=fit$aic,bic=fit$bic,parameters=fit$parameters,covariance_matrix=fit$covariance,
                          analysis_rows=fit$analysis_rows,model_matrix=fit$model_matrix,response=fit$response,coords=fit$coords,
                          optimizer=fit$optimizer),class="afs_native_geostat_fit")
    out <- afs_model_bundle(obj,dat,design,formula,engine="native_geostat",role="geostatistical_likelihood",REML=identical(method,"reml"),
                            routing_log=tibble::tibble(step="fit_geostat",requested_engine=engine,selected_engine="native",covariance=covariance,method=method),
                            backend_diagnostics=list(covariance=covariance,parameters=fit$parameters,logLik=fit$logLik,aic=fit$aic,bic=fit$bic,anisotropy=anisotropy,convergence=fit$convergence))
    out$analysis_rows <- fit$analysis_rows; out$spatial_parameters<-fit$parameters; out$logLik<-fit$logLik; out$aic<-fit$aic; out$bic<-fit$bic; out$covariance_family<-covariance; out$anisotropy<-anisotropy
    # Weak-identification flags at fit time (not only in compare): a huge
    # shape or a range beyond the field extent is a boundary estimate.
    cc_rng <- afs_geostat_coord_data(dat)$coords[fit$analysis_rows,,drop=FALSE]
    extent <- max(stats::dist(cc_rng), na.rm=TRUE)
    reasons <- c(
      if (is.finite(fit$parameters$shape %||% NA_real_) && fit$parameters$shape > 10)
        paste0("fitted ",covariance," shape = ",signif(fit$parameters$shape,3)," is very large: shape/range are weakly identified and the covariance is near a limiting form"),
      if (is.finite(fit$parameters$range) && is.finite(extent) && fit$parameters$range > extent)
        paste0("fitted range (",signif(fit$parameters$range,3),") exceeds the field extent (",signif(extent,3),"): sill/range are weakly identified"))
    out$backend_diagnostics$boundary <- length(reasons) > 0L
    out$backend_diagnostics$boundary_reasons <- reasons
    if (length(reasons)) afs_warn("AFS_W_BOUNDARY_ESTIMATE", paste(reasons, collapse="; "))
    return(out)
  }
  if(selected=="nlme") {
    if(!requireNamespace("nlme",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `nlme` is not installed.")
    if(!is.null(anisotropy)) afs_abort("AFS_E_BACKEND_CAPABILITY","The nlme adapter does not silently translate the package anisotropy convention in release 0.4.0; use `engine='native'` for anisotropy.")
    if(!covariance %in% c("exponential","gaussian","spherical")) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("nlme does not provide the requested `",covariance,"` covariance in the validated 0.4.0 adapter."))
    cc<-afs_geostat_coord_data(dat); dd<-as.data.frame(dat); dd$.afs_x<-cc$coords$.afs_x; dd$.afs_y<-cc$coords$.afs_y
    corfun <- switch(covariance, exponential=nlme::corExp, gaussian=nlme::corGaus, spherical=nlme::corSpher)
    corobj <- corfun(form=~.afs_x+.afs_y,nugget=nugget)
    gls_control <- if (inherits(control, "glsControl")) control else do.call(nlme::glsControl, control)
    fm <- tryCatch(nlme::gls(formula,data=dd,correlation=corobj,method=if(method=="reml")"REML" else "ML",na.action=stats::na.exclude,control=gls_control),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("nlme geostatistical fit failed: ",conditionMessage(e))))
    out<-afs_model_bundle(fm,dat,design,formula,engine="nlme",role="geostatistical_likelihood",REML=identical(method,"reml"),routing_log=tibble::tibble(step="fit_geostat",requested_engine=engine,selected_engine="nlme",covariance=covariance,method=method),backend_diagnostics=list(covariance=covariance,correlation=stats::coef(fm$modelStruct$corStruct,unconstrained=FALSE)))
    out$covariance_family<-covariance; return(out)
  }
  if(selected=="geoR") {
    if(!requireNamespace("geoR",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `geoR` is not installed.")
    cc<-afs_geostat_coord_data(dat); mf<-stats::model.frame(formula,data=dat,na.action=stats::na.omit); rows<-as.integer(rownames(mf)); y<-stats::model.response(mf); X<-stats::model.matrix(formula, data=mf)
    geod<-list(coords=as.matrix(cc$coords[rows,,drop=FALSE]),data=as.numeric(y)); class(geod)<-"geodata"
    covm<-afs_geoR_cov_model(covariance); vr<-stats::var(y); rg<-stats::median(as.matrix(stats::dist(geod$coords))[upper.tri(as.matrix(stats::dist(geod$coords)))])
    tr<-structure(X,class=c("trend.spatial",class(X)))
    fm<-tryCatch(geoR::likfit(geod,trend=tr,ini.cov.pars=c(max(vr*.8,1e-8),max(rg,1e-8)),cov.model=covm,nugget=if(nugget)max(vr*.2,0) else 0,fix.nugget=!nugget,lik.method=if(method=="ml")"ML" else "REML",fix.kappa=!covariance%in%c("matern","cauchy"),kappa=if(covariance=="matern")0.5 else 1,fix.psiA=is.null(anisotropy),psiA=if(is.null(anisotropy))0 else anisotropy$angle*pi/180,fix.psiR=is.null(anisotropy),psiR=if(is.null(anisotropy))1 else anisotropy$ratio,messages=FALSE),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("geoR geostatistical fit failed: ",conditionMessage(e))))
    # Wrap geoR in a stable afs_model; residual extraction is handled below in model-utils.
    out<-afs_model_bundle(fm,dat,design,formula,engine="geoR",role="geostatistical_likelihood",REML=identical(method,"reml"),routing_log=tibble::tibble(step="fit_geostat",requested_engine=engine,selected_engine="geoR",covariance=covariance,method=method),backend_diagnostics=list(covariance=covariance,logLik=fm$loglik,parameters=list(nugget=fm$nugget,psill=fm$cov.pars[1],range=fm$cov.pars[2],shape=fm$kappa)))
    out$analysis_rows<-rows; out$covariance_family<-covariance; return(out)
  }
  if(selected=="georob") {
    if(!requireNamespace("georob",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `georob` is not installed.")
    if(!is.null(anisotropy)) afs_abort("AFS_E_BACKEND_CAPABILITY","The 0.4.0 georob adapter does not silently translate the package anisotropy convention; use `engine = 'native'` for anisotropic likelihood fitting.")
    if(!covariance %in% c("exponential","gaussian","spherical")) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("The validated 0.4.0 georob adapter covers exponential, Gaussian, and spherical covariance. Use `native` or `geoR` for `",covariance,"`."))
    cc <- afs_geostat_coord_data(dat); dd <- as.data.frame(dat); dd$.afs_x <- cc$coords$.afs_x; dd$.afs_y <- cc$coords$.afs_y
    mf <- stats::model.frame(formula,data=dd,na.action=stats::na.omit); rows <- as.integer(rownames(mf)); y <- stats::model.response(mf)
    dm <- as.matrix(stats::dist(cc$coords[rows,,drop=FALSE])); pos <- dm[upper.tri(dm) & dm > 0]; vr <- stats::var(y)
    vm <- switch(covariance, exponential="RMexp", gaussian="RMgauss", spherical="RMspheric")
    ctrl <- tryCatch(do.call(georob::control.georob, c(list(ml.method=if(method=="ml") "ML" else "REML"), control)),
                     error=function(e) afs_abort("AFS_E_ARGUMENT",paste0("Invalid georob control settings: ",conditionMessage(e))))
    fm <- tryCatch(georob::georob(formula,data=dd,locations=~.afs_x+.afs_y,variogram.model=vm,
                                  param=c(variance=max(vr*.8,1e-8),nugget=if(nugget)max(vr*.2,1e-8) else 0,scale=max(stats::median(pos),1e-8)),
                                  fit.param=c(variance=TRUE,nugget=isTRUE(nugget),scale=TRUE),
                                  tuning.psi=1000,control=ctrl,verbose=0),
                   error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("georob Gaussian (RE)ML fit failed: ",conditionMessage(e))))
    vo <- fm$variogram.object[[1L]]; pa <- vo$param
    out <- afs_model_bundle(fm,dat,design,formula,engine="georob",role="geostatistical_likelihood",REML=identical(method,"reml"),
                            routing_log=tibble::tibble(step="fit_geostat",requested_engine=engine,selected_engine="georob",covariance=covariance,method=method),
                            backend_diagnostics=list(covariance=covariance,logLik=fm$loglik,parameters=pa,converged=isTRUE(fm$converged),tuning.psi=fm$tuning.psi))
    out$analysis_rows <- rows; out$covariance_family <- covariance
    out$spatial_parameters <- list(nugget=unname(pa["nugget"]),psill=unname(pa["variance"]),range=unname(pa["scale"]),shape=NA_real_)
    out$logLik <- fm$loglik
    return(out)
  }
}
