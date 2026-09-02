#' Extract BLUE-like and BLUP-like genetic estimands
#'
#' @param model Fitted `afs_model`.
#' @param term Declared genotype/treatment role or column name.
#' @param vcov Return an estimand covariance matrix when available.
#' @param interval Add uncertainty intervals when supported.
#' @param level Interval confidence level.
#' @param transform Optional transformation function applied to estimates.
#' @param include_fixed For BLUPs, include a matching fixed intercept/mean when defensible.
#' @param reliability Attach prediction reliability when supported.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_genetic` object with an aligned estimate table and metadata.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
#' \dontrun{afs_blue(m,"genotype")}
#' \dontrun{mr <- afs_fit_mixed(yield ~ 1, random=~1|genotype, data=x, design=afs_design(x,"rcbd",block="block",genotype="genotype",random="genotype"), engine="lme4"); afs_blup(mr,"genotype")}
#' \dontrun{afs_blup(mr,"genotype",reliability=TRUE)}
#' @export
afs_blue <- function(model, term="genotype", vcov=TRUE, interval=TRUE, level=0.95, transform=NULL, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`."); afs_assert_flag(vcov,"vcov"); afs_assert_flag(interval,"interval")
  if(!is.numeric(level)||length(level)!=1L||!is.finite(level)||level<=0||level>=1) afs_abort("AFS_E_ARGUMENT","`level` must lie strictly between 0 and 1.")
  col <- afs_genetic_column(model,term); role<-afs_genetic_term_role(model,col); if(role=="random") afs_abort("AFS_E_DESIGN_UNDEFINED",paste0("`",col,"` is declared random; request BLUPs rather than BLUEs."))
  if(!requireNamespace("emmeans",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`afs_blue()` requires optional package `emmeans` for adjusted fixed estimands.")
  emm <- tryCatch(emmeans::emmeans(model$fit, specs=stats::as.formula(paste0("~",col)), ...),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Adjusted fixed estimands are unavailable for engine `",model$engine,"`: ",conditionMessage(e))))
  sm <- as.data.frame(summary(emm,infer=c(interval,interval),level=level)); estcol <- intersect(c("emmean","response","prob"),names(sm))[1L]; if(is.na(estcol)) estcol <- names(sm)[vapply(sm,is.numeric,logical(1))][1L]
  tab <- tibble::tibble(level=as.character(sm[[col]]),estimate=as.numeric(sm[[estcol]])); if("SE"%in%names(sm))tab$se<-sm$SE; lo<-grep("lower",names(sm),value=TRUE,ignore.case=TRUE)[1L]; hi<-grep("upper",names(sm),value=TRUE,ignore.case=TRUE)[1L]; if(interval&&!is.na(lo)&&!is.na(hi)){tab$lower<-sm[[lo]];tab$upper<-sm[[hi]]}
  V <- if(vcov) tryCatch(as.matrix(stats::vcov(emm)),error=function(e)NULL) else NULL
  if(!is.null(transform)){if(!is.function(transform))afs_abort("AFS_E_ARGUMENT","`transform` must be NULL or a function.");tab$estimate<-transform(tab$estimate)}
  structure(list(estimates=tab,term=col,type="BLUE",engine=model$engine,vcov=V,level=level,model_hash=model$model_hash),class="afs_genetic")
}

#' @rdname afs_blue
#' @export
afs_blup <- function(model, term="genotype", include_fixed=TRUE, interval=FALSE, level=0.95, reliability=TRUE, ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_ARGUMENT","`model` must be an `afs_model`."); afs_assert_flag(include_fixed,"include_fixed"); afs_assert_flag(interval,"interval"); afs_assert_flag(reliability,"reliability")
  col<-afs_genetic_column(model,term); role<-afs_genetic_term_role(model,col); if(role=="fixed") afs_abort("AFS_E_DESIGN_UNDEFINED",paste0("`",col,"` is declared fixed; request BLUEs rather than BLUPs."))
  if(model$engine=="lme4"){
    if(!requireNamespace("lme4",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The fitted lme4 backend is not installed.")
    rr<-tryCatch(lme4::ranef(model$fit,condVar=TRUE)[[col]],error=function(e)NULL); if(is.null(rr)) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Random predictions for grouping term `",col,"` are unavailable."))
    if(ncol(rr)!=1L) afs_abort("AFS_E_BACKEND_CAPABILITY","The 0.6.0 BLUP adapter is validated for random-intercept treatment/genotype terms.")
    est<-as.numeric(rr[[1L]]); if(include_fixed){b0<-tryCatch(lme4::fixef(model$fit)["(Intercept)"],error=function(e)NA_real_); if(is.finite(b0)) est<-est+b0}
    tab<-tibble::tibble(level=rownames(rr),estimate=est)
    P<-tryCatch(afs_lme4_pev_full(model,col),error=function(e)NULL); if(!is.null(P)){tab$pev<-diag(P); if(reliability){sg<-afs_lme4_genetic_variance(model,col);tab$reliability<-1-tab$pev/sg}}
    if(interval&&!is.null(P)){z<-stats::qnorm(1-(1-level)/2);tab$lower<-tab$estimate-z*sqrt(tab$pev);tab$upper<-tab$estimate+z*sqrt(tab$pev)}
    return(structure(list(estimates=tab,term=col,type="BLUP",engine=model$engine,vcov=P,level=level,model_hash=model$model_hash),class="afs_genetic"))
  }
  if(model$engine=="SpATS"){
    pr<-tryCatch(stats::predict(model$fit,which=col),error=function(e)NULL); if(is.null(pr)) afs_abort("AFS_E_BACKEND_CAPABILITY","The installed SpATS version does not expose validated genotype predictions through this adapter.")
    dd<-as.data.frame(pr); lev<-as.character(dd[[col]]); ec<-intersect(c("predicted.values","predicted.value","prediction"),names(dd))[1L]; if(is.na(ec)) afs_abort("AFS_E_BACKEND_CAPABILITY","Could not identify SpATS predicted values in the upstream object.")
    tab<-tibble::tibble(level=lev,estimate=as.numeric(dd[[ec]])); return(structure(list(estimates=tab,term=col,type="BLUP",engine=model$engine,vcov=NULL,level=level,model_hash=model$model_hash),class="afs_genetic"))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("BLUP extraction is not validated for backend `",model$engine,"` in 0.6.0."))
}

#' Prediction-error variance and standard errors of differences
#'
#' @param model Random-effect model.
#' @param term Random genotype/treatment role.
#' @param type Marginal full-MME PEV or backend conditional PEV.
#' @param pairs Optional two-column level-pair data frame.
#' @param summary Matrix, mean, median, or selected quantiles for SED.
#' @param ... Reserved.
#' @return `afs_pev()` returns a tibble; `afs_sed()` returns matrix/scalar/tibble according to `summary`.
#' @examples
#' \dontrun{p <- afs_pev(mr,"genotype"); p}
#' \dontrun{afs_sed(mr,"genotype",summary="mean")}
#' \dontrun{afs_sed(mr,"genotype",summary="quantiles")}
#' @export
afs_pev <- function(model, term="genotype", type=c("marginal","conditional"), ...) {
  type<-afs_match(type,c("marginal","conditional"),"type"); col<-afs_genetic_column(model,term); if(afs_genetic_term_role(model,col)=="fixed") afs_abort("AFS_E_DESIGN_UNDEFINED","PEV is defined here for a random treatment/genotype term.")
  if(model$engine=="lme4"){
    if(type=="marginal"){P<-afs_lme4_pev_full(model,col);return(tibble::tibble(level=rownames(P),pev=diag(P),type=type))}
    rr<-lme4::ranef(model$fit,condVar=TRUE)[[col]]; pv<-attr(rr,"postVar"); if(is.null(pv)||dim(pv)[1L]!=1L) afs_abort("AFS_E_BACKEND_CAPABILITY","Conditional PEV is unavailable for this lme4 random-effect structure."); return(tibble::tibble(level=rownames(rr),pev=as.numeric(pv[1,1,]),type=type))
  }
  afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("PEV extraction is not validated for backend `",model$engine,"` in 0.6.0."))
}

#' @rdname afs_pev
#' @export
afs_sed <- function(model, term="genotype", pairs=NULL, summary=c("matrix","mean","median","quantiles"), ...) {
  summary<-afs_match(summary,c("matrix","mean","median","quantiles"),"summary"); col<-afs_genetic_column(model,term)
  if(model$engine=="lme4") P<-afs_lme4_pev_full(model,col) else {g<-tryCatch(afs_blup(model,col,reliability=FALSE),error=function(e)NULL);P<-if(is.null(g))NULL else g$vcov}
  if(is.null(P)) afs_abort("AFS_E_BACKEND_CAPABILITY","SED requires a full prediction/estimand covariance matrix; diagonal PEV alone is insufficient.")
  d<-outer(diag(P),diag(P),"+")-2*P; d[d<0 & d> -1e-10]<-0; S<-sqrt(pmax(d,0));dimnames(S)<-dimnames(P)
  vals<-S[upper.tri(S)]
  if(!is.null(pairs)){if(!is.data.frame(pairs)||ncol(pairs)!=2L)afs_abort("AFS_E_ARGUMENT","`pairs` must be a two-column data frame of levels."); ii<-match(as.character(pairs[[1L]]),rownames(S));jj<-match(as.character(pairs[[2L]]),colnames(S));if(anyNA(c(ii,jj)))afs_abort("AFS_E_ARGUMENT","At least one requested pair level is absent from the covariance matrix.");return(tibble::tibble(level1=as.character(pairs[[1L]]),level2=as.character(pairs[[2L]]),sed=S[cbind(ii,jj)]))}
  if(summary=="matrix")return(S); if(summary=="mean")return(mean(vals)); if(summary=="median")return(stats::median(vals)); tibble::tibble(prob=c(.25,.5,.75),sed=as.numeric(stats::quantile(vals,c(.25,.5,.75),names=FALSE)))
}

#' Named heritability and reliability summaries
#'
#' @param model Random-genotype model.
#' @param term Genotype/treatment role.
#' @param method Definition: auto, Cullis, generalized SpATS, entry-mean, or reliability.
#' @param confidence Reserved flag; 0.6.0 does not generate bootstrap uncertainty.
#' @param uncertainty Optional externally supplied uncertainty metadata.
#' @param ... Reserved backend arguments.
#' @return S3 `afs_genetic` with named formula/definition and estimate.
#' @examples
#' \dontrun{afs_heritability(mr,"genotype",method="reliability")}
#' \dontrun{afs_heritability(mr,"genotype",method="cullis")}
#' \dontrun{afs_heritability(spats_random,"genotype",method="spats_generalized")}
#' @export
afs_heritability <- function(model, term="genotype", method=c("auto","cullis","spats_generalized","entry_mean","reliability"), confidence=FALSE, uncertainty=NULL, ...) {
  method<-afs_match(method,c("auto","cullis","spats_generalized","entry_mean","reliability"),"method"); afs_assert_flag(confidence,"confidence"); col<-afs_genetic_column(model,term); if(afs_genetic_term_role(model,col)=="fixed")afs_abort("AFS_E_DESIGN_UNDEFINED","Heritability/reliability requires a random genotype/treatment term under the declared design.")
  if(confidence&&is.null(uncertainty)) afs_abort("AFS_E_BACKEND_CAPABILITY","Version 0.6.0 does not generate confidence intervals for heritability. Supply externally generated uncertainty or use a later bootstrap/Bayesian layer.")
  if(method=="auto") method<-if(model$engine=="SpATS")"spats_generalized" else "cullis"
  if(method=="spats_generalized"){
    if(model$engine!="SpATS"||!requireNamespace("SpATS",quietly=TRUE))afs_abort("AFS_E_BACKEND_CAPABILITY","Generalized SpATS heritability requires a random-genotype SpATS fit and installed SpATS backend.")
    h<-tryCatch(as.numeric(SpATS::getHeritability(model$fit)),error=function(e)NA_real_); if(!is.finite(h))afs_abort("AFS_E_BACKEND_CAPABILITY","SpATS did not return generalized heritability for this fit."); formula_txt<-"upstream SpATS generalized heritability (Oakey et al. definition)"
  } else if(method%in%c("cullis","reliability")){
    if(model$engine!="lme4")afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Method `",method,"` is currently validated through the lme4 full-PEV route or SpATS generalized definition.")); sg<-afs_lme4_genetic_variance(model,col); if(!is.finite(sg)||sg<=0)afs_abort("AFS_E_BACKEND_CAPABILITY","A positive genetic variance is required.")
    P<-afs_lme4_pev_full(model,col)
    if(method=="cullis"){S<-afs_sed(model,col,summary="matrix");h<-1-mean(S[upper.tri(S)]^2)/(2*sg);formula_txt<-"H2_Cullis = 1 - mean(SED_ij^2)/(2*sigma_g^2)"} else {h<-mean(1-diag(P)/sg);formula_txt<-"mean reliability = mean(1 - PEV_i/sigma_g^2)"}
  } else {
    afs_abort("AFS_E_BACKEND_CAPABILITY","Entry-mean heritability is not inferred from arbitrary spatial models in 0.6.0 because replication/error-variance semantics must be explicitly defined.")
  }
  if(is.finite(h)&&(h<0||h>1)) afs_warn("AFS_W_BOUNDARY_ESTIMATE",paste0("The named precision estimate is outside [0,1] (",signif(h,4),") and is retained for diagnosis rather than clipped."))
  structure(list(estimates=tibble::tibble(method=method,estimate=h),estimate=h,term=col,type="heritability",engine=model$engine,formula=formula_txt,uncertainty=uncertainty,model_hash=model$model_hash),class="afs_genetic")
}
