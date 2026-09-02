#' Bayesian separable AR1 x AR1 lattice model through INLA grid integration
#'
#' The 0.8.0 implementation integrates over an explicit finite grid of row and
#' column correlations. At each grid cell, a separable AR1 x AR1 precision matrix
#' is supplied to an INLA `generic0` latent field; marginal likelihoods are then
#' combined with explicit Fisher-z Normal priors. Failed cells remain in the audit
#' table and are never silently discarded.
#'
#' @param formula Fixed-effect formula retaining design fixed effects.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`.
#' @param row,col Ordered lattice columns.
#' @param prior_rho_row,prior_rho_col Fisher-z Normal priors as `c(mean, sd)`.
#' @param prior_precision PC precision prior as `c(sd0, P(sd > sd0))`.
#' @param family Currently Gaussian in the validated 0.8.0 grid adapter.
#' @param engine Must be `"INLA"`.
#' @param ... Additional INLA arguments. Use `control = list(rho_grid=...)` inside `...` only through a named `control` element.
#' @return S3 `afs_bayes` with grid posterior, posterior rho summaries and backend fits optionally retained.
#' @examples
#' \dontrun{b <- afs_bayes_ar1xar1(yield ~ genotype + factor(block), wheat, d, prior_rho_row=c(0,.75), prior_rho_col=c(0,.75), prior_precision=c(5,.05))}
#' \dontrun{b <- afs_bayes_ar1xar1(yield ~ genotype, wheat, d, prior_rho_row=c(.4,.5), prior_rho_col=c(0,.8), prior_precision=c(5,.05), control=list(rho_grid=seq(-.7,.9,by=.2)))}
#' \dontrun{b <- afs_bayes_ar1xar1(yield ~ genotype, wheat, d, prior_rho_row=c(0,.4), prior_rho_col=c(0,.4), prior_precision=c(3,.05)); b$posterior$rho_summary}
#' @export
afs_bayes_ar1xar1 <- function(formula, data, design = NULL,
                               row = "row", col = "col",
                               prior_rho_row = NULL, prior_rho_col = NULL,
                               prior_precision = NULL, family = "gaussian",
                               engine = "INLA", ...) {
  dat <- afs_get_data(data); formula <- afs_as_formula(formula)
  if (!identical(engine,"INLA")) afs_abort("AFS_E_ARGUMENT","`engine` must be `INLA` for `afs_bayes_ar1xar1()`.")
  if (!requireNamespace("INLA",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The INLA backend is not installed/configured for Bayesian AR1xAR1.")
  if (!identical(family,"gaussian")) afs_abort("AFS_E_BACKEND_CAPABILITY","Release 0.8.0 validates the separable INLA grid-integration adapter only for Gaussian responses.")
  pr <- afs_bayes_rho_prior(prior_rho_row,"prior_rho_row"); pc <- afs_bayes_rho_prior(prior_rho_col,"prior_rho_col"); pp <- afs_bayes_precision_prior(prior_precision)
  dots <- list(...); control <- dots$control %||% list(); dots$control <- NULL
  gridv <- afs_bayes_grid(control); keep_fits <- isTRUE(control$keep_fits %||% FALSE)
  li <- afs_lattice_info(dat,row,col,TRUE)
  if (!li$complete) afs_abort("AFS_E_AR1_GRID","Bayesian AR1xAR1 0.8.0 requires a complete rectangular observed lattice; use SPDE for irregular/incomplete geometry.")
  f <- afs_bayes_design_fixed_formula(formula,design); mf <- stats::model.frame(f,data=as.data.frame(dat),na.action=stats::na.omit)
  rows <- suppressWarnings(as.integer(rownames(mf))); if(anyNA(rows)) rows <- match(rownames(mf),rownames(dat))
  y <- as.numeric(stats::model.response(mf)); if (any(!is.finite(y))) afs_abort("AFS_E_ARGUMENT","Gaussian Bayesian AR1xAR1 requires finite response values in analysis rows.")
  rr <- match(dat[[li$row]][rows],li$row_values); cc <- match(dat[[li$col]][rows],li$col_values)
  if (length(rows) != length(li$row_values)*length(li$col_values)) afs_abort("AFS_E_AR1_GRID","The analysis rows must retain the complete lattice; response missingness requires a dedicated missing-data INLA stack route.")
  # Canonical field index varies column fastest within each row, matching kronecker(Q_row, Q_col); observations are mapped through idx.
  full <- expand.grid(.col=seq_along(li$col_values),.row=seq_along(li$row_values),KEEP.OUT.ATTRS=FALSE)
  idx <- match(paste(rr,cc,sep="::"),paste(full$.row,full$.col,sep="::"))
  X <- stats::model.matrix(f,data=mf); Xdf<-as.data.frame(X); names(Xdf)<-make.names(names(Xdf),unique=TRUE)
  field_id <- seq_len(nrow(full)); Xdf$.afs_field_index <- idx
  random_groups <- afs_random_terms_from_design(design); overlap <- intersect(random_groups,all.vars(f)); if(length(overlap)) afs_abort("AFS_E_DESIGN_INCONSISTENT",paste0("Random design role(s) also occur as fixed terms: ",paste(overlap,collapse=", "),"."))
  random_terms <- character()
  if(length(random_groups)) for(j in seq_along(random_groups)){nm<-paste0(".afs_re_",j);Xdf[[nm]]<-as.integer(as.factor(dat[[random_groups[j]]][rows]));random_terms<-c(random_terms,paste0("f(",nm,",model='iid')"))}
  fixed_names <- setdiff(names(Xdf),c(".afs_field_index",grep("^\\.afs_re_",names(Xdf),value=TRUE)))
  prior_prec <- list(prec=list(prior="pc.prec",param=pp))
  grid <- expand.grid(rho_row=gridv,rho_col=gridv,KEEP.OUT.ATTRS=FALSE); grid$log_mlik<-NA_real_;grid$log_prior<-NA_real_;grid$status<-"failed";grid$message<-NA_character_
  fits <- if(keep_fits) vector("list",nrow(grid)) else NULL
  for(i in seq_len(nrow(grid))){
    qr <- tryCatch(afs_ar1_precision_unit(length(li$row_values),grid$rho_row[i]),error=function(e)NULL); qc <- tryCatch(afs_ar1_precision_unit(length(li$col_values),grid$rho_col[i]),error=function(e)NULL)
    if(is.null(qr)||is.null(qc)){grid$message[i]<-"precision construction failed";next}
    Q <- kronecker(qr,qc); Q <- Matrix::Matrix(Q,sparse=TRUE)
    dd <- Xdf; dd$.afs_y <- y
    rhs <- paste(c(fixed_names,random_terms,"f(.afs_field_index, model='generic0', Cmatrix=Q, hyper=prior_prec)"),collapse=" + ")
    finla <- stats::as.formula(paste(".afs_y ~ -1 +",rhs)); env<-new.env(parent=environment()); env$Q<-Q;env$prior_prec<-prior_prec;environment(finla)<-env
    args <- c(list(formula=finla,family="gaussian",data=dd,control.compute=list(dic=TRUE,waic=TRUE,cpo=TRUE,config=TRUE),verbose=FALSE),dots)
    z <- tryCatch(do.call(INLA::inla,args),error=function(e)e)
    if(inherits(z,"error")){grid$message[i]<-conditionMessage(z);next}
    lm <- afs_bayes_inla_log_mlik(z); if(!is.finite(lm)){grid$message[i]<-"marginal likelihood unavailable";next}
    grid$log_mlik[i]<-lm;grid$log_prior[i]<-afs_bayes_log_rho_prior(grid$rho_row[i],pr)+afs_bayes_log_rho_prior(grid$rho_col[i],pc);grid$status[i]<-"ok";grid$message[i]<-NA_character_;if(keep_fits)fits[[i]]<-z
  }
  logpost <- grid$log_mlik+grid$log_prior; z0<-afs_bayes_logsumexp(logpost); if(!is.finite(z0)) afs_abort("AFS_E_BACKEND_CAPABILITY","All Bayesian AR1xAR1 grid cells failed or had invalid marginal likelihoods.")
  grid$posterior_weight<-ifelse(is.finite(logpost),exp(logpost-z0),0); grid$posterior_weight<-grid$posterior_weight/sum(grid$posterior_weight)
  qrow<-afs_bayes_weighted_quantile(grid$rho_row,grid$posterior_weight);qcol<-afs_bayes_weighted_quantile(grid$rho_col,grid$posterior_weight)
  sm <- tibble::tibble(parameter=c("rho_row","rho_col"),mean=c(sum(grid$rho_row*grid$posterior_weight),sum(grid$rho_col*grid$posterior_weight)),q025=c(qrow[1],qcol[1]),median=c(qrow[2],qcol[2]),q975=c(qrow[3],qcol[3]))
  post <- list(grid=tibble::as_tibble(grid),rho_summary=sm,prob_rho_row_positive=sum(grid$posterior_weight[grid$rho_row>0]),prob_rho_col_positive=sum(grid$posterior_weight[grid$rho_col>0]))
  diag <- list(n_grid=nrow(grid),n_success=sum(grid$status=="ok"),n_failed=sum(grid$status!="ok"),effective_grid=1/sum(grid$posterior_weight^2),validation_tier="tier2")
  spec <- AfsBayesSpec(backend="INLA",priors=list(rho_row=pr,rho_col=pc,precision=pp),spatial_prior=list(type="separable_ar1xar1_grid"),control=control,seed=NULL,diagnostics=c("grid_failures","marginal_likelihood"),metadata=list(release="0.8.0"))
  out <- afs_bayes_bundle("INLA","ar1xar1",if(keep_fits)fits else NULL,dat,design,f,list(rho_row=pr,rho_col=pc,precision=pp),post,diag,tibble::tibble(step="bayes_ar1xar1",selected_engine="INLA",approximation="finite_rho_grid"),NULL,list(type="INLA_generic0_grid_integration",rho_grid=gridv),metadata=list(spec=spec,analysis_rows=rows))
  afs_warn("AFS_W_EXPERT_TIER","Bayesian AR1xAR1 uses finite-grid integration over correlation parameters in release 0.8.0. Report the rho grid, priors, failed cells and effective posterior grid size.")
  out
}
