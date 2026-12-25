#' Extract BLUE-like and BLUP-like genetic estimands
#'
#' BLUEs are adjusted fixed-effect means averaged with equal weights over the
#' other declared fixed factors (numeric covariates at their observed mean).
#' They are computed natively by GLS for classical, lme4, nlme and the native
#' geostatistical/AR1xAR1 engines, so spatial candidates expose the same
#' estimands (and SEDs from the full estimand covariance) as baselines.
#' BLUPs for a random genotype are available through lme4, SpATS (point only)
#' and the native AR1xAR1 mixed-model equations when the genotype was fitted
#' as a random grouping term. Reliability uses conditional PEV (known fixed
#' effects); the marginal PEV column additionally carries fixed-effect
#' uncertainty, which cancels in SEDs and in Cullis heritability. The `pev`
#' column is the prediction-error variance of the random effect `u` itself
#' (declared in `pev_definition`), NOT of the reported estimate when
#' `include_fixed = TRUE` adds the common fixed-part mean: that common
#' component cancels in differences, so `sqrt(pev)` must not be read as the
#' standard error of the location-shifted estimate. Intervals use the
#' conditional PEV. Intervals for spatial/mixed engines use a Normal critical
#' value with plug-in covariance parameters: covariance-parameter uncertainty
#' is not propagated (use the bootstrap/Bayesian layer for that).
#'
#' @param model Fitted `afs_model`.
#' @param term Declared genotype/treatment role or column name.
#' @param vcov Return an estimand covariance matrix when available.
#' @param interval Add uncertainty intervals when supported.
#' @param level Interval confidence level.
#' @param transform Optional monotone transformation applied coherently to
#'   estimates, standard errors (delta method), intervals and covariance.
#' @param include_fixed For BLUPs, add the fixed-part mean averaged over the
#'   declared fixed factors (not only the reference-level intercept).
#' @param reliability Attach prediction reliability when supported.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_genetic` object with an aligned estimate table and metadata.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
#' afs_blue(m,"genotype")
#' afs_sed(m,"genotype",summary="mean")
#' mg <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,d,engine="native")
#' afs_blue(mg,"genotype")
#' afs_sed(mg,"genotype",summary="mean")
#' @export
afs_blue <- function(model, term="genotype", vcov=TRUE, interval=TRUE, level=0.95, transform=NULL, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`."); afs_assert_flag(vcov,"vcov"); afs_assert_flag(interval,"interval")
  if(!is.numeric(level)||length(level)!=1L||!is.finite(level)||level<=0||level>=1) afs_abort("AFS_E_ARGUMENT","`level` must lie strictly between 0 and 1.")
  col <- afs_genetic_column(model,term); role<-afs_genetic_term_role(model,col); if(role=="random") afs_abort("AFS_E_DESIGN_UNDEFINED",paste0("`",col,"` is declared random; request BLUPs rather than BLUEs."))
  native <- afs_blue_native(model, col, level)
  if (!is.null(native)) {
    tab <- native$estimates; V <- if (vcov) native$vcov else NULL
    if (!interval) tab$lower <- tab$upper <- NULL
    out <- structure(list(estimates=tab,term=col,type="BLUE",engine=model$engine,vcov=V,level=level,df=native$df,model_hash=model$model_hash),class="afs_genetic")
    return(afs_genetic_transform(out, transform))
  }
  if(!requireNamespace("emmeans",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`afs_blue()` requires optional package `emmeans` for this backend's adjusted fixed estimands.")
  dat <- as.data.frame(model$data)[model$analysis_rows %||% seq_len(nrow(model$data)), , drop=FALSE]
  emm <- tryCatch(emmeans::emmeans(model$fit, specs=stats::as.formula(paste0("~",col)), data=dat, ...),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Adjusted fixed estimands are unavailable for engine `",model$engine,"`: ",conditionMessage(e))))
  sm <- as.data.frame(summary(emm,infer=c(interval,interval),level=level)); estcol <- intersect(c("emmean","response","prob"),names(sm))[1L]; if(is.na(estcol)) estcol <- names(sm)[vapply(sm,is.numeric,logical(1))][1L]
  tab <- tibble::tibble(level=as.character(sm[[col]]),estimate=as.numeric(sm[[estcol]])); if("SE"%in%names(sm))tab$se<-sm$SE; lo<-grep("lower",names(sm),value=TRUE,ignore.case=TRUE)[1L]; hi<-grep("upper",names(sm),value=TRUE,ignore.case=TRUE)[1L]; if(interval&&!is.na(lo)&&!is.na(hi)){tab$lower<-sm[[lo]];tab$upper<-sm[[hi]]}
  V <- if(vcov) tryCatch(as.matrix(stats::vcov(emm)),error=function(e)NULL) else NULL
  if (!is.null(V)) dimnames(V) <- list(tab$level, tab$level)
  out <- structure(list(estimates=tab,term=col,type="BLUE",engine=model$engine,vcov=V,level=level,model_hash=model$model_hash),class="afs_genetic")
  afs_genetic_transform(out, transform)
}

# Coherent monotone transform: estimate, delta-method SE/covariance and
# transformed interval endpoints (swapped when decreasing).
afs_genetic_transform <- function(out, transform) {
  if (is.null(transform)) return(out)
  if (!is.function(transform)) afs_abort("AFS_E_ARGUMENT","`transform` must be NULL or a function.")
  tab <- out$estimates; est <- tab$estimate
  h <- 1e-6 * pmax(1, abs(est))
  deriv <- (transform(est + h) - transform(est - h)) / (2 * h)
  if (any(!is.finite(deriv))) afs_abort("AFS_E_ARGUMENT","`transform` is not finite/differentiable at the estimates.")
  tab$estimate <- transform(est)
  if ("se" %in% names(tab)) tab$se <- abs(deriv) * tab$se
  if (all(c("lower","upper") %in% names(tab))) {
    lo <- transform(tab$lower); hi <- transform(tab$upper)
    tab$lower <- pmin(lo, hi); tab$upper <- pmax(lo, hi)
  }
  out$estimates <- tab
  if (!is.null(out$vcov)) out$vcov <- out$vcov * tcrossprod(deriv)
  out$transformed <- TRUE
  out
}

# Reference grid: equal weights over other fixed factors, numeric covariates
# at their mean. `term=NULL` gives the overall fixed-part mean row.
afs_reference_grid <- function(model, term = NULL) {
  dat <- as.data.frame(model$data)[model$analysis_rows %||% seq_len(nrow(model$data)), , drop=FALSE]
  vars <- all.vars(stats::delete.response(stats::terms(afs_as_formula(model$formula))))
  vars <- setdiff(vars, term)
  grid_list <- list()
  if (!is.null(term)) {
    v <- dat[[term]]
    lev <- if (is.factor(v)) levels(v) else sort(unique(v[!is.na(v)]))
    grid_list[[term]] <- lev
  }
  for (vname in vars) {
    v <- dat[[vname]]
    if (is.null(v)) next
    if (is.factor(v) || is.character(v) || is.logical(v)) {
      grid_list[[vname]] <- if (is.factor(v)) levels(v) else sort(unique(as.character(v[!is.na(v)])))
    } else if (is.numeric(v) && length(unique(v[!is.na(v)])) <= 12L &&
               grepl(paste0("factor\\s*\\(\\s*`?", vname), paste(deparse(model$formula), collapse=""))) {
      grid_list[[vname]] <- sort(unique(v[!is.na(v)]))
    } else if (is.numeric(v)) {
      grid_list[[vname]] <- mean(v, na.rm=TRUE)
    }
  }
  if (!length(grid_list)) return(data.frame(row.names=1L))
  grid <- expand.grid(grid_list, KEEP.OUT.ATTRS=FALSE, stringsAsFactors=FALSE)
  # Restore factor columns so model.matrix uses the training levels.
  for (vname in names(grid)) {
    v <- dat[[vname]]
    if (is.factor(v)) grid[[vname]] <- factor(grid[[vname]], levels=levels(v))
  }
  grid
}

afs_fixed_beta_vcov <- function(model) {
  fit <- model$fit
  if (model$engine == "native_geostat") {
    X <- fit$model_matrix; V <- fit$covariance_matrix; beta <- fit$coefficients
    Vi <- tryCatch(solve(V), error=function(e) NULL); if (is.null(Vi)) return(NULL)
    Vb <- tryCatch(solve(crossprod(X, Vi %*% X)), error=function(e) NULL)
    if (is.null(Vb)) return(NULL)
    return(list(beta=beta, vcov=Vb, X=X, df=Inf))
  }
  if (model$engine %in% c("native_ar1xar1","sommer_profile")) {
    X <- fit$X; V <- fit$covariance; beta <- as.numeric(fit$coefficients); names(beta) <- colnames(X)
    Vi <- tryCatch(solve(V), error=function(e) NULL); if (is.null(Vi)) return(NULL)
    Vb <- tryCatch(solve(crossprod(X, Vi %*% X)), error=function(e) NULL)
    if (is.null(Vb)) return(NULL)
    return(list(beta=beta, vcov=Vb, X=X, df=Inf))
  }
  if (model$engine == "classical") {
    beta <- stats::coef(fit); beta <- beta[is.finite(beta)]
    return(list(beta=beta, vcov=as.matrix(stats::vcov(fit))[names(beta), names(beta), drop=FALSE],
                X=NULL, df=stats::df.residual(fit)))
  }
  if (model$engine == "lme4" && requireNamespace("lme4", quietly=TRUE)) {
    beta <- lme4::fixef(fit)
    return(list(beta=beta, vcov=as.matrix(stats::vcov(fit)), X=NULL, df=Inf))
  }
  if (model$engine == "nlme") {
    # coef() on an nlme `lme` fit returns per-group coefficients (fixed +
    # random), not the fixed effects; fixed.effects() is the BLUE input.
    beta <- if (inherits(fit, "lme")) nlme::fixed.effects(fit) else stats::coef(fit)
    beta <- stats::setNames(as.numeric(beta), names(beta))
    Vb <- as.matrix(stats::vcov(fit))
    if (!all(names(beta) %in% rownames(Vb))) return(NULL)
    return(list(beta=beta, vcov=Vb[names(beta), names(beta), drop=FALSE], X=NULL, df=Inf))
  }
  NULL
}

afs_blue_native <- function(model, col, level=0.95) {
  bv <- afs_fixed_beta_vcov(model)
  if (is.null(bv)) return(NULL)
  fvars <- all.vars(stats::delete.response(stats::terms(afs_as_formula(model$formula))))
  if (!col %in% fvars) {
    afs_abort("AFS_E_DESIGN_UNDEFINED", paste0("Term `", col, "` is not a fixed effect in the fitted model formula; BLUEs are undefined for it."))
  }
  grid <- afs_reference_grid(model, term=col)
  tt <- stats::delete.response(stats::terms(afs_as_formula(model$formula)))
  Xg <- tryCatch(stats::model.matrix(tt, data=grid), error=function(e) NULL)
  if (is.null(Xg) || !all(names(bv$beta) %in% colnames(Xg))) return(NULL)
  Xg <- Xg[, names(bv$beta), drop=FALSE]
  lev <- as.character(grid[[col]])
  levels_out <- unique(lev)
  L <- t(vapply(levels_out, function(z) colMeans(Xg[lev == z, , drop=FALSE]), numeric(ncol(Xg))))
  est <- as.numeric(L %*% bv$beta)
  V <- L %*% bv$vcov %*% t(L)
  dimnames(V) <- list(levels_out, levels_out)
  se <- sqrt(pmax(diag(V), 0))
  crit <- if (is.finite(bv$df) && bv$df > 0) stats::qt(1-(1-level)/2, bv$df) else stats::qnorm(1-(1-level)/2)
  tab <- tibble::tibble(level=levels_out, estimate=est, se=se,
                        lower=est-crit*se, upper=est+crit*se)
  list(estimates=tab, vcov=V, df=bv$df)
}

# Fixed-part mean averaged over declared fixed factors (for BLUP location).
afs_fixed_mean <- function(model) {
  bv <- afs_fixed_beta_vcov(model)
  if (is.null(bv)) {
    b0 <- tryCatch({
      cf <- if (model$engine == "nlme" && inherits(model$fit, "lme")) nlme::fixed.effects(model$fit)
            else if (model$engine == "lme4") lme4::fixef(model$fit)
            else stats::coef(model$fit)
      as.numeric(cf["(Intercept)"])
    }, error=function(e) NA_real_)
    return(if (is.finite(b0)) unname(b0) else 0)
  }
  grid <- afs_reference_grid(model, term=NULL)
  if (!nrow(grid) || !ncol(grid)) return(unname(bv$beta["(Intercept)"] %||% 0))
  tt <- stats::delete.response(stats::terms(afs_as_formula(model$formula)))
  Xg <- tryCatch(stats::model.matrix(tt, data=grid), error=function(e) NULL)
  if (is.null(Xg) || !all(names(bv$beta) %in% colnames(Xg))) return(unname(bv$beta["(Intercept)"] %||% 0))
  as.numeric(colMeans(Xg[, names(bv$beta), drop=FALSE]) %*% bv$beta)
}

# Native AR1xAR1 random-group BLUP/PEV by mixed-model equations (plug-in
# covariance components). Returns NULL when the term is not a fitted random
# grouping factor of a native AR1xAR1 model.
afs_native_random_pev <- function(model, col) {
  if (!model$engine %in% c("native_ar1xar1","sommer_profile")) return(NULL)
  fit <- model$fit
  if (!col %in% (fit$random_groups %||% character())) return(NULL)
  sg <- as.numeric(fit$random_variances[[col]])
  if (!is.finite(sg) || sg <= 0) afs_abort("AFS_E_BACKEND_CAPABILITY","Random-group variance is on the zero boundary; BLUP/PEV are undefined.")
  rows <- fit$analysis_rows
  g <- as.factor(as.data.frame(model$data)[[col]][rows])
  lev <- levels(g)
  Z <- matrix(0, length(g), length(lev), dimnames=list(NULL, lev))
  Z[cbind(seq_along(g), as.integer(g))] <- 1
  X <- fit$X; V <- fit$covariance; y <- fit$y
  Vi <- solve(V)
  XtViX_inv <- solve(crossprod(X, Vi %*% X))
  Pmat <- Vi - Vi %*% X %*% XtViX_inv %*% crossprod(X, Vi)
  beta <- as.numeric(XtViX_inv %*% crossprod(X, Vi %*% y))
  u <- as.numeric(sg * crossprod(Z, Vi %*% (y - as.numeric(X %*% beta))))
  names(u) <- lev
  P_marg <- sg * diag(length(lev)) - sg^2 * crossprod(Z, Pmat %*% Z)
  P_cond <- sg * diag(length(lev)) - sg^2 * crossprod(Z, Vi %*% Z)
  dimnames(P_marg) <- dimnames(P_cond) <- list(lev, lev)
  list(levels=lev, blup=u, pev_marginal=P_marg, pev_conditional=P_cond, sigma_g2=sg)
}

#' @rdname afs_blue
#' @export
afs_blup <- function(model, term="genotype", include_fixed=TRUE, interval=FALSE, level=0.95, reliability=TRUE, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`."); afs_assert_flag(include_fixed,"include_fixed"); afs_assert_flag(interval,"interval"); afs_assert_flag(reliability,"reliability")
  col<-afs_genetic_column(model,term); role<-afs_genetic_term_role(model,col); if(role=="fixed") afs_abort("AFS_E_DESIGN_UNDEFINED",paste0("`",col,"` is declared fixed; request BLUEs rather than BLUPs."))
  nat <- afs_native_random_pev(model, col)
  if (!is.null(nat)) {
    est <- nat$blup + if (include_fixed) afs_fixed_mean(model) else 0
    tab <- tibble::tibble(level=nat$levels, estimate=as.numeric(est),
                          pev=diag(nat$pev_marginal), pev_conditional=diag(nat$pev_conditional),
                          pev_definition="marginal PEV of random effect u (common fixed-mean uncertainty excluded; cancels in differences)")
    if (reliability) tab$reliability <- 1 - tab$pev_conditional / nat$sigma_g2
    if (interval) { z<-stats::qnorm(1-(1-level)/2); tab$lower<-tab$estimate-z*sqrt(pmax(tab$pev_conditional,0)); tab$upper<-tab$estimate+z*sqrt(pmax(tab$pev_conditional,0)) }
    return(structure(list(estimates=tab,term=col,type="BLUP",engine=model$engine,vcov=nat$pev_marginal,level=level,model_hash=model$model_hash),class="afs_genetic"))
  }
  if(model$engine=="lme4"){
    if(!requireNamespace("lme4",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The fitted lme4 backend is not installed.")
    rr<-tryCatch(lme4::ranef(model$fit,condVar=TRUE)[[col]],error=function(e)NULL); if(is.null(rr)) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Random predictions for grouping term `",col,"` are unavailable."))
    if(ncol(rr)!=1L) afs_abort("AFS_E_BACKEND_CAPABILITY","The BLUP adapter is validated for random-intercept treatment/genotype terms.")
    est<-as.numeric(rr[[1L]]); if(include_fixed) est<-est+afs_fixed_mean(model)
    tab<-tibble::tibble(level=rownames(rr),estimate=est)
    pv<-attr(rr,"postVar")
    if(!is.null(pv)&&dim(pv)[1L]==1L) tab$pev_conditional<-as.numeric(pv[1,1,])
    P<-tryCatch(afs_lme4_pev_full(model,col),error=function(e)NULL)
    if(!is.null(P)){tab$pev<-diag(P);tab$pev_definition<-"marginal PEV of random effect u (common fixed-mean uncertainty excluded; cancels in differences)"}
    if(reliability && "pev_conditional" %in% names(tab)){sg<-afs_lme4_genetic_variance(model,col);tab$reliability<-1-tab$pev_conditional/sg}
    if(interval && "pev_conditional" %in% names(tab)){z<-stats::qnorm(1-(1-level)/2);tab$lower<-tab$estimate-z*sqrt(pmax(tab$pev_conditional,0));tab$upper<-tab$estimate+z*sqrt(pmax(tab$pev_conditional,0))}
    return(structure(list(estimates=tab,term=col,type="BLUP",engine=model$engine,vcov=P,level=level,model_hash=model$model_hash),class="afs_genetic"))
  }
  if(model$engine=="SpATS"){
    pr<-tryCatch(stats::predict(model$fit,which=col),error=function(e)NULL); if(is.null(pr)) afs_abort("AFS_E_BACKEND_CAPABILITY","The installed SpATS version does not expose validated genotype predictions through this adapter.")
    dd<-as.data.frame(pr); lev<-as.character(dd[[col]]); ec<-intersect(c("predicted.values","predicted.value","prediction"),names(dd))[1L]; if(is.na(ec)) afs_abort("AFS_E_BACKEND_CAPABILITY","Could not identify SpATS predicted values in the upstream object.")
    tab<-tibble::tibble(level=lev,estimate=as.numeric(dd[[ec]])); return(structure(list(estimates=tab,term=col,type="BLUP",engine=model$engine,vcov=NULL,level=level,model_hash=model$model_hash),class="afs_genetic"))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("BLUP extraction is not validated for backend `",model$engine,"` (random term `",col,"` was not fitted as a random grouping factor by a supported engine)."))
}

#' Prediction-error variance and standard errors of differences
#'
#' `afs_sed()` works for fixed genotype/treatment terms (from the full BLUE
#' covariance, including native spatial models) and for random terms (from
#' the full marginal PEV matrix). Diagonal PEV alone is never used.
#'
#' @param model Fitted `afs_model`.
#' @param term Genotype/treatment role or column.
#' @param type Marginal full-MME PEV or conditional PEV (known fixed effects).
#' @param pairs Optional two-column level-pair data frame.
#' @param summary Matrix, mean, median, or selected quantiles for SED.
#' @param ... Reserved.
#' @return `afs_pev()` returns a tibble; `afs_sed()` returns matrix/scalar/tibble according to `summary`.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
#' afs_sed(m,"genotype",summary="mean")
#' afs_sed(m,"genotype",summary="quantiles")
#' @export
afs_pev <- function(model, term="genotype", type=c("marginal","conditional"), ...) {
  type<-afs_match(type,c("marginal","conditional"),"type"); col<-afs_genetic_column(model,term); if(afs_genetic_term_role(model,col)=="fixed") afs_abort("AFS_E_DESIGN_UNDEFINED","PEV is defined here for a random treatment/genotype term; use `afs_sed()`/BLUE covariance for fixed terms.")
  nat <- afs_native_random_pev(model, col)
  if (!is.null(nat)) {
    P <- if (type=="marginal") nat$pev_marginal else nat$pev_conditional
    return(tibble::tibble(level=nat$levels, pev=diag(P), type=type, definition=if (type=="marginal") "marginal PEV of random effect u (fixed-effect uncertainty included except the common location component)" else "conditional PEV of random effect u given known fixed effects"))
  }
  if(model$engine=="lme4"){
    if(type=="marginal"){P<-afs_lme4_pev_full(model,col);return(tibble::tibble(level=rownames(P),pev=diag(P),type=type,definition="marginal PEV of random effect u (fixed-effect uncertainty included except the common location component)"))}
    rr<-lme4::ranef(model$fit,condVar=TRUE)[[col]]; pv<-attr(rr,"postVar"); if(is.null(pv)||dim(pv)[1L]!=1L) afs_abort("AFS_E_BACKEND_CAPABILITY","Conditional PEV is unavailable for this lme4 random-effect structure."); return(tibble::tibble(level=rownames(rr),pev=as.numeric(pv[1,1,]),type=type,definition="conditional PEV of random effect u given known fixed effects"))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("PEV extraction is not validated for backend `",model$engine,"`."))
}

#' @rdname afs_pev
#' @export
afs_sed <- function(model, term="genotype", pairs=NULL, summary=c("matrix","mean","median","quantiles"), ...) {
  summary<-afs_match(summary,c("matrix","mean","median","quantiles"),"summary"); col<-afs_genetic_column(model,term)
  role <- afs_genetic_term_role(model,col)
  P <- NULL
  nat <- afs_native_random_pev(model, col)
  if (!is.null(nat)) {
    P <- nat$pev_marginal
  } else if (model$engine=="lme4" && role != "fixed") {
    P <- tryCatch(afs_lme4_pev_full(model,col), error=function(e) NULL)
  }
  if (is.null(P)) {
    # Fixed term (or fixed-effect estimand): SED from the BLUE covariance.
    g <- tryCatch(afs_blue(model,col,vcov=TRUE,interval=FALSE), error=function(e) NULL)
    P <- if (is.null(g)) NULL else g$vcov
  }
  if(is.null(P)) afs_abort("AFS_E_BACKEND_CAPABILITY","SED requires a full prediction/estimand covariance matrix; diagonal PEV alone is insufficient.")
  d<-outer(diag(P),diag(P),"+")-2*P; d[d<0 & d> -1e-10]<-0; S<-sqrt(pmax(d,0));dimnames(S)<-dimnames(P)
  vals<-S[upper.tri(S)]
  if(!is.null(pairs)){if(!is.data.frame(pairs)||ncol(pairs)!=2L)afs_abort("AFS_E_ARGUMENT","`pairs` must be a two-column data frame of levels."); ii<-match(as.character(pairs[[1L]]),rownames(S));jj<-match(as.character(pairs[[2L]]),colnames(S));if(anyNA(c(ii,jj)))afs_abort("AFS_E_ARGUMENT","At least one requested pair level is absent from the covariance matrix.");return(tibble::tibble(level1=as.character(pairs[[1L]]),level2=as.character(pairs[[2L]]),sed=S[cbind(ii,jj)]))}
  if(summary=="matrix")return(S); if(summary=="mean")return(mean(vals)); if(summary=="median")return(stats::median(vals)); tibble::tibble(prob=c(.25,.5,.75),sed=as.numeric(stats::quantile(vals,c(.25,.5,.75),names=FALSE)))
}

#' Named heritability and reliability summaries
#'
#' Cullis heritability uses pairwise SEDs (fixed-effect uncertainty cancels);
#' reliability uses conditional PEV. The two are related but not identical
#' definitions and are always named in the output.
#'
#' @param model Random-genotype model.
#' @param term Genotype/treatment role.
#' @param method Definition: auto, Cullis, generalized SpATS, entry-mean, or reliability.
#' @param confidence Reserved flag; uncertainty is not generated here.
#' @param uncertainty Optional externally supplied uncertainty metadata.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_genetic` with named formula/definition and estimate.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' if (requireNamespace("lme4", quietly=TRUE)) {
#'   dr <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed="block",random="genotype")
#'   mr <- afs_fit_mixed(yield ~ factor(block), random=~1|genotype, data=x, design=dr, engine="lme4")
#'   afs_heritability(mr,"genotype",method="cullis")
#'   afs_heritability(mr,"genotype",method="reliability")
#' }
#' @export
afs_heritability <- function(model, term="genotype", method=c("auto","cullis","spats_generalized","entry_mean","reliability"), confidence=FALSE, uncertainty=NULL, ...) {
  method<-afs_match(method,c("auto","cullis","spats_generalized","entry_mean","reliability"),"method"); afs_assert_flag(confidence,"confidence"); col<-afs_genetic_column(model,term); if(afs_genetic_term_role(model,col)=="fixed")afs_abort("AFS_E_DESIGN_UNDEFINED","Heritability/reliability requires a random genotype/treatment term under the declared design.")
  if(confidence&&is.null(uncertainty)) afs_abort("AFS_E_BACKEND_CAPABILITY","This function does not generate confidence intervals for heritability. Supply externally generated uncertainty or use the bootstrap/Bayesian layer.")
  if(method=="auto") method<-if(model$engine=="SpATS")"spats_generalized" else "cullis"
  if(method=="spats_generalized"){
    if(model$engine!="SpATS"||!requireNamespace("SpATS",quietly=TRUE))afs_abort("AFS_E_BACKEND_CAPABILITY","Generalized SpATS heritability requires a random-genotype SpATS fit and installed SpATS backend.")
    h<-tryCatch(as.numeric(SpATS::getHeritability(model$fit)),error=function(e)NA_real_); if(!is.finite(h))afs_abort("AFS_E_BACKEND_CAPABILITY","SpATS did not return generalized heritability for this fit."); formula_txt<-"upstream SpATS generalized heritability (Oakey et al. definition)"
  } else if(method%in%c("cullis","reliability")){
    nat <- afs_native_random_pev(model, col)
    if (!is.null(nat)) {
      sg <- nat$sigma_g2
      if (method=="cullis") { S<-afs_sed(model,col,summary="matrix"); h<-1-mean(S[upper.tri(S)]^2)/(2*sg); formula_txt<-"H2_Cullis = 1 - mean(SED_ij^2)/(2*sigma_g^2)" }
      else { h<-mean(1-diag(nat$pev_conditional)/sg); formula_txt<-"mean reliability = mean(1 - PEV_conditional_i/sigma_g^2)" }
    } else if (model$engine=="lme4") {
      sg<-afs_lme4_genetic_variance(model,col); if(!is.finite(sg)||sg<=0)afs_abort("AFS_E_BACKEND_CAPABILITY","A positive genetic variance is required.")
      if(method=="cullis"){S<-afs_sed(model,col,summary="matrix");h<-1-mean(S[upper.tri(S)]^2)/(2*sg);formula_txt<-"H2_Cullis = 1 - mean(SED_ij^2)/(2*sigma_g^2)"}
      else {pv<-afs_pev(model,col,type="conditional");h<-mean(1-pv$pev/sg);formula_txt<-"mean reliability = mean(1 - PEV_conditional_i/sigma_g^2)"}
    } else {
      afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Method `",method,"` is validated through the lme4/native-AR1xAR1 full-PEV routes or the SpATS generalized definition, not backend `",model$engine,"`."))
    }
  } else {
    afs_abort("AFS_E_BACKEND_CAPABILITY","Entry-mean heritability is not inferred from arbitrary spatial models because replication/error-variance semantics must be explicitly defined.")
  }
  if(is.finite(h)&&(h<0||h>1)) afs_warn("AFS_W_BOUNDARY_ESTIMATE",paste0("The named precision estimate is outside [0,1] (",signif(h,4),") and is retained for diagnosis rather than clipped."))
  structure(list(estimates=tibble::tibble(method=method,estimate=h),estimate=h,term=col,type="heritability",engine=model$engine,formula=formula_txt,uncertainty=uncertainty,model_hash=model$model_hash),class="afs_genetic")
}
