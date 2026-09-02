#' Encode experimental design semantics
#'
#' @param x Canonical `afs_data`.
#' @param type Declared design type. `"auto"` is deliberately conservative.
#' @param experimental_unit Column identifying the persistent experimental unit.
#' @param block,replicate,treatment,genotype,check Optional column names.
#' @param fixed,random Role names or column names declared fixed/random.
#' @param strata Optional custom randomization strata.
#' @param metadata Additional design metadata.
#' @param strict If `TRUE`, inconsistent design declarations stop construction.
#' @return An `AfsDesign` S7 object.
#' @examples
#' d <- data.frame(plot=paste0("P",1:12), block=rep(1:3,each=4), row=rep(1:3,each=4), col=rep(1:4,3), trt=rep(LETTERS[1:4],3), yield=1:12)
#' x <- afs_data(d,"yield","plot",row="row",col="col",block="block",treatment="trt")
#' des <- afs_design(x, type="rcbd", block="block", treatment="trt")
#' des
#' \dontrun{afs_design(x, type="rcbd", treatment="trt")}
#' afs_validate(x, des)
#' @export

afs_design <- function(x, type = c("auto","crd","rcbd","row_column","alpha_lattice",
                       "augmented","p_rep","custom"), experimental_unit = "plot_id",
                       block = NULL, replicate = NULL, treatment = NULL, genotype = NULL,
                       check = NULL, fixed = NULL, random = NULL, strata = NULL,
                       metadata = list(), strict = TRUE) {
  x <- afs_get_data(x); afs_assert_flag(strict,"strict")
  type <- afs_match(type, c("auto","crd","rcbd","row_column","alpha_lattice","augmented","p_rep","custom"), "type")
  roles0 <- attr(x,"afs_roles",exact=TRUE)
  inherited_policy <- attr(x, "afs_fixed_random_policy", exact = TRUE) %||% list(fixed = NULL, random = NULL)
  fixed <- fixed %||% inherited_policy$fixed
  random <- random %||% inherited_policy$random
  resolve <- function(v, nm) afs_col(x, v %||% roles0[[nm]], nm)
  if (identical(experimental_unit,"plot_id")) experimental_unit <- roles0$plot_id
  experimental_unit <- afs_col(x, experimental_unit, "experimental_unit", TRUE)
  block <- resolve(block,"block"); replicate <- resolve(replicate,"replicate")
  treatment <- resolve(treatment,"treatment"); genotype <- resolve(genotype,"genotype")
  check <- resolve(check,"check")
  if (is.null(treatment) && is.null(genotype)) afs_abort("AFS_E_DESIGN_UNDEFINED", "Declare at least a treatment or genotype role before defining the design.")
  if (!is.null(treatment) && !is.null(genotype) && identical(treatment,genotype)) afs_abort("AFS_E_DESIGN_INCONSISTENT", "Treatment and genotype cannot be the same declared column.")
  pid <- as.character(x[[experimental_unit]])
  if (anyDuplicated(pid)) afs_abort("AFS_E_DESIGN_INCONSISTENT", "The declared experimental unit is not unique at the plot level.")
  role_contract <- list(
    experimental_unit = experimental_unit, block = block, replicate = replicate,
    treatment = treatment, genotype = genotype, check = check, row = roles0$row,
    col = roles0$col, x = roles0$x, y = roles0$y, response = roles0$response
  )
  fixed_cols <- afs_normalize_model_roles(fixed, role_contract, "fixed")
  random_cols <- afs_normalize_model_roles(random, role_contract, "random")
  if (!is.null(fixed_cols) && !is.null(random_cols) && length(intersect(fixed_cols, random_cols))) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", "The same scientific role cannot be both fixed and random without an explicit comparison plan.")
  }

  target <- treatment %||% genotype
  detected <- type; evidence <- character()
  if (identical(type,"auto")) {
    if (!is.null(check)) {
      detected <- "augmented"; evidence <- "check role declared"
    } else if (!is.null(block)) {
      tab <- table(x[[block]], x[[target]], useNA="no")
      if (length(tab) && all(tab == 1L)) { detected <- "rcbd"; evidence <- "each target occurs once per block" }
      else { detected <- "custom"; evidence <- "blocking exists but incidence is not a complete RCBD" }
    } else {
      tt <- table(x[[target]], useNA="no")
      if (length(tt) && length(unique(as.integer(tt))) == 1L) { detected <- "crd"; evidence <- "balanced target replication without declared blocks" }
      else { detected <- "custom"; evidence <- "insufficient evidence for a named design" }
    }
  }
  if (detected %in% c("rcbd","alpha_lattice","augmented","p_rep") && is.null(block)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Design `",detected,"` requires a declared block variable in release 0.4.0."))

  roles <- list(experimental_unit=experimental_unit, block=block, replicate=replicate,
                treatment=treatment, genotype=genotype, check=check,
                row=roles0$row, col=roles0$col, x=roles0$x, y=roles0$y,
                response=roles0$response)
  incidence <- table(x[[block %||% experimental_unit]], x[[target]], useNA="ifany")
  support <- afs_extract_support(x, roles)
  randomization <- list(type=detected, strata=strata, evidence=evidence)
  policy <- list(fixed = fixed, random = random, fixed_columns = fixed_cols, random_columns = random_cols)
  if (!length(evidence)) evidence <- detected
  routing <- data.frame(decision_id="design-type", question="Which named design is supported?",
                        candidate_set=paste(c("crd","rcbd","row_column","alpha_lattice","augmented","p_rep","custom"),collapse=","),
                        excluded_candidates=NA_character_, exclusion_reason=NA_character_, criterion="incidence+declared roles",
                        criterion_value=paste(evidence, collapse="; "), practical_tolerance=NA_character_, selected_or_equivalent_set=detected,
                        user_override=!identical(type,"auto"), backend="core", backend_version=afs_pkg_version(),
                        warnings=NA_character_, timestamp=as.character(Sys.time()), stringsAsFactors=FALSE)
  AfsDesign(type=detected, plot_id=pid, experimental_unit=experimental_unit,
            block=block, replicate=replicate, treatment=treatment, genotype=genotype,
            check=check, subplot=roles0$subplot, whole_plot=NULL, roles=roles,
            randomization=randomization, fixed_random_policy=policy,
            metadata=c(list(data_hash=attr(x,"afs_hash",exact=TRUE), n_plots=nrow(x),
                            incidence=incidence, support_data=support, routing_log=routing), metadata))
}

#' Inspect or update semantic roles
#' @param x `afs_data` or `AfsDesign`.
#' @param response,treatment,genotype,check,block,row,col,x_coord,y_coord Optional role assignments.
#' @param fixed,random Optional fixed/random role declarations.
#' @param overwrite Must be `TRUE` to replace an incompatible existing role.
#' @return An S3 `afs_roles` object with `$object` and a readable `$roles` table.
#' @examples
#' d <- data.frame(plot=1:4,row=1,col=1:4,trt=letters[1:4],y=1:4)
#' x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
#' afs_roles(x)
#' afs_roles(x, treatment="trt", fixed="treatment")
#' \dontrun{afs_roles(x, genotype="trt")}
#' @export

afs_roles <- function(x, response = NULL, treatment = NULL, genotype = NULL, check = NULL,
                      block = NULL, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL,
                      fixed = NULL, random = NULL, overwrite = FALSE) {
  afs_assert_flag(overwrite,"overwrite")
  if (!inherits(x,"afs_data") && !afs_is_s7(x,AfsDesign)) afs_abort("AFS_E_ARGUMENT", "`x` must be `afs_data` or `AfsDesign`.")
  roles <- afs_role_registry(x)
  requested <- list(response=response,treatment=treatment,genotype=genotype,check=check,block=block,row=row,col=col,x=x_coord,y=y_coord)
  dat <- if (inherits(x,"afs_data")) x else afs_prop(x,"metadata")$support_data
  for (nm in names(requested)) {
    val <- requested[[nm]]
    if (is.null(val)) next
    val <- afs_col(dat,val,nm,TRUE)
    old <- roles[[nm]]
    if (!is.null(old) && !identical(old,val) && !overwrite) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("Role `",nm,"` is already assigned to `",old,"`; set `overwrite = TRUE` to replace it."))
    roles[[nm]] <- val
  }
  if (!is.null(roles$treatment) && !is.null(roles$genotype) && identical(roles$treatment,roles$genotype)) afs_abort("AFS_E_DESIGN_INCONSISTENT", "Treatment and genotype roles cannot point to the same column.")
  updated <- x
  if (inherits(x, "afs_data")) {
    old_policy <- attr(x, "afs_fixed_random_policy", exact = TRUE) %||% list(fixed = NULL, random = NULL)
    new_fixed <- fixed %||% old_policy$fixed
    new_random <- random %||% old_policy$random
    fixed_cols <- afs_normalize_model_roles(new_fixed, roles, "fixed")
    random_cols <- afs_normalize_model_roles(new_random, roles, "random")
    if (!is.null(fixed_cols) && !is.null(random_cols) && length(intersect(fixed_cols, random_cols))) {
      afs_abort("AFS_E_DESIGN_INCONSISTENT", "A scientific role cannot be declared both fixed and random.")
    }
    # Reconstruct through the canonical constructor so that response and geometry
    # attributes cannot become stale when a role is reassigned.
    old_field <- attr(x, "afs_field", exact = TRUE)
    old_roles <- attr(x, "afs_roles", exact = TRUE)
    old_crs <- afs_prop(old_field, "crs")
    updated <- afs_data(
      data = as.data.frame(x),
      response = roles$response,
      plot_id = roles$plot_id,
      row = roles$row, col = roles$col, x = roles$x, y = roles$y,
      block = roles$block, replicate = roles$replicate, treatment = roles$treatment,
      genotype = roles$genotype, check = roles$check, subplot = roles$subplot,
      units = attr(x, "afs_units", exact = TRUE),
      metadata = attr(x, "afs_metadata", exact = TRUE),
      strict = TRUE
    )
    # A CRS extracted from a point-sf input remains valid when the metric coordinate
    # role pair is unchanged. If the user replaces x/y, dropping the old CRS is safer
    # than silently attaching it to a different coordinate system.
    if (!is.null(old_crs) && identical(old_roles$x, roles$x) && identical(old_roles$y, roles$y)) {
      nf <- attr(updated, "afs_field", exact = TRUE)
      attr(updated, "afs_field") <- AfsField(
        field_id = afs_prop(nf, "field_id"), row = afs_prop(nf, "row"), col = afs_prop(nf, "col"),
        x = afs_prop(nf, "x"), y = afs_prop(nf, "y"), plot_width = afs_prop(nf, "plot_width"),
        plot_length = afs_prop(nf, "plot_length"), coordinate_units = afs_prop(nf, "coordinate_units"),
        orientation = afs_prop(nf, "orientation"), crs = old_crs,
        missing_cells = afs_prop(nf, "missing_cells"), metadata = afs_prop(nf, "metadata")
      )
    }
    attr(updated, "afs_fixed_random_policy") <- list(
      fixed = new_fixed, random = new_random,
      fixed_columns = fixed_cols, random_columns = random_cols
    )
    fixed <- new_fixed; random <- new_random
  } else {
    old_policy <- afs_prop(x, "fixed_random_policy") %||% list(fixed = NULL, random = NULL)
    new_fixed <- fixed %||% old_policy$fixed
    new_random <- random %||% old_policy$random
    fixed_cols <- afs_normalize_model_roles(new_fixed, roles, "fixed")
    random_cols <- afs_normalize_model_roles(new_random, roles, "random")
    if (!is.null(fixed_cols) && !is.null(random_cols) && length(intersect(fixed_cols, random_cols))) {
      afs_abort("AFS_E_DESIGN_INCONSISTENT", "A role cannot be declared both fixed and random after updating the design policy.")
    }
    updated <- AfsDesign(type=afs_prop(x,"type"), plot_id=afs_prop(x,"plot_id"), experimental_unit=afs_prop(x,"experimental_unit"),
                         block=roles$block, replicate=afs_prop(x,"replicate"), treatment=roles$treatment, genotype=roles$genotype,
                         check=roles$check, subplot=afs_prop(x,"subplot"), whole_plot=afs_prop(x,"whole_plot"), roles=roles,
                         randomization=afs_prop(x,"randomization"), fixed_random_policy=list(fixed=new_fixed,random=new_random,fixed_columns=fixed_cols,random_columns=random_cols), metadata=afs_prop(x,"metadata"))
    fixed <- new_fixed; random <- new_random
  }
  structure(list(object=updated, roles=afs_role_table(roles,fixed,random)), class="afs_roles")
}
