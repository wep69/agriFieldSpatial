#' Freeze a design-aware spatial analysis plan
#'
#' @param data Canonical `afs_data`.
#' @param design `AfsDesign`.
#' @param goal Scientific goal.
#' @param genotype Fixed/random role policy.
#' @param spatial Spatial-analysis policy.
#' @param variogram Variogram policy.
#' @param uncertainty Uncertainty layer.
#' @param candidates Optional explicit model candidate IDs.
#' @param seed Optional non-negative integer seed.
#' @param strict Whether explicit unavailable candidate backends should stop planning.
#' @param metadata Additional plan metadata.
#' @return An `AfsSpatialPlan` S7 object. No model is fitted.
#' @examples
#' d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
#' x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
#' des <- afs_design(x,"rcbd",block="block",treatment="trt",fixed="treatment")
#' p <- afs_plan(x,des,goal="inference",spatial="screen",seed=260831)
#' p
#' \dontrun{afs_plan(x,des,candidates="unknown_model")}
#' afs_doctor(p)
#' @export

afs_plan <- function(data, design, goal = c("inference","prediction","selection","design"),
                     genotype = c("auto","fixed","random"), spatial = c("auto","none","screen","full"),
                     variogram = c("auto","none"), uncertainty = c("none","bootstrap","bayes"),
                     candidates = NULL, seed = NULL, strict = TRUE, metadata = list()) {
  data <- afs_get_data(data); afs_assert_flag(strict,"strict")
  if (!afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","A valid `AfsDesign` is required before an analysis plan can be frozen.")
  if (!identical(afs_prop(design,"metadata")$data_hash,attr(data,"afs_hash",exact=TRUE))) afs_abort("AFS_E_DESIGN_INCONSISTENT","The design was not created from this canonical data state.")
  goal <- afs_match(goal,c("inference","prediction","selection","design"),"goal")
  genotype <- afs_match(genotype,c("auto","fixed","random"),"genotype")
  spatial <- afs_match(spatial,c("auto","none","screen","full"),"spatial")
  variogram <- afs_match(variogram,c("auto","none"),"variogram")
  uncertainty <- afs_match(uncertainty,c("none","bootstrap","bayes"),"uncertainty")
  if (!is.null(seed) && (length(seed)!=1L || is.na(seed) || seed < 0 || seed != as.integer(seed))) afs_abort("AFS_E_ARGUMENT","`seed` must be NULL or a non-negative integer.")
  v <- afs_validate(data,design,checks=c("identity","geometry","design","support","confounding"),strict=FALSE)
  if (any(v$results$status=="FAIL")) afs_abort("AFS_E_DESIGN_UNDEFINED","A design-aware plan cannot be frozen before field/design semantics are valid.")
  reg <- afs_plan_candidate_registry()
  if (is.null(candidates)) {
    candidates <- switch(spatial,
      none=c("baseline_classical","baseline_mixed"),
      screen=c("baseline_classical","baseline_mixed","row_column","spats"),
      full=c("baseline_classical","baseline_mixed","row_column","ar1xar1","spats","geostat_gstat","geostat_geoR","spde_matern","spatial_glmm"),
      auto=c("baseline_classical","baseline_mixed","row_column","spats","geostat_gstat"))
    explicit <- FALSE
  } else explicit <- TRUE
  unknown <- setdiff(candidates,reg$candidate)
  if (length(unknown)) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Unknown requested model candidate(s): ",paste(unknown,collapse=", "),"."))
  specs <- reg[match(candidates, reg$candidate), , drop = FALSE]
  caps <- afs_capabilities(details = TRUE)
  cap_key <- paste(caps$feature, caps$backend, sep = "::")
  spec_key <- paste(specs$feature, specs$backend, sep = "::")
  cap_idx <- match(spec_key, cap_key)
  if (anyNA(cap_idx)) {
    afs_abort("AFS_E_BACKEND_CAPABILITY", "One or more plan candidates are absent from the capability registry.")
  }
  for (nm in c("feature_implemented", "backend_available", "installed", "installed_version", "ready", "validation_tier")) {
    specs[[nm]] <- caps[[nm]][cap_idx]
  }
  missing <- specs$backend != "core" & !specs$backend_available
  if (strict && explicit && any(missing)) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("Explicit candidate backend(s) are not available locally: ",paste(unique(specs$backend[missing]),collapse=", "),". Use `afs_doctor()` for details."))
  if (genotype=="auto") {
    pol <- afs_prop(design,"fixed_random_policy")
    genotype_role <- if (!is.null(pol$random) && ("genotype" %in% pol$random || (afs_prop(design,"genotype") %||% "") %in% pol$random)) "random" else if (goal=="selection" && !is.null(afs_prop(design,"genotype"))) "random" else "fixed"
  } else genotype_role <- genotype
  routing <- data.frame(decision_id="plan-candidates",question="Which future model families belong to the frozen plan?",
                        candidate_set=paste(candidates,collapse=","),excluded_candidates=paste(specs$candidate[missing],collapse=","),
                        exclusion_reason=if (any(missing)) "backend not installed at plan time" else NA_character_,criterion="scientific policy + capability registry",
                        criterion_value=spatial,practical_tolerance=NA_character_,selected_or_equivalent_set=paste(candidates,collapse=","),
                        user_override=explicit,backend="core",backend_version=afs_pkg_version(),warnings=if (any(missing)) "doctor recommended" else NA_character_,timestamp=as.character(Sys.time()),stringsAsFactors=FALSE)
  plan_hash <- afs_hash(list(data_hash=attr(data,"afs_hash",exact=TRUE), design_hash=afs_hash(afs_prop(design,"metadata")), goal=goal,genotype=genotype_role,spatial=spatial,variogram=variogram,uncertainty=uncertainty,candidates=candidates,seed=seed,metadata=metadata))
  AfsSpatialPlan(
    baseline_spec=list(goal=goal,genotype_role=genotype_role,design_type=afs_prop(design,"type")),
    diagnostic_spec=list(spatial=spatial,foundational_validation=v),
    variogram_spec=list(policy=variogram), model_specs=specs,
    comparison_spec=list(retain_nonspatial=TRUE,automatic_selection=FALSE),
    uncertainty_spec=list(method=uncertainty), prediction_spec=list(goal=goal),
    seed=seed, strict=strict,
    metadata=c(list(plan_hash=plan_hash,data_hash=attr(data,"afs_hash",exact=TRUE),routing_log=routing,release="1.0.0"),metadata)
  )
}
