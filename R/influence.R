#' Influence and unusual-observation diagnostics
#'
#' `afs_influence()` quantifies sensitivity to deleting experimental units or
#' scientifically meaningful clusters. `afs_outlier()` flags unusual residuals
#' for review. Neither function deletes observations or changes the primary fit.
#'
#' @param model Fitted `afs_model` with preserved plot IDs and design roles.
#' @param unit Deletion unit for influence: plot, block, or genotype.
#' @param method Approximate diagnostics or exact delete-and-refit sensitivity.
#' @param metrics Influence domains to retain.
#' @param max_refits Maximum exact refits.
#' @param parallel Use optional `future.apply` for exact refits.
#' @param ... Reserved backend arguments.
#' @return `afs_influence()` returns S3 `afs_influence`; `afs_outlier()` returns a flag tibble.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m <- afs_fit_classical(yield ~ factor(block) + factor(genotype), x, d)
#' afs_influence(m, unit="plot", method="approx")
#' afs_outlier(m, method="standardized", threshold=3)
#' \dontrun{afs_influence(m, unit="block", method="delete_refit", max_refits=3)}
#' @name afs_influence
NULL

afs_influence_groups <- function(model, unit) {
  dat <- model$data; roles <- attr(dat, "afs_roles", exact = TRUE)
  col <- switch(unit,
                plot = roles$plot_id,
                block = (if (!is.null(model$design)) afs_prop(model$design, "block") else NULL) %||% roles$block,
                genotype = (if (!is.null(model$design)) afs_prop(model$design, "genotype") else NULL) %||% roles$genotype)
  if (is.null(col) || !col %in% names(dat)) afs_abort("AFS_E_DESIGN_UNDEFINED", paste0("Influence unit `", unit, "` is not declared in the preserved design roles."))
  as.character(dat[[col]])
}

afs_influence_approx <- function(model, groups) {
  r <- afs_model_residuals(model, "standardized")
  n <- length(r); h <- rep(NA_real_, n); cook <- rep(NA_real_, n)
  if (model$engine == "classical" && inherits(model$fit, "lm")) {
    h0 <- tryCatch(stats::hatvalues(model$fit), error = function(e) NULL)
    c0 <- tryCatch(stats::cooks.distance(model$fit), error = function(e) NULL)
    if (!is.null(h0)) h[model$analysis_rows] <- as.numeric(h0)
    if (!is.null(c0)) cook[model$analysis_rows] <- as.numeric(c0)
  } else {
    X <- tryCatch({
      if (model$engine == "lme4") lme4::getME(model$fit, "X")
      else if (model$engine %in% c("native_geostat","native_ar1xar1","sommer_profile")) model$fit$model_matrix %||% model$fit$X
      else stats::model.matrix(model$formula, data = model$data[model$analysis_rows,,drop=FALSE])
    }, error = function(e) NULL)
    if (!is.null(X) && nrow(X) == length(model$analysis_rows)) {
      Hm <- tryCatch(X %*% solve(crossprod(X), t(X)), error = function(e) NULL)
      H <- if (is.null(Hm)) NULL else diag(Hm)
      if (!is.null(H)) h[model$analysis_rows] <- pmin(pmax(as.numeric(H), 0), .999999)
    }
    p <- max(1L, length(afs_model_fixed_coef(model)))
    ok <- is.finite(r) & is.finite(h)
    cook[ok] <- (r[ok]^2 * h[ok]) / (p * pmax((1 - h[ok])^2, 1e-10))
  }
  lev <- split(seq_along(groups), groups)
  tibble::as_tibble(do.call(rbind, lapply(names(lev), function(g) {
    ii <- lev[[g]]; data.frame(unit_id=g,n_deleted=length(ii),status="approx",
      max_abs_standardized_residual=max(abs(r[ii]),na.rm=TRUE),
      max_leverage=if(any(is.finite(h[ii])))max(h[ii],na.rm=TRUE) else NA_real_,
      cook_distance=if(any(is.finite(cook[ii])))sum(cook[ii],na.rm=TRUE) else NA_real_,
      delta_estimate=NA_real_,delta_aic=NA_real_,rank_correlation=NA_real_,message=NA_character_,stringsAsFactors=FALSE)
  })))
}

#' @rdname afs_influence
#' @export
afs_influence <- function(model, unit = c("plot","block","genotype"),
                          method = c("approx","delete_refit"), metrics = c("estimate","fit","rank"),
                          max_refits = Inf, parallel = FALSE, ...) {
  if (!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED", "Influence analysis requires an `afs_model` fitted through `agriFieldSpatial`.")
  unit <- afs_match(unit,c("plot","block","genotype"),"unit"); method <- afs_match(method,c("approx","delete_refit"),"method")
  allowed <- c("estimate","fit","rank"); metrics <- unique(as.character(metrics)); bad <- setdiff(metrics,allowed)
  if (length(bad)) afs_abort("AFS_E_ARGUMENT", paste0("Unsupported influence metric(s): ",paste(bad,collapse=", "),"."))
  afs_assert_flag(parallel,"parallel")
  if (!is.numeric(max_refits) || length(max_refits)!=1L || is.na(max_refits) || max_refits <= 0) afs_abort("AFS_E_ARGUMENT","`max_refits` must be positive or `Inf`.")
  groups <- afs_influence_groups(model,unit); tab <- afs_influence_approx(model,groups)
  if (method == "delete_refit") {
    ids <- unique(groups); if (is.finite(max_refits)) ids <- ids[seq_len(min(length(ids),as.integer(max_refits)))]
    original_coef <- afs_model_fixed_coef(model); original_fit <- afs_model_fit_scalar(model); original_rank <- afs_model_rank_vector(model)
    one <- function(g) {
      keep <- groups != g
      tryCatch({
        nd <- afs_recanonicalize_response(model$data, rows=which(keep), metadata_note=paste0("influence deletion: ",unit,"=",g))
        rf <- afs_refit_model_template(model,nd)
        cf <- afs_model_fixed_coef(rf); common <- intersect(names(original_coef),names(cf))
        de <- if ("estimate"%in%metrics && length(common)) max(abs(cf[common]-original_coef[common])) else NA_real_
        fm <- afs_model_fit_scalar(rf); da <- if ("fit"%in%metrics && is.finite(original_fit["aic"]) && is.finite(fm["aic"])) fm["aic"]-original_fit["aic"] else NA_real_
        rc <- NA_real_
        if ("rank"%in%metrics && !is.null(original_rank)) {
          nr <- afs_model_rank_vector(rf); cm <- intersect(names(original_rank),names(nr)); if(length(cm)>=3L) rc <- suppressWarnings(stats::cor(original_rank[cm],nr[cm],method="spearman"))
        }
        data.frame(unit_id=g,n_deleted=sum(!keep),status="ok",delta_estimate=de,delta_aic=da,rank_correlation=rc,message=NA_character_,stringsAsFactors=FALSE)
      }, error=function(e) data.frame(unit_id=g,n_deleted=sum(!keep),status="failed",delta_estimate=NA_real_,delta_aic=NA_real_,rank_correlation=NA_real_,message=conditionMessage(e),stringsAsFactors=FALSE))
    }
    ex <- if (parallel) {
      if(!requireNamespace("future.apply",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`parallel=TRUE` requires optional package `future.apply`.")
      future.apply::future_lapply(ids,one,future.seed=TRUE)
    } else lapply(ids,one)
    exact <- tibble::as_tibble(do.call(rbind,ex)); m <- match(exact$unit_id,tab$unit_id)
    for (nm in c("status","delta_estimate","delta_aic","rank_correlation","message")) tab[[nm]][m] <- exact[[nm]]
  }
  if (any(tab$max_abs_standardized_residual >= 3,na.rm=TRUE)) afs_warn("AFS_W_SPATIAL_CONFOUNDING","One or more influential units also have large residuals; verify whether they are measurement problems or legitimate local spatial patches before any exclusion.")
  structure(list(table=tab,unit=unit,method=method,metrics=metrics,model_hash=model$model_hash,
                 failures=tab[tab$status=="failed",,drop=FALSE],action="diagnose_only",
                 routing_log=tibble::tibble(step="influence",unit=unit,method=method,n_units=nrow(tab),n_failed=sum(tab$status=="failed"))),class="afs_influence")
}

#' Flag unusual residuals without deleting observations
#'
#' @param model Fitted `afs_model`.
#' @param method Standardized, studentized, or simulation residuals.
#' @param threshold Residual-magnitude cutoff, or p-value cutoff for simulation residuals.
#' @param adjust No multiplicity adjustment or FDR.
#' @param action Stable API currently accepts only `"flag"`.
#' @param ... Reserved.
#' @return Tibble retaining plot ID, raw response, fitted value, residual score, p-value, adjusted p-value, and flag.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed=c("block","genotype"))
#' m <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x,d)
#' afs_outlier(m,"standardized",threshold=3)
#' afs_outlier(m,"studentized",adjust="fdr")
#' \dontrun{afs_outlier(m,"simulation",threshold=.01)}
#' @export
afs_outlier <- function(model, method = c("standardized","studentized","simulation"),
                        threshold = NULL, adjust = c("none","fdr"), action = "flag", ...) {
  if(!afs_is_model(model)) afs_abort("AFS_E_DESIGN_UNDEFINED","Outlier screening requires an `afs_model` with preserved plot IDs.")
  method<-afs_match(method,c("standardized","studentized","simulation"),"method"); adjust<-afs_match(adjust,c("none","fdr"),"adjust")
  if(!identical(action,"flag")) afs_abort("AFS_E_ARGUMENT","`afs_outlier()` is diagnostic only in 0.7.0; `action` must be `flag`.")
  n<-nrow(model$data); score<-rep(NA_real_,n)
  if(method=="studentized" && model$engine=="classical" && inherits(model$fit,"lm")) score[model$analysis_rows] <- as.numeric(stats::rstudent(model$fit))
  else if(method=="studentized") {
    score <- afs_model_residuals(model,"standardized")
    afs_warn("AFS_W_BACKEND_APPROXIMATION","Externally studentized residuals are unavailable for this backend; standardized residuals are returned and explicitly labelled as an approximation.")
  } else if(method=="simulation") score <- afs_model_residuals(model,"dharma")
  else score <- afs_model_residuals(model,"standardized")
  if(is.null(threshold)) threshold <- if(method=="simulation") .01 else 3
  if(!is.numeric(threshold)||length(threshold)!=1L||!is.finite(threshold)||threshold<=0) afs_abort("AFS_E_ARGUMENT","`threshold` must be a positive finite scalar.")
  p <- if(method=="simulation") 2*pmin(score,1-score) else 2*stats::pnorm(-abs(score))
  p_adj <- if(adjust=="fdr") stats::p.adjust(p,method="fdr") else p
  alpha_equiv <- if(method=="simulation") threshold else 2*stats::pnorm(-threshold)
  flagged <- is.finite(p_adj) & p_adj <= alpha_equiv
  roles<-attr(model$data,"afs_roles",exact=TRUE); y<-afs_model_observed(model); fit<-afs_model_fitted_aligned(model)
  out<-tibble::tibble(plot_id=as.character(model$data[[roles$plot_id]]),raw_value=y,fitted=fit,residual_score=score,p_value=p,p_adjusted=p_adj,method=method,threshold=threshold,adjust=adjust,flagged=flagged,action="review_only")
  class(out)<-c("afs_outlier","tbl_df","tbl","data.frame")
  if(any(flagged,na.rm=TRUE)) afs_warn("AFS_W_SPATIAL_CONFOUNDING","Flagged observations are retained. Review field context and local spatial structure before treating any record as erroneous.")
  out
}
