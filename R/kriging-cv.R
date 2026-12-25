#' Cross-validate kriging predictions
#'
#' Cross-validation is evaluated on held-out locations and never uses empirical
#' variogram SSE as a predictive score. The covariance parameters are held fixed
#' (plug-in), matching the common interpretation of `gstat::krige.cv()`, and
#' baseline residuals were computed with all observations, so CV scores are
#' optimistic with respect to mean-model refitting; both limitations are
#' recorded in the output (`model_refit=FALSE`, `residual_leakage=TRUE`).
#' `std_error` is the standard deviation of standardized errors z (target 1);
#' `bias_z` is their mean. Fold assignments are always retained.
#'
#' @param x Canonical data or baseline model associated with `model`.
#' @param model Fitted kriging-admissible variogram.
#' @param folds `loo`, `kfold`, or `spatial_block`.
#' @param k Number of folds for k-fold/block CV.
#' @param block Optional explicit fold/block labels.
#' @param seed Seed for reproducible fold construction.
#' @param metrics Metrics to return.
#' @param backend `auto`, `native`, or `gstat`.
#' @param ... Reserved.
#' @return S3 `afs_kriging_cv` with predictions, fold assignment and metrics.
#' @examples
#' data(afs_wheat_grid)
#' d <- afs_data(afs_wheat_grid, "yield", "plot_id", row="row", col="col", block="block", genotype="genotype")
#' m <- afs_fit_classical(yield ~ block + genotype, d)
#' vf <- afs_variogram_fit(afs_variogram(m), family="exponential", backend="native")
#' afs_krige_cv(m, vf, folds="loo", backend="native")
#' afs_krige_cv(m, vf, folds="kfold", k=5, seed=260831, backend="native")
#' afs_krige_cv(m, vf, folds="spatial_block", k=4, seed=260831, backend="native")
#' @export
afs_krige_cv <- function(x, model, folds = c("loo", "kfold", "spatial_block"),
                         k = 5, block = NULL, seed = NULL,
                         metrics = c("rmse", "mae", "bias", "mspe", "coverage", "std_error", "bias_z"),
                         backend = "auto", ...) {
  folds <- afs_match(folds, c("loo","kfold","spatial_block"), "folds")
  train <- afs_krige_training(x, model)
  if (!train$adjusted) afs_warn("AFS_W_RAW_SPATIAL_TARGET", "Cross-validation is being performed on an exploratory raw spatial target; treatment/design structure may contribute to apparent predictive skill.")
  n <- length(train$values)
  if (folds == "loo") fold_id <- seq_len(n) else {
    if (!is.numeric(k) || length(k)!=1L || !is.finite(k) || k < 2 || k > n || k != as.integer(k)) afs_abort("AFS_E_ARGUMENT", "`k` must be an integer between 2 and the number of observations.")
    if (!is.null(block)) {
      if (length(block) != n || anyNA(block)) afs_abort("AFS_E_ARGUMENT", "Explicit `block` labels must be non-missing and aligned with all training observations.")
      lev <- unique(block); fold_id <- match(block, lev)
    } else if (folds == "kfold") {
      fold_id <- afs_with_seed(seed, sample(rep(seq_len(k), length.out=n)))
    } else {
      xy <- scale(as.matrix(train$coords))
      km <- afs_with_seed(seed, stats::kmeans(xy, centers=as.integer(k), nstart=20))
      fold_id <- km$cluster
    }
  }
  if (length(unique(fold_id)) < 2L) afs_abort("AFS_E_ARGUMENT", "Cross-validation requires at least two non-empty folds.")
  backend <- afs_match(backend, c("auto","native","gstat"), "backend")
  selected <- if (backend == "auto") "native" else backend
  pred <- rep(NA_real_, n); vv <- rep(NA_real_, n); used <- rep(NA_integer_, n)
  for (f in sort(unique(fold_id))) {
    te <- which(fold_id == f); tr <- which(fold_id != f)
    sub_train <- train
    sub_train$values <- train$values[tr]
    sub_train$coords <- train$coords[tr,,drop=FALSE]
    sub_train$plot_id <- train$plot_id[tr]
    td <- afs_krige_training_data(train)
    sub_train$source_data <- td[tr,,drop=FALSE]
    nd <- as.data.frame(train$coords[te,,drop=FALSE])
    if (selected == "gstat") pp <- afs_krige_gstat(sub_train, model, nd, "ordinary", NULL, NULL, Inf, Inf, "residual")
    else pp <- afs_krige_native(sub_train, model, nd, "ordinary", NULL, NULL, Inf, Inf, "residual")
    pred[te] <- pp$prediction; vv[te] <- pp$variance; used[te] <- pp$n_used
  }
  err <- train$values - pred
  se <- sqrt(pmax(0, vv))
  z <- err / se
  metric_values <- c(
    rmse=sqrt(mean(err^2, na.rm=TRUE)), mae=mean(abs(err),na.rm=TRUE), bias=mean(err,na.rm=TRUE),
    mspe=mean(err^2,na.rm=TRUE), coverage=mean(abs(err) <= 1.96*se,na.rm=TRUE), std_error=stats::sd(z,na.rm=TRUE), bias_z=mean(z,na.rm=TRUE)
  )
  metrics <- unique(metrics)
  bad <- setdiff(metrics, names(metric_values)); if (length(bad)) afs_abort("AFS_E_ARGUMENT", paste0("Unknown metric(s): ", paste(bad,collapse=", "), "."))
  tab <- tibble::tibble(plot_id=train$plot_id, observed=train$values, prediction=pred, variance=vv,
                        std_error=se, residual=err, zscore=z, fold=fold_id, n_used=used)
  out <- structure(list(predictions=tab, metrics=tibble::tibble(metric=metrics, value=unname(metric_values[metrics])),
                        folds=folds, k=length(unique(fold_id)), seed=seed, backend=selected, model=model,
                        model_refit=FALSE, residual_leakage=TRUE,
                        limitations="covariance parameters plug-in; baseline residuals computed with held-out observations included (mean model not refit per fold)",
                        routing_log=tibble::tibble(step="kriging_cv", strategy=folds, requested_backend=backend, selected_backend=selected, k=length(unique(fold_id)), seed=if(is.null(seed)) NA_integer_ else as.integer(seed)),
                        object_hash=afs_hash(list(model=model$object_hash, folds=fold_id, pred=pred))),
                   class="afs_kriging_cv")
  out
}
