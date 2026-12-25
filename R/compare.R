#' Compare design-aware model portfolios
#'
#' @param ... Two or more fitted `afs_model` objects, preferably named.
#' @param baseline Optional model name or fitted model used as the scientific reference.
#' @param criteria Evidence columns to request.
#' @param mode Scientific/Pareto comparison or explicit user-weighted ranking.
#' @param weights Named non-negative weights for `mode="user_weighted"`.
#' @details Likelihood criteria (logLik/AICc/BIC) are comparable only when every
#'   candidate uses the same likelihood type (all ML, or all REML with identical
#'   fixed-effects signatures) on identical data; otherwise they are set to `NA`
#'   and excluded from selection, never compared across ML/REML scales.
#'   `residual_variance` is the conditional (nugget/within-plot) variance for
#'   every engine; `marginal_variance` is reported separately.
#'   `residual_spatial` is |Moran's I| of whitened residuals for native spatial
#'   models and conditional residuals otherwise, with common weights.
#'   A requested criterion that is non-finite for any candidate is excluded
#'   from selection with an explicit warning naming it; it is never dropped
#'   silently.
#' @param refit_ml Reserved explicit safeguard; automatic cross-backend refitting is not performed.
#' @param bootstrap Optional externally supplied uncertainty metadata; no bootstrap is generated in 0.6.0.
#' @return S3 `afs_comparison` with scorecard, usable criteria, equivalent/Pareto set, and routing log.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m0 <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x, d)
#' m1 <- afs_fit_geostat(yield ~ factor(block) + factor(genotype), x, d, engine="native")
#' afs_compare(classical=m0, geostat=m1, criteria=c("residual_variance","sed"))
#' m1ml <- afs_fit_geostat(yield ~ factor(block) + factor(genotype), x, d, engine="native", method="ml")
#' afs_compare(classical=m0, geostat=m1ml, criteria=c("aicc","bic","residual_variance"))
#' afs_compare(classical=m0, geostat=m1, baseline="classical", mode="pareto")
#' afs_compare(classical=m0, geostat=m1, mode="user_weighted", criteria=c("aicc","bic"), weights=c(aicc=.5,bic=.5))
#' @export
afs_compare <- function(..., baseline=NULL,
                        criteria=c("aicc","bic","cv","residual_spatial","sed","pev"),
                        mode=c("scientific","pareto","user_weighted"), weights=NULL,
                        refit_ml=FALSE, bootstrap=NULL) {
  dots <- afs_model_name_list(list(...)); mode <- afs_match(mode,c("scientific","pareto","user_weighted"),"mode"); afs_assert_flag(refit_ml,"refit_ml")
  if (refit_ml) afs_abort("AFS_E_MODEL_COMPARISON", "`refit_ml=TRUE` is not automated across heterogeneous backends in 0.6.0. Refit candidates explicitly under ML and compare those fitted objects.")
  fam <- vapply(dots, afs_model_family_scale, character(1)); resp <- vapply(dots, function(z) z$response %||% "", character(1))
  if (length(unique(fam)) != 1L || length(unique(resp)) != 1L) afs_abort("AFS_E_MODEL_COMPARISON", "Candidate response/family scales are not comparable.")
  hashes <- vapply(dots, function(z) z$data_hash %||% "", character(1))
  if (length(unique(hashes)) != 1L || !nzchar(hashes[[1L]])) afs_abort("AFS_E_MODEL_COMPARISON", "Candidate models were not fitted on identical canonical data (data_hash differs); comparison is refused.")
  ns <- vapply(dots, afs_model_nobs, numeric(1))
  if (length(unique(ns)) != 1L) afs_abort("AFS_E_MODEL_COMPARISON", "Candidate models use different numbers of observations; comparison is refused.")
  fixed_sig <- vapply(dots, afs_fixed_signature, character(1))
  lik_type <- vapply(dots, afs_model_likelihood_type, character(1))
  likelihood_comparable <- length(unique(lik_type)) == 1L && lik_type[[1L]] != "unknown" &&
    (lik_type[[1L]] == "ML" || length(unique(fixed_sig)) == 1L)
  supported <- c("convergence","likelihood","aicc","bic","cv","residual_spatial","sed","pev","heritability","rank_stability","residual_variance")
  criteria <- unique(as.character(criteria)); bad <- setdiff(criteria,supported); if(length(bad)) afs_abort("AFS_E_ARGUMENT",paste0("Unsupported comparison criterion/criteria: ",paste(bad,collapse=", "),"."))
  tab <- tibble::tibble(model=names(dots),engine=vapply(dots,`[[`,character(1),"engine"),role=vapply(dots,function(z)z$role%||%"",character(1)),convergence=vapply(dots,afs_model_converged,logical(1)))
  tab$likelihood_type <- unname(lik_type); tab$nobs <- unname(ns); tab$df <- vapply(dots,afs_model_df,numeric(1),USE.NAMES=FALSE)
  tab$likelihood <- vapply(dots,afs_model_loglik,numeric(1),USE.NAMES=FALSE); tab$aicc <- vapply(dots,afs_model_aicc,numeric(1),USE.NAMES=FALSE); tab$bic <- vapply(dots,afs_model_bic,numeric(1),USE.NAMES=FALSE); tab$cv <- vapply(dots,afs_model_cv_rmse,numeric(1),USE.NAMES=FALSE); tab$residual_spatial <- vapply(dots,afs_model_residual_spatial,numeric(1),USE.NAMES=FALSE); tab$residual_variance <- vapply(dots,afs_model_residual_variance,numeric(1),USE.NAMES=FALSE); tab$marginal_variance <- vapply(dots,afs_model_marginal_variance,numeric(1),USE.NAMES=FALSE)
  tab$sed <- vapply(dots,function(z) tryCatch(as.numeric(afs_sed(z,summary="mean"))[1L],error=function(e)NA_real_),numeric(1)); tab$pev <- vapply(dots,function(z) tryCatch(mean(afs_pev(z)$pev,na.rm=TRUE),error=function(e)NA_real_),numeric(1)); tab$heritability <- vapply(dots,function(z) tryCatch(afs_heritability(z)$estimate[1L],error=function(e)NA_real_),numeric(1)); tab$rank_stability <- NA_real_
  if (!likelihood_comparable) {
    tab[,c("likelihood","aicc","bic")] <- NA_real_
    if (any(c("likelihood","aicc","bic") %in% criteria)) afs_warn("AFS_W_CRITERIA_NOT_COMPARABLE", paste0("Likelihood criteria are not comparable across candidates (types: ", paste(unique(lik_type), collapse="/"), if (length(unique(fixed_sig)) > 1L) ", differing fixed-effects signatures" else "", "); logLik/AICc/BIC are set to NA and excluded from selection. Refit all candidates under ML, or under REML with identical fixed effects, to compare likelihoods."))
  }
  # Boundary/identifiability flag for native spatial candidates whose fitted
  # range exceeds the field extent (sill/range then weakly identified).
  for (i in seq_along(dots)) {
    z <- dots[[i]]
    rng <- z$spatial_parameters$range %||% NA_real_
    if (is.finite(rng)) {
      dat <- as.data.frame(z$data); roles <- attr(z$data,"afs_roles",exact=TRUE) %||% list()
      xy <- if (!is.null(roles$col) && !is.null(roles$row)) cbind(dat[[roles$col]],dat[[roles$row]])
            else if (!is.null(roles$x) && !is.null(roles$y)) cbind(dat[[roles$x]],dat[[roles$y]]) else NULL
      if (!is.null(xy) && rng > max(stats::dist(xy), na.rm=TRUE)) {
        afs_warn("AFS_W_BOUNDARY_ESTIMATE", paste0("Candidate `",names(dots)[i],"` fitted range (",signif(rng,3),") exceeds the field extent; sill/range are weakly identified and marginal variance (",signif(tab$marginal_variance[i],3),") must not be interpreted literally."))
      }
    }
  }
  directions <- c(convergence="max",likelihood="max",aicc="min",bic="min",cv="min",residual_spatial="min",sed="min",pev="min",heritability="max",rank_stability="max",residual_variance="min")
  usable <- criteria[vapply(criteria,function(cc){v<-tab[[cc]]; if(is.logical(v)) v<-as.numeric(v); all(is.finite(v))},logical(1))]
  dropped <- setdiff(criteria, usable)
  if (length(dropped)) {
    afs_warn("AFS_W_CRITERIA_NOT_COMPARABLE", paste0(
      "Requested criterion/criteria unavailable (non-finite) for at least one candidate and excluded from selection: ",
      paste(dropped, collapse=", "),
      ". Their values remain in the scorecard where available; selection uses only: ",
      if (length(usable)) paste(usable, collapse=", ") else "<none>", "."))
  }
  if (!length(usable)) afs_abort("AFS_E_MODEL_COMPARISON", paste0(
    "None of the requested criteria (", paste(criteria, collapse=", "),
    ") is available for every eligible candidate; no selection is defensible. ",
    "Request a criterion the candidates support (e.g. residual_variance) or refit so the requested estimand exists."))
  eligible <- which(tab$convergence %in% TRUE); if(length(eligible)<1L) afs_abort("AFS_E_MODEL_COMPARISON","No converged candidate remains eligible.")
  pareto_idx <- eligible[afs_pareto_set(tab[eligible,,drop=FALSE],usable,directions)]
  selected <- tab$model[pareto_idx]
  baseline_name <- NULL
  if (!is.null(baseline)) {
    if (afs_is_model(baseline)) {
      hit <- which(vapply(dots,function(z)identical(z$model_hash,baseline$model_hash),logical(1))); if(!length(hit)) afs_abort("AFS_E_MODEL_COMPARISON","The supplied baseline model is not present among the compared candidates."); baseline_name <- names(dots)[hit[1L]]
    } else if (is.character(baseline)&&length(baseline)==1L&&baseline%in%names(dots)) baseline_name <- baseline else afs_abort("AFS_E_MODEL_COMPARISON","`baseline` must be a candidate name or candidate model.")
  }
  if (mode=="scientific" && !is.null(baseline_name) && baseline_name %in% selected) selected <- unique(c(baseline_name,selected))
  weighted <- NULL
  if (mode=="user_weighted") {
    if (is.null(weights)||is.null(names(weights))||any(weights<0)||!all(usable%in%names(weights))) afs_abort("AFS_E_ARGUMENT","`weights` must be a named non-negative vector covering every usable criterion in weighted mode.")
    W <- as.numeric(weights[usable]); if(sum(W)<=0) afs_abort("AFS_E_ARGUMENT","At least one comparison weight must be positive."); W<-W/sum(W)
    score <- rep(0,nrow(tab));
    for(j in seq_along(usable)){cc<-usable[j];v<-as.numeric(tab[[cc]]); if(directions[[cc]]=="max")v<- -v; r<-rank(v,ties.method="average"); score<-score+W[j]*r}
    weighted <- tibble::tibble(model=tab$model,score=score); selected <- tab$model[which.min(score)]
  }
  if(length(selected)>1L) afs_warn("AFS_W_MODEL_EQUIVALENCE",paste0("Multiple candidates remain non-dominated/equivalent: ",paste(selected,collapse=", "),"."))
  routing <- tibble::tibble(decision_id="model-portfolio",mode=mode,criteria_requested=paste(criteria,collapse=","),criteria_used=paste(usable,collapse=","),likelihood_comparable=likelihood_comparable,baseline=baseline_name%||%NA_character_,selected_or_equivalent_set=paste(selected,collapse=","),timestamp=as.character(Sys.time()))
  structure(list(table=tab,criteria_requested=criteria,criteria_used=usable,directions=directions[usable],selected=selected,pareto=tab$model[pareto_idx],baseline=baseline_name,weighted=weighted,routing_log=routing,models=dots,bootstrap=bootstrap),class="afs_comparison")
}
