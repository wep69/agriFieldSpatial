#' Bayesian separable AR1 x AR1 lattice model through INLA grid integration
#'
#' Integrates over an explicit finite grid of row and column correlations
#' (default: 18 Fisher-z-uniform points reaching +-0.98). At each grid cell, a
#' separable AR1 x AR1 precision matrix is supplied to an INLA `generic0`
#' latent field with no sum-to-zero constraint, so the PC precision prior
#' acts on the unit-variance field as declared (`generic0` has no
#' `scale.model` option; passing one makes every cell fail on current INLA).
#' INLA's `generic0` marginal likelihood omits the latent-prior determinant
#' term `0.5 * log|Q|` for the supplied precision matrix, which varies
#' strongly with rho; each cell's log marginal likelihood is therefore
#' corrected by `+ 0.5 * log|Q|` (raw and corrected values are both retained
#' in the grid audit) before combining with explicit Fisher-z Normal priors
#' and trapezoidal quadrature cell widths. Without that correction the rho
#' posterior is driven to zero regardless of the data. Fixed-effect,
#' observation-precision and random-group priors are explicit and recorded
#' (see `control`), never left as undeclared INLA defaults. Failed cells
#' remain in the audit table, boundary posterior mass is reported, and
#' fixed-effect (including genotype) posterior summaries are combined over
#' the grid. Failed cells are never silently discarded.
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
#'   Further `control` elements: `prior_observation` and `prior_random` PC
#'   precision priors `c(sd0, P(sd > sd0))` for the Gaussian observation
#'   precision and iid random groups (default: `prior_precision`, declared in
#'   the output); `prior_fixed_prec` fixed-effect prior precision (default
#'   `1e-4`, i.e. N(0, 100^2), proper so marginal likelihoods are comparable
#'   across grid cells); `max_failure_fraction` abort threshold for failed
#'   grid cells (default 0.5); `keep_fits`.
#' @return S3 `afs_bayes` with grid posterior, posterior rho and fixed-effect
#'   summaries, boundary-mass/failure diagnostics and backend fits optionally retained.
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
  # Argument/prior validation precedes the backend check so a missing prior is
  # never masked by a missing INLA installation.
  if (!identical(family,"gaussian")) afs_abort("AFS_E_BACKEND_CAPABILITY","The separable INLA grid-integration adapter is validated only for Gaussian responses.")
  pr <- afs_bayes_rho_prior(prior_rho_row,"prior_rho_row"); pc <- afs_bayes_rho_prior(prior_rho_col,"prior_rho_col"); pp <- afs_bayes_precision_prior(prior_precision)
  dots <- list(...); control <- dots$control %||% list(); dots$control <- NULL
  # Explicit priors for every component INLA would otherwise default silently.
  prior_obs <- if (is.null(control$prior_observation)) pp else afs_bayes_precision_prior(control$prior_observation, "control$prior_observation")
  prior_rnd <- if (is.null(control$prior_random)) pp else afs_bayes_precision_prior(control$prior_random, "control$prior_random")
  prior_fixed_prec <- control$prior_fixed_prec %||% 1e-4
  if (!is.numeric(prior_fixed_prec) || length(prior_fixed_prec)!=1L || !is.finite(prior_fixed_prec) || prior_fixed_prec<=0) afs_abort("AFS_E_BAYES_PRIOR","`control$prior_fixed_prec` must be a single positive precision.")
  max_failure_fraction <- control$max_failure_fraction %||% 0.5
  if (!is.numeric(max_failure_fraction) || length(max_failure_fraction)!=1L || !is.finite(max_failure_fraction) || max_failure_fraction<0 || max_failure_fraction>1) afs_abort("AFS_E_ARGUMENT","`control$max_failure_fraction` must lie in [0, 1].")
  if (!requireNamespace("INLA",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","The INLA backend is not installed/configured for Bayesian AR1xAR1.")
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
  if(length(random_groups)) for(j in seq_along(random_groups)){nm<-paste0(".afs_re_",j);Xdf[[nm]]<-as.integer(as.factor(dat[[random_groups[j]]][rows]));random_terms<-c(random_terms,paste0("f(",nm,",model='iid',hyper=list(prec=list(prior='pc.prec',param=c(",prior_rnd[1L],",",prior_rnd[2L],"))))"))}
  fixed_names <- setdiff(names(Xdf),c(".afs_field_index",grep("^\\.afs_re_",names(Xdf),value=TRUE)))
  prior_prec <- list(prec=list(prior="pc.prec",param=pp))
  grid <- expand.grid(rho_row=gridv,rho_col=gridv,KEEP.OUT.ATTRS=FALSE); grid$log_mlik<-NA_real_;grid$log_mlik_raw<-NA_real_;grid$logdet_precision_half<-NA_real_;grid$log_prior<-NA_real_;grid$status<-"failed";grid$message<-NA_character_
  fits <- if(keep_fits) vector("list",nrow(grid)) else NULL
  fixed_summaries <- vector("list",nrow(grid))
  for(i in seq_len(nrow(grid))){
    qr <- tryCatch(afs_ar1_precision_unit(length(li$row_values),grid$rho_row[i]),error=function(e)NULL); qc <- tryCatch(afs_ar1_precision_unit(length(li$col_values),grid$rho_col[i]),error=function(e)NULL)
    if(is.null(qr)||is.null(qc)){grid$message[i]<-"precision construction failed";next}
    Q <- kronecker(qr,qc); Q <- Matrix::Matrix(Q,sparse=TRUE)
    # 0.5*log|Q| for Q = Q_row (x) Q_col: log|Q| = n_col*log|Q_row| +
    # n_row*log|Q_col|.  INLA generic0 omits this determinant from its
    # marginal likelihood; omitting it here would bias rho to zero.
    logdet_half <- 0.5 * (length(li$col_values) * as.numeric(determinant(qr, logarithm=TRUE)$modulus) +
                          length(li$row_values) * as.numeric(determinant(qc, logarithm=TRUE)$modulus))
    dd <- Xdf; dd$.afs_y <- y
    # constr=FALSE: the declared PC prior must act on the precision of the
    # unit-variance separable field itself.  (generic0 has no scale.model
    # option in current INLA; supplying one fails every grid cell.)
    rhs <- paste(c(fixed_names,random_terms,"f(.afs_field_index, model='generic0', Cmatrix=Q, hyper=prior_prec, constr=FALSE)"),collapse=" + ")
    finla <- stats::as.formula(paste(".afs_y ~ -1 +",rhs)); env<-new.env(parent=environment()); env$Q<-Q;env$prior_prec<-prior_prec;environment(finla)<-env
    args <- list(formula=finla,family="gaussian",data=dd,
                   control.fixed=list(mean=0,prec=prior_fixed_prec,mean.intercept=0,prec.intercept=prior_fixed_prec),
                   control.family=list(hyper=list(prec=list(prior="pc.prec",param=prior_obs))),
                   # DIC/WAIC/CPO/config are not used by the grid posterior;
                   # computing them per cell only multiplies the grid cost.
                   control.compute=list(dic=FALSE,waic=FALSE,cpo=FALSE,config=FALSE),verbose=FALSE)
    for (nm in names(dots)) args[[nm]] <- dots[[nm]]
    z <- tryCatch(do.call(INLA::inla,args),error=function(e)e)
    if(inherits(z,"error")){grid$message[i]<-conditionMessage(z);next}
    lm_raw <- afs_bayes_inla_log_mlik(z); if(!is.finite(lm_raw)){grid$message[i]<-"marginal likelihood unavailable";next}
    grid$log_mlik_raw[i]<-lm_raw;grid$logdet_precision_half[i]<-logdet_half
    grid$log_mlik[i]<-lm_raw+logdet_half;grid$log_prior[i]<-afs_bayes_log_rho_prior(grid$rho_row[i],pr)+afs_bayes_log_rho_prior(grid$rho_col[i],pc);grid$status[i]<-"ok";grid$message[i]<-NA_character_;fixed_summaries[[i]]<-z$summary.fixed %||% NULL;if(keep_fits)fits[[i]]<-z
  }
  gp <- afs_bayes_grid_posterior(grid); grid <- gp$grid
  if (!is.finite(afs_bayes_logsumexp(grid$log_mlik+grid$log_prior+grid$log_quadrature))) {
    msgs <- unique(stats::na.omit(grid$message))
    afs_abort("AFS_E_BACKEND_CAPABILITY",paste0(
      "All Bayesian AR1xAR1 grid cells failed or had invalid marginal likelihoods.",
      if (length(msgs)) paste0(" First backend message(s): ",paste(utils::head(msgs,3L),collapse=" | ")) else ""))
  }
  if (gp$failures$failure_fraction > max_failure_fraction) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Bayesian AR1xAR1 grid failure fraction ",round(gp$failures$failure_fraction,3)," exceeds `control$max_failure_fraction` = ",max_failure_fraction,"; the renormalised posterior would not be defensible. Inspect `message` in the grid audit by rerunning with a higher threshold only if the failure pattern is understood."))
  qrow<-afs_bayes_weighted_quantile(grid$rho_row,grid$posterior_weight);qcol<-afs_bayes_weighted_quantile(grid$rho_col,grid$posterior_weight)
  sm <- tibble::tibble(parameter=c("rho_row","rho_col"),mean=c(sum(grid$rho_row*grid$posterior_weight),sum(grid$rho_col*grid$posterior_weight)),q025=c(qrow[1],qcol[1]),median=c(qrow[2],qcol[2]),q975=c(qrow[3],qcol[3]))
  fixed_summary <- afs_bayes_mixture_fixed(fixed_summaries,grid$posterior_weight)
  genotype_summary <- NULL
  if (!is.null(fixed_summary)) {
    gcol <- if (!is.null(design)) afs_prop(design,"genotype") %||% NULL else NULL
    if (!is.null(gcol)) {
      hit <- grepl(paste0("^",make.names(gcol)),fixed_summary$term)
      if (any(hit)) genotype_summary <- fixed_summary[hit,,drop=FALSE]
    }
  }
  post <- list(grid=tibble::as_tibble(grid),rho_summary=sm,
               fixed_summary=if (is.null(fixed_summary)) NULL else tibble::as_tibble(fixed_summary),
               genotype_summary=if (is.null(genotype_summary)) NULL else tibble::as_tibble(genotype_summary),
               fixed_summary_method=attr(fixed_summary,"method") %||% NA_character_,
               fixed_mixture_components=attr(fixed_summary,"components") %||% NULL,
               prob_rho_row_positive=sum(grid$posterior_weight[grid$rho_row>0]),
               prob_rho_col_positive=sum(grid$posterior_weight[grid$rho_col>0]),
               boundary_mass=gp$boundary_mass)
  diag <- list(n_grid=nrow(grid),n_success=gp$failures$n_success,n_failed=gp$failures$n_failed,
               failure_fraction=gp$failures$failure_fraction,
               failure_fraction_outer=gp$failures$failure_fraction_outer,
               failure_fraction_inner=gp$failures$failure_fraction_inner,
               failures_concentrated_outer=gp$failures$concentrated_outer,
               boundary_mass=gp$boundary_mass,
               boundary_mass_max=max(unlist(gp$boundary_mass)),
               effective_grid=gp$effective_grid,validation_tier="tier2")
  priors <- list(rho_row=pr,rho_col=pc,precision=pp,
                 observation_precision=prior_obs,random_precision=prior_rnd,
                 fixed=list(mean=0,prec=prior_fixed_prec),
                 observation_defaulted_to_precision=is.null(control$prior_observation),
                 random_defaulted_to_precision=is.null(control$prior_random))
  spec <- AfsBayesSpec(backend="INLA",priors=priors,spatial_prior=list(type="separable_ar1xar1_grid"),control=control,seed=NULL,diagnostics=c("grid_failures","boundary_mass","marginal_likelihood"),metadata=list(release="0.8.0"))
  out <- afs_bayes_bundle("INLA","ar1xar1",if(keep_fits)fits else NULL,dat,design,f,priors,post,diag,tibble::tibble(step="bayes_ar1xar1",selected_engine="INLA",approximation="finite_rho_grid"),NULL,list(type="INLA_generic0_grid_integration",rho_grid=gridv,quadrature="trapezoidal_cell_widths",constr=FALSE,determinant_correction="log_mlik = INLA mlik + 0.5*log|Q| (generic0 omits the latent determinant)"),metadata=list(spec=spec,analysis_rows=rows))
  if (gp$failures$n_failed>0) afs_warn("AFS_W_BAYES_FAILURES",paste0(gp$failures$n_failed," of ",nrow(grid)," Bayesian AR1xAR1 grid cells failed and received zero posterior weight; failures ",if (isTRUE(gp$failures$concentrated_outer)) "are concentrated at high |rho|, which can bias the renormalised posterior -- " else "","remain in `$posterior$grid`."))
  if (diag$boundary_mass_max>0.05) afs_warn("AFS_W_BAYES_BOUNDARY",paste0("Bayesian AR1xAR1 posterior places ",round(100*diag$boundary_mass_max,1),"% of its mass on a rho grid edge; widen `control$rho_grid` towards +-1 before interpreting rho."))
  afs_warn("AFS_W_EXPERT_TIER","Bayesian AR1xAR1 uses finite-grid integration over correlation parameters. Report the rho grid, all priors (field, observation, random, fixed), failed cells, boundary mass and effective posterior grid size.")
  out
}
