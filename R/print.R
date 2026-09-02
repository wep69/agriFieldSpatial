#' @export
print.afs_data <- function(x, ...) {
  cat("<afs_data>\n")
  cat(" plots:",nrow(x)," variables:",ncol(x),"\n")
  cat(" response:",attr(x,"afs_response",exact=TRUE),"\n")
  cat(" hash:",substr(attr(x,"afs_hash",exact=TRUE),1,16),"...\n")
  NextMethod("print")
}

#' @export
print.afs_roles <- function(x, ...) { cat("<afs_roles>\n"); print(x$roles); invisible(x) }

#' @export
print.afs_validation <- function(x, ...) {
  cat("<afs_validation>"," level=",x$level,"\n",sep="")
  print(x$results)
  invisible(x)
}

#' @export
print.afs_capabilities <- function(x, ...) {
  cat("<afs_capabilities>\n")
  y <- x
  class(y) <- "data.frame"
  print(y, row.names = FALSE, ...)
  invisible(x)
}

#' @export
print.afs_doctor <- function(x, ...) { cat("<afs_doctor>",x$title,"\n"); print(x$results); invisible(x) }

#' @export
print.afs_map <- function(x, ...) { print(x$plot); invisible(x) }

#' @export
print.afs_model <- function(x, ...) {
  cat("<afs_model>\n")
  cat(" role:", x$role, " engine:", x$engine, "\n")
  cat(" formula:", paste(deparse(x$formula), collapse = ""), "\n")
  if (!is.null(x$random)) cat(" random:", paste(deparse(x$random), collapse = ""), "\n")
  cat(" plots:", nrow(x$data), " hash:", substr(x$model_hash, 1, 16), "...\n")
  invisible(x)
}

#' @export
print.afs_neighbor_map <- function(x, ...) {
  cat("<afs_neighbor_map> rule=", x$rule, " edges=", nrow(x$edges), "\n", sep = "")
  print(x$plot)
  invisible(x)
}

#' @export
print.afs_moran <- function(x, ...) {
  cat("<afs_moran>\n")
  y <- x; class(y) <- "data.frame"; print(y, row.names = FALSE, ...); invisible(x)
}

#' @export
print.afs_trend <- function(x, ...) {
  cat("<afs_trend> target=", x$target, " adjusted=", x$adjusted, "\n", sep = "")
  print(x$summary); invisible(x)
}

#' @export
print.afs_spatial_signal <- function(x, ...) {
  cat("<afs_spatial_signal> target=", x$target, " adjusted=", x$adjusted, "\n", sep = "")
  cat(" evidence:", x$evidence_count, " material:", x$material, "\n")
  print(x$evidence); invisible(x)
}

#' @export
print.afs_variogram <- function(x, ...) {
  cat("<afs_variogram> type=", x$type, " target=", x$target, " adjusted=", x$adjusted, "\n", sep = "")
  cat(" coordinates:", x$coordinate_system, " estimator:", x$estimator, " pairs:", nrow(x$pairs), "\n")
  if (!is.null(x$direction_support)) print(x$direction_support)
  else print(utils::head(x$empirical, 12L))
  invisible(x)
}

#' @export
print.afs_vgm_fit <- function(x, ...) {
  cat("<afs_vgm_fit> family=", x$family, " method=", x$method, " backend=", x$backend, " status=", x$status, "\n", sep = "")
  if (length(x$parameters)) print(x$parameters)
  if (length(x$metrics)) print(as.data.frame(x$metrics, optional = TRUE))
  if (!is.null(x$cv)) cat(" CV RMSE:", signif(x$cv$cv_rmse, 5), " mode:", x$cv$mode, "\n")
  invisible(x)
}

#' @export
print.afs_anisotropy <- function(x, ...) {
  cat("<afs_anisotropy> method=", x$method, " family=", x$family, "\n", sep = "")
  cat(" selected angle:", signif(x$selected$angle, 5), " ratio:", signif(x$selected$ratio, 5), " isotropic:", x$isotropic, "\n")
  cat(" rule:", x$rule, "\n")
  print(x$candidates)
  invisible(x)
}

#' @export
print.afs_vgm_rank <- function(x, ...) {
  cat("<afs_vgm_rank> selection=", x$selection, " selected=", paste(x$selected, collapse = ", "), "\n", sep = "")
  cat(" rule:", x$rule, "\n")
  print(x$table)
  invisible(x)
}

#' @export
print.afs_kriging <- function(x, ...) {
  cat("<afs_kriging> type=", x$type, " target=", x$target, " backend=", x$backend, " support=", x$support, "\n", sep="")
  cat(" predictions:", nrow(x$predictions), " adjusted training target:", x$adjusted, "\n")
  print(utils::head(x$predictions, 12L))
  invisible(x)
}

#' @export
print.afs_kriging_cv <- function(x, ...) {
  cat("<afs_kriging_cv> strategy=", x$folds, " k=", x$k, " backend=", x$backend, " model_refit=", x$model_refit, "\n", sep="")
  print(x$metrics)
  invisible(x)
}


#' @export
print.afs_ar1xar1_profile <- function(x, ...) {
  cat("<afs_ar1xar1_profile> best rho_row=", signif(x$best$rho_row,4), " rho_col=", signif(x$best$rho_col,4), " objective=", signif(x$best$objective,6), "\n", sep="")
  print(utils::head(x$table, 12L)); invisible(x)
}

#' @export
print.afs_ar1xar1_diagnostic <- function(x, ...) { cat("<afs_ar1xar1_diagnostic>\n"); print(x$results); invisible(x) }

#' @export
print.afs_spatial_trend <- function(x, ...) { cat("<afs_spatial_trend> engine=", x$engine, " component=", x$component, "\n", sep=""); print(utils::head(x$data,12L)); invisible(x) }

#' @export
print.afs_comparison <- function(x, ...) {
  cat("<afs_comparison> selected/equivalent:", paste(x$selected, collapse=", "), "\n")
  cat(" criteria used:", paste(x$criteria_used, collapse=", "), "\n")
  print(x$table); invisible(x)
}

#' @export
print.afs_precision <- function(x, ...) { cat("<afs_precision>\n"); print(x$table); invisible(x) }

#' @export
print.afs_genetic <- function(x, ...) {
  cat("<afs_genetic> type=", x$type, " term=", x$term, " engine=", x$engine %||% "derived", "\n", sep="")
  print(x$estimates); invisible(x)
}

#' @export
print.afs_rank_stability <- function(x, ...) { cat("<afs_rank_stability> reference=",x$reference,"\n",sep=""); print(x$table); invisible(x) }

#' @export
print.afs_influence <- function(x, ...) { cat("<afs_influence> unit=",x$unit," method=",x$method," failures=",nrow(x$failures),"\n",sep=""); print(x$table); invisible(x) }
#' @export
print.afs_spatial_residuals <- function(x, ...) { cat("<afs_spatial_residuals> residual=",x$residual_type,"\n",sep=""); print(x$summary); invisible(x) }
#' @export
print.afs_sensitivity <- function(x, ...) { cat("<afs_sensitivity> engine=",x$engine,"\n",sep=""); print(x$comparison); invisible(x) }
#' @export
print.afs_bootstrap <- function(x, ...) { cat("<afs_bootstrap> method=",x$method," B=",x$B," success=",x$n_success,"\n",sep=""); if(!is.null(x$status))print(x$status); invisible(x) }
#' @export
print.afs_model_bootstrap <- function(x, ...) { cat("<afs_model_bootstrap> B=",x$B," compared=",x$n_compared,"\n",sep=""); print(x$frequencies); invisible(x) }
#' @export
print.afs_precision_bootstrap <- function(x, ...) { cat("<afs_precision_bootstrap> B=",x$B," success=",x$n_success,"\n",sep=""); print(x$summary); invisible(x) }
#' @export
print.afs_rank_bootstrap <- function(x, ...) { cat("<afs_rank_bootstrap> B=",x$B," success=",x$n_success," term=",x$term,"\n",sep=""); print(x$summary); invisible(x) }

print.afs_bayes <- function(x, ...) {
  cat("<afs_bayes> engine=",x$engine," role=",x$role," approximation=",x$approximation$type %||% "backend_native","\n",sep="")
  if(!is.null(x$posterior$rho_summary)) print(x$posterior$rho_summary) else if(!is.null(x$posterior$fixed)) print(utils::head(x$posterior$fixed,12L)) else if(!is.null(x$posterior$n_success)) cat("chains success=",x$posterior$n_success," failed=",x$posterior$n_failed,"\n",sep="")
  invisible(x)
}


#' @export
print.afs_simulation <- function(x, ...) { cat("<afs_simulation> component=",x$component," engine=",x$engine," n=",length(x$draws),"\n",sep=""); cat(" hash:",substr(x$simulation_hash,1,16),"...\n"); invisible(x) }
#' @export
print.afs_power <- function(x, ...) { cat("<afs_power> target=",x$target," n_sim=",x$n_sim," success=",x$n_success," failure_rate=",signif(x$failure_rate,4),"\n",sep=""); print(x$summary); invisible(x) }
#' @export
print.afs_design_candidates <- function(x, ...) { cat("<afs_design_candidates> requested=",x$n_requested," accepted=",x$n_accepted," rejected=",nrow(x$rejected),"\n",sep=""); print(x$accepted); invisible(x) }
#' @export
print.afs_design_evaluation <- function(x, ...) { cat("<afs_design_evaluation> candidates=",nrow(x$summary)," truth_states=",x$n_sim," paired=",x$paired_truth,"\n",sep=""); print(x$summary); invisible(x) }
#' @export
print.afs_design_recommendation <- function(x, ...) { cat("<afs_design_recommendation> rule=",x$rule," selected/equivalent=",paste(x$selected_or_equivalent,collapse=", "),"\n",sep=""); print(x$table); invisible(x) }
#' @export
print.afs_workflow <- function(x, ...) { cat("<afs_workflow> spatial=",x$settings$spatial," uncertainty=",x$settings$uncertainty," selected/equivalent=",paste(x$selected_or_equivalent,collapse=", "),"\n",sep=""); print(x$routing_log); invisible(x) }
#' @export
print.afs_report_manifest <- function(x, ...) { cat("<afs_report_manifest> format=",x$format," recomputed=",x$recomputed,"\n file: ",x$file,"\n",sep=""); invisible(x) }
