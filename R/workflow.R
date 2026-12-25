#' Run the integrated design-aware spatial field-trial workflow
#'
#' This function is an orchestrator only. It validates design semantics, fits a
#' design-based baseline, screens residual spatial structure, builds an
#' admissible candidate set, and preserves every routing decision. It can retain
#' the non-spatial baseline when evidence for spatial extension is weak.
#'
#' @param data Raw data or `afs_data`.
#' @param response Response column for raw data.
#' @param design Optional `AfsDesign`.
#' @param field Optional `AfsField`.
#' @param genotype Optional genotype column.
#' @param genotype_role Fixed or random genotype policy.
#' @param spatial `auto`, `none`, `recommended`, or `full`.
#' @param variogram `auto` or `none`.
#' @param uncertainty `none`, `bootstrap`, or `bayes`.
#' @param compare Compare fitted admissible candidates.
#' @param seed Reproducibility seed.
#' @param strict Stop when a requested route cannot be represented without changing scientific meaning.
#' @param ... Optional role/backend controls. For raw data, common names include `plot_id`, `row`, `col`, `x`, `y`, `block`, and `treatment`; Bayesian uncertainty requires explicit `bayes_args`.
#' @return S3 `afs_workflow` with validated data, baseline, diagnostics, candidates, comparison, uncertainty, and routing log.
#' @examples
#' data(afs_wheat_grid)
#' afs_workflow(afs_wheat_grid,"yield",genotype="genotype",spatial="auto",variogram="auto",uncertainty="none",compare=TRUE,seed=901,plot_id="plot_id",row="row",col="col",block="block")
#' data(afs_maize_rcbd)
#' afs_workflow(afs_maize_rcbd,"yield",spatial="none",compare=FALSE,seed=902,plot_id="plot_id",row="row",col="col",block="block",treatment="nitrogen")
#' \dontrun{afs_workflow(afs_wheat_grid,"yield",genotype="genotype",uncertainty="bayes",bayes_args=list(prior_range=c(5,.05),prior_sigma=c(1,.05)),plot_id="plot_id",row="row",col="col",block="block")}
#' @export
afs_workflow <- function(data, response, design = NULL, field = NULL, genotype = NULL,
                         genotype_role = c("fixed","random"),
                         spatial = c("auto","none","recommended","full"),
                         variogram = c("auto","none"),
                         uncertainty = c("none","bootstrap","bayes"),
                         compare = TRUE, seed = NULL, strict = TRUE, ...) {
  genotype_role<-afs_match(genotype_role,c("fixed","random"),"genotype_role"); spatial<-afs_match(spatial,c("auto","none","recommended","full"),"spatial"); variogram<-afs_match(variogram,c("auto","none"),"variogram"); uncertainty<-afs_match(uncertainty,c("none","bootstrap","bayes"),"uncertainty"); afs_assert_flag(compare,"compare"); afs_assert_flag(strict,"strict")
  dots<-list(...); routing<-list(); failures<-list()
  if(inherits(data,"afs_data")) x<-data else {
    if(!is.data.frame(data)) afs_abort("AFS_E_ARGUMENT","`data` must be raw tabular data or `afs_data`.")
    getrole<-function(nm,default=NULL) dots[[nm]]%||%if(!is.null(default)&&default%in%names(data))default else NULL
    pid<-getrole("plot_id","plot_id"); if(is.null(pid)) afs_abort("AFS_E_DESIGN_UNDEFINED","Raw-data workflow requires an explicit `plot_id` argument or a `plot_id` column.")
    x<-afs_data(data,response=response,plot_id=pid,row=getrole("row","row"),col=getrole("col","col"),x=getrole("x","x"),y=getrole("y","y"),block=getrole("block","block"),replicate=getrole("replicate","replicate"),treatment=getrole("treatment","treatment"),genotype=genotype%||%getrole("genotype","genotype"),check=getrole("check","check"),strict=strict)
  }
  if(!is.null(field)) {
    if(!afs_is_s7(field,AfsField)) afs_abort("AFS_E_COORDINATE_INVALID","`field` must be an `AfsField`.")
    attr(x,"afs_field")<-field
  }
  if(is.null(design)) {
    roles<-attr(x,"afs_roles",exact=TRUE)
    # Fixed genotype/treatment: block is a fixed design factor too, so the
    # baseline is the classical design model and the native geostatistical
    # candidate (fixed mean + correlated residuals) remains admissible.
    # Declaring block random by default would force a mixed baseline and
    # silently skip the spatial candidate.
    fixed<-character()
    if(genotype_role=="fixed"&& !is.null(roles$genotype))fixed<-c(fixed,"genotype") else if(!is.null(roles$treatment))fixed<-c(fixed,"treatment")
    random<-character()
    if(genotype_role=="random"){ if(!is.null(roles$block))random<-c(random,"block"); if(!is.null(roles$genotype))random<-c(random,"genotype") }
    else if(!is.null(roles$block)) fixed<-c(fixed,"block")
    if(!length(fixed)) fixed<-NULL
    design<-afs_design(x,type="auto",block=roles$block,treatment=roles$treatment,genotype=roles$genotype,check=roles$check,fixed=fixed,random=random,strict=strict)
  } else if(!afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","`design` must be NULL or an `AfsDesign`.")
  val<-afs_validate(x,design,level="full",strict=strict); routing[[length(routing)+1L]]<-tibble::tibble(step="validate",decision=if(any(val$results$status=="FAIL"))"fail" else "continue",reason="design and geometry audit")
  baseline_engine <- dots$baseline_engine %||% "auto"
  if (identical(baseline_engine,"auto") && genotype_role == "fixed" && !any(vapply(c("lme4","nlme","sommer"),requireNamespace,logical(1),quietly=TRUE))) {
    baseline_engine <- "classical"
    routing[[length(routing)+1L]] <- tibble::tibble(step="baseline_backend",decision="classical",reason="no optional mixed backend installed; fixed-treatment design can be represented by the design-aware classical baseline")
  }
  base<-tryCatch(afs_fit_baseline(x,design,genotype=genotype_role,engine=baseline_engine),error=function(e)e)
  if(inherits(base,"error")) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Integrated workflow could not fit the design-aware baseline: ",conditionMessage(base)))
  routing[[length(routing)+1L]]<-tibble::tibble(step="baseline",decision=base$engine,reason="design-aware baseline fitted before spatial diagnosis")
  diagnostic<-NULL; vgm<-NULL; vgm_fit<-NULL; models<-list(baseline_model=base); comp<-NULL; selected<-"baseline"
  if(spatial!="none") {
    diagnostic<-tryCatch(afs_spatial_signal(base,permutations=as.integer(dots$permutations%||%199L),seed=seed),error=function(e)e)
    if(inherits(diagnostic,"error")) {failures$diagnostic<-conditionMessage(diagnostic); if(strict) afs_abort("AFS_E_BACKEND_CAPABILITY",failures$diagnostic)}
    material<-!inherits(diagnostic,"error")&&isTRUE(diagnostic$material)
    proceed<-spatial%in%c("full") || (spatial%in%c("auto","recommended")&&material)
    routing[[length(routing)+1L]]<-tibble::tibble(step="spatial_screen",decision=if(proceed)"extend" else "retain_baseline",reason=if(material)"material residual spatial diagnostics" else "weak/incomplete residual spatial evidence")
    if(proceed && variogram=="auto") {
      vgm<-tryCatch(afs_variogram(base,n_lags=as.integer(dots$n_lags%||%8L),backend="native"),error=function(e)e)
      if(!inherits(vgm,"error")) {
        vgm_fit<-tryCatch(afs_variogram_fit(vgm,family=dots$covariance%||%"exponential",method="wls",backend="native"),error=function(e)e)
      }
    }
    if(proceed) {
      # Native geostatistical candidate is used only when the declared fixed/random
      # policy is compatible with a fixed-mean correlated residual model.
      pol<-afs_prop(design,"fixed_random_policy")%||%list(); rnd<-pol$random_columns%||%character()
      if(!length(rnd)) {
        # Match the baseline likelihood type so AICc/BIC are comparable:
        # classical (ML) baseline -> ML geostat; REML mixed baseline -> REML.
        gm<-tryCatch(afs_fit_geostat(base$formula,x,design=design,covariance=dots$covariance%||%"exponential",method=if(isTRUE(base$REML))"reml" else "ml",engine="native"),error=function(e)e)
        if(!inherits(gm,"error")) models$geostat<-gm else failures$geostat<-conditionMessage(gm)
      }
      if(spatial=="full") {
        rm<-tryCatch(afs_fit_rowcol(base$formula,x,design=design,row=attr(x,"afs_roles",exact=TRUE)$row,col=attr(x,"afs_roles",exact=TRUE)$col,engine="auto"),error=function(e)e)
        if(!inherits(rm,"error"))models$rowcol<-rm else failures$rowcol<-conditionMessage(rm)
        if(requireNamespace("SpATS",quietly=TRUE)) {sm<-tryCatch(afs_fit_spats(response=response,genotype=genotype%||%attr(x,"afs_roles",exact=TRUE)$genotype,data=x,design=design,genotype_as=genotype_role,row=attr(x,"afs_roles",exact=TRUE)$row,col=attr(x,"afs_roles",exact=TRUE)$col),error=function(e)e);if(!inherits(sm,"error"))models$spats<-sm else failures$spats<-conditionMessage(sm)}
      }
    }
    if(compare&&length(models)>=2L) {
      comp<-tryCatch(do.call(afs_compare,c(models,list(baseline="baseline_model",mode="scientific",criteria=c("aicc","bic","residual_variance","residual_spatial","sed")))),error=function(e)e)
      if(!inherits(comp,"error"))selected<-sub("^baseline_model$","baseline",comp$selected) else failures$comparison<-conditionMessage(comp)
    }
  }
  unc<-NULL
  if (uncertainty != "none" && length(selected) > 1L) {
    routing[[length(routing)+1L]]<-tibble::tibble(step="uncertainty_target",decision=selected[[1L]],reason=paste0("multiple candidates remain equivalent (",paste(selected,collapse=", "),"); uncertainty is computed for the first listed candidate only and must not be read as model-averaged"))
    afs_warn("AFS_W_MODEL_EQUIVALENCE", paste0("Uncertainty target is `",selected[[1L]],"` among equivalent candidates ",paste(selected,collapse=", "),"; it is not model-averaged."))
  }
  target_key<-if(length(selected)&&selected[[1L]]!="baseline")selected[[1L]] else "baseline_model"; target_model<-models[[target_key]] %||% base
  if(uncertainty=="bootstrap") {
    B<-as.integer(dots$B%||%199L); unc<-tryCatch(afs_bootstrap(target_model,method=dots$bootstrap_method%||%"parametric",B=B,seed=seed,refit=isTRUE(dots$bootstrap_refit%||%FALSE)),error=function(e)e); if(inherits(unc,"error")){failures$uncertainty<-conditionMessage(unc);if(strict)afs_abort("AFS_E_BACKEND_CAPABILITY",failures$uncertainty)}
  } else if(uncertainty=="bayes") {
    ba<-dots$bayes_args; if(is.null(ba)||!is.list(ba)) afs_abort("AFS_E_BAYES_PRIOR","Bayesian workflow routing requires explicit `bayes_args` with prior metadata; no default priors are invented.")
    form<-base$formula; unc<-tryCatch(do.call(afs_bayes_spde,c(list(formula=form,data=x,design=design,genotype=genotype_role,seed=seed),ba)),error=function(e)e); if(inherits(unc,"error")){failures$uncertainty<-conditionMessage(unc);if(strict)afs_abort("AFS_E_BACKEND_CAPABILITY",failures$uncertainty)}
  }
  route<-tibble::as_tibble(do.call(rbind,routing)); structure(list(data=x,field=afs_field(x),design=design,validation=val,baseline=base,diagnostic=diagnostic,variogram=vgm,variogram_fit=vgm_fit,models=models,comparison=if(inherits(comp,"error"))NULL else comp,selected_or_equivalent=selected,uncertainty=if(inherits(unc,"error"))NULL else unc,failures=failures,routing_log=route,settings=list(genotype_role=genotype_role,spatial=spatial,variogram=variogram,uncertainty=uncertainty,compare=compare,seed=seed,strict=strict),workflow_hash=afs_hash(list(data=attr(x,"afs_hash",exact=TRUE),design=afs_prop(design,"metadata")$data_hash,settings=list(genotype_role,spatial,variogram,uncertainty,compare,seed)))),class="afs_workflow")
}
