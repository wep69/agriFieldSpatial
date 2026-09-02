#' Bootstrap uncertainty for precision gain
#'
#' Candidate and reference are evaluated on the same generated response in each
#' replicate. Pairing is preserved so uncertainty in the difference is not
#' inflated by independent resampling.
#'
#' @param model Candidate fitted model.
#' @param reference Reference fitted model.
#' @param B Number of paired bootstrap replicates.
#' @param method Parametric bootstrap in 0.7.0.
#' @param metrics Precision metrics.
#' @param seed Reproducibility seed.
#' @param ... Reserved.
#' @return S3 `afs_precision_bootstrap` with paired gain draws and percentile intervals.
#' @examples
#' data(afs_wheat_grid)
#' x <- afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' m0 <- afs_fit_classical(yield ~ factor(block)+factor(genotype),x)
#' m1 <- afs_fit_geostat(yield ~ factor(block)+factor(genotype),x,engine="native")
#' afs_precision_boot(m1,m0,B=5,metrics="residual_variance",seed=23)
#' afs_precision_boot(m1,m0,B=5,metrics=c("residual_variance","cv_rmse"),seed=23)
#' \dontrun{afs_precision_boot(m1,m0,B=999,metrics=c("sed","pev","cv_rmse"),seed=260901)}
#' @export
afs_precision_boot <- function(model, reference, B = 999, method = "parametric",
                               metrics = c("sed","pev","cv_rmse"), seed = NULL, ...) {
  if (!afs_is_model(model) || !afs_is_model(reference)) afs_abort("AFS_E_MODEL_COMPARISON", "`model` and `reference` must be fitted `afs_model` objects.")
  if (!identical(model$data_hash, reference$data_hash)) afs_abort("AFS_E_MODEL_COMPARISON", "Paired precision bootstrap requires models fitted to the same frozen data state.")
  if (!identical(method,"parametric")) afs_abort("AFS_E_ARGUMENT", "`afs_precision_boot()` validates `method='parametric'` in 0.7.0.")
  seeds <- afs_seed_stream(B,seed)
  rows <- vector("list", length(seeds)); failures <- vector("list", length(seeds))
  for (i in seq_along(seeds)) {
    s <- seeds[[i]]
    ans <- tryCatch(afs_with_seed(s, {
      yy <- afs_simulate_model_response(reference,"parametric")
      bd <- afs_recanonicalize_response(reference$data,yy,metadata_note=paste0("paired precision bootstrap seed=",s))
      r0 <- afs_refit_model_template(reference,bd); r1 <- afs_refit_model_template(model,bd)
      pg <- afs_precision_gain(r1,r0,metrics=metrics)
      transform(pg$table, replicate=i, seed=s, status="ok")
    }), error=function(e) e)
    if (inherits(ans,"error")) failures[[i]] <- data.frame(replicate=i,seed=s,status="failed",message=conditionMessage(ans),stringsAsFactors=FALSE) else rows[[i]] <- ans
  }
  draws <- if(any(lengths(rows)>0)) tibble::as_tibble(do.call(rbind,rows[lengths(rows)>0])) else tibble::tibble()
  fail <- if(any(lengths(failures)>0)) tibble::as_tibble(do.call(rbind,failures[lengths(failures)>0])) else tibble::tibble()
  summary <- if(nrow(draws)) do.call(rbind,lapply(split(draws,draws$metric),function(d){
    g<-d$gain_percent[is.finite(d$gain_percent)]; data.frame(metric=d$metric[1],n=length(g),median=if(length(g))median(g)else NA_real_,lower=if(length(g))unname(stats::quantile(g,.025))else NA_real_,upper=if(length(g))unname(stats::quantile(g,.975))else NA_real_,probability_gain_positive=if(length(g))mean(g>0)else NA_real_)
  })) else data.frame()
  if(nrow(fail)) afs_warn("AFS_W_BOOTSTRAP_FAILURES",paste0(nrow(fail)," paired precision-bootstrap replicates failed and remain documented."))
  structure(list(method=method,B=as.integer(B),metrics=metrics,seeds=seeds,draws=draws,summary=tibble::as_tibble(summary),failures=fail,
                 n_success=length(seeds)-nrow(fail),model_hash=model$model_hash,reference_hash=reference$model_hash),
            class="afs_precision_bootstrap")
}
