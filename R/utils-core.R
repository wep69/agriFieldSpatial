afs_get_data <- function(x) {
  if (inherits(x, "afs_data")) return(x)
  afs_abort("AFS_E_ARGUMENT", "Expected an `afs_data` object.")
}

afs_field <- function(x) {
  if (inherits(x, "afs_data")) return(attr(x, "afs_field", exact = TRUE))
  if (afs_is_s7(x, AfsField)) return(x)
  afs_abort("AFS_E_ARGUMENT", "Expected `afs_data` or `AfsField`.")
}

afs_role_registry <- function(x) {
  if (inherits(x, "afs_data")) return(attr(x, "afs_roles", exact = TRUE) %||% list())
  if (afs_is_s7(x, AfsDesign)) return(afs_prop(x, "roles") %||% list())
  list()
}

`%||%` <- function(x, y) if (is.null(x)) y else x

afs_role_table <- function(roles, fixed = NULL, random = NULL) {
  if (!length(roles)) return(tibble::tibble(role = character(), column = character(), model_role = character()))
  keep <- !vapply(roles, is.null, logical(1))
  roles <- roles[keep]
  nm <- names(roles)
  cols <- unlist(roles, use.names = FALSE)
  model_role <- rep("declared", length(nm))
  if (!is.null(fixed)) model_role[nm %in% fixed | cols %in% fixed] <- "fixed"
  if (!is.null(random)) model_role[nm %in% random | cols %in% random] <- "random"
  tibble::tibble(role = nm, column = as.character(cols), model_role = model_role)
}

afs_extract_support <- function(x, roles) {
  cols <- unique(Filter(Negate(is.null), c(list("plot_id" = attr(x, "afs_plot_id", exact = TRUE)), roles)))
  cols <- intersect(unlist(cols, use.names = FALSE), names(x))
  as.data.frame(x[, cols, drop = FALSE])
}

afs_plan_candidate_registry <- function() {
  data.frame(
    candidate = c("baseline_classical","baseline_mixed","row_column","ar1xar1","spats","geostat_gstat","geostat_geoR","spde_matern","spatial_glmm"),
    feature = c("baseline_classical","mixed_baseline","row_column_model","ar1xar1_profile","spats_pspline","variography_kriging","geostat_likelihood_geoR","spde_matern","spatial_glmm"),
    backend = c("core","baseline-router","rowcol-router","core","SpATS","gstat","geoR","INLA","glmmTMB"),
    stringsAsFactors = FALSE
  )
}


afs_pkg_version <- function() tryCatch(as.character(utils::packageVersion("agriFieldSpatial")), error = function(e) "1.0.0")


afs_unique_colname <- function(data, base) {
  out <- base
  while (out %in% names(data)) out <- paste0(out, "_")
  out
}

afs_normalize_model_roles <- function(decl, roles, arg) {
  if (is.null(decl)) return(NULL)
  if (!is.character(decl) || anyNA(decl) || any(!nzchar(decl))) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("`", arg, "` must contain declared role names or their column names."))
  }
  available_roles <- names(roles)[!vapply(roles, is.null, logical(1))]
  available_cols <- as.character(unlist(roles[available_roles], use.names = FALSE))
  bad <- setdiff(decl, c(available_roles, available_cols))
  if (length(bad)) {
    afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0(
      "Unknown `", arg, "` role/column declaration(s): ", paste(bad, collapse = ", "), "."
    ))
  }
  unname(vapply(decl, function(z) {
    if (z %in% available_roles) as.character(roles[[z]]) else z
  }, character(1)))
}

# Safe field access on backend fit objects.  Several backends (lme4's merMod
# in particular) are S4 objects for which `$` is not defined, so the naive
# `model$fit$logLik` pattern crashes with a raw S4 error on exactly the
# mixed-model routes comparison/bootstrap code must handle.  Return NULL for
# absent fields instead of erroring.
afs_fit_field <- function(fit, name) {
  if (is.null(fit)) return(NULL)
  tryCatch({
    if (isS4(fit)) {
      if (name %in% slotNames(fit)) slot(fit, name) else NULL
    } else if (!is.null(names(fit)) && name %in% names(fit)) {
      fit[[name]]
    } else {
      NULL
    }
  }, error = function(e) NULL)
}

# Canonical (permutation-invariant) ordering of analysis rows by plot
# identity.  Bootstrap realisations and data hashes must depend on which
# plot is which, never on the order rows happened to be supplied in: draws
# are generated in this order and mapped back to the supplied order.
afs_canonical_order <- function(ids) {
  order(as.character(ids), method = "radix")
}
