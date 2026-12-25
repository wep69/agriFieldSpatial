#' Fit two-dimensional P-spline field models with SpATS
#'
#' @param response Response column name.
#' @param genotype Genotype/treatment column handled by SpATS.
#' @param data Canonical `afs_data`.
#' @param design Optional `AfsDesign`.
#' @param genotype_as `"fixed"` or `"random"`.
#' @param row,col Numeric spatial coordinates.
#' @param random,fixed Optional right-hand formulas.
#' @param spatial `"SAP"` or `"PSANOVA"`.
#' @param nseg Number of spline segments; NULL chooses a documented data-driven value.
#' @param degree B-spline degree.
#' @param nest.div Nested-basis divisor.
#' @param control SpATS control list.
#' @param ... Additional `SpATS::SpATS()` arguments.
#' @return S3 `afs_model` wrapping a `SpATS` object.
#' @examples
#' wheat <- read.csv(system.file("extdata", "afs_wheat_grid.csv", package="agriFieldSpatial"))
#' x <- afs_data(wheat,"yield","plot_id",row="row",col="col",block="block",genotype="genotype")
#' d_random <- afs_design(x,"rcbd",block="block",genotype="genotype",random=c("block","genotype"))
#' d_fixed <- afs_design(x,"rcbd",block="block",genotype="genotype",fixed="genotype",random="block")
#' \dontrun{m <- afs_fit_spats("yield","genotype",x,d_random,genotype_as="random",random=~block); afs_effective_dimension(m)}
#' \dontrun{m <- afs_fit_spats("yield","genotype",x,d_fixed,genotype_as="fixed",spatial="PSANOVA",nseg=c(8,12),nest.div=2); afs_spatial_trend(m)}
#' \dontrun{afs_fit_spats("yield","genotype",x,d_fixed,genotype_as="fixed",fixed=~block,spatial="SAP")}
#' @export
afs_fit_spats <- function(response, genotype, data, design = NULL,
                          genotype_as = c("fixed","random"), row = "row", col = "col",
                          random = NULL, fixed = NULL, spatial = c("SAP","PSANOVA"),
                          nseg = NULL, degree = 3, nest.div = 2, control = list(), ...) {
  dat <- afs_get_data(data); afs_assert_design_matches(dat,design)
  if (!requireNamespace("SpATS",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`afs_fit_spats()` requires optional package `SpATS`.")
  response <- afs_col(dat,response,"response",TRUE); genotype <- afs_col(dat,genotype,"genotype",TRUE)
  row <- afs_col(dat,row %||% afs_role_registry(dat)$row,"row",TRUE); col <- afs_col(dat,col %||% afs_role_registry(dat)$col,"col",TRUE)
  genotype_as <- afs_match(genotype_as,c("fixed","random"),"genotype_as"); spatial <- afs_match(spatial,c("SAP","PSANOVA"),"spatial")
  if (!is.null(design)) {
    pol <- afs_prop(design,"fixed_random_policy") %||% list()
    if (genotype %in% (pol$random_columns %||% character()) && genotype_as == "fixed") afs_abort("AFS_E_DESIGN_INCONSISTENT","Genotype is declared random in `AfsDesign` but `genotype_as='fixed'` was requested.")
    if (genotype %in% (pol$fixed_columns %||% character()) && genotype_as == "random") afs_abort("AFS_E_DESIGN_INCONSISTENT","Genotype is declared fixed in `AfsDesign` but `genotype_as='random'` was requested.")
  }
  if (!is.numeric(dat[[row]]) || !is.numeric(dat[[col]]) || any(!is.finite(dat[[row]])) || any(!is.finite(dat[[col]]))) afs_abort("AFS_E_COORDINATE_INVALID","SpATS requires finite numeric spatial coordinates.")
  dd <- as.data.frame(dat); dd[[genotype]] <- factor(dd[[genotype]])
  nr <- length(unique(dd[[row]])); nc <- length(unique(dd[[col]]))
  if (nr < 4L || nc < 4L) afs_abort("AFS_E_DESIGN_INCONSISTENT", "SpATS release 0.5.0 requires at least four distinct coordinates in each field direction.")
  if (is.null(nseg)) nseg <- c(max(3L,min(20L,nc-1L)),max(3L,min(20L,nr-1L)))
  if (!is.numeric(nseg) || !(length(nseg) %in% c(1L,2L)) || any(!is.finite(nseg)) || any(nseg < 3)) afs_abort("AFS_E_ARGUMENT","`nseg` must contain one or two finite values >= 3.")
  nseg <- rep(as.integer(nseg),length.out=2L)
  if (!is.numeric(degree)|| !(length(degree) %in% c(1L,2L))||any(degree<1)||any(!is.finite(degree))) afs_abort("AFS_E_ARGUMENT","`degree` must contain one or two positive finite values.")
  degree <- rep(as.integer(degree),length.out=2L)
  if (!is.numeric(nest.div)|| !(length(nest.div) %in% c(1L,2L))||any(nest.div<1)||any(!is.finite(nest.div))) afs_abort("AFS_E_ARGUMENT","`nest.div` must contain one or two finite values >= 1.")
  nest.div <- rep(as.numeric(nest.div),length.out=2L)
  if (any(nseg/nest.div < 2)) afs_abort("AFS_E_ARGUMENT","`nest.div` is too large for the selected `nseg` basis.")
  if (!is.null(fixed) && !inherits(fixed,"formula")) fixed <- afs_as_formula(fixed,"fixed")
  if (!is.null(random) && !inherits(random,"formula")) random <- afs_as_formula(random,"random")
  # Preserve all declared design terms in addition to the dedicated genotype term.
  if (!is.null(design)) {
    pol <- afs_prop(design,"fixed_random_policy") %||% list()
    fixed <- afs_rhs_formula_add(fixed, setdiff(pol$fixed_columns %||% character(), genotype))
    random <- afs_rhs_formula_add(random, setdiff(pol$random_columns %||% character(), genotype))
    if (!is.null(fixed) && !is.null(random)) {
      ov <- intersect(attr(stats::terms(fixed),"term.labels"), attr(stats::terms(random),"term.labels"))
      if (length(ov)) afs_abort("AFS_E_DESIGN_INCONSISTENT", paste0("SpATS fixed and random formulas overlap for: ", paste(ov,collapse=", "), "."))
    }
  }
  # SpATS requires every `random` variable to be a factor, and design
  # fixed/random terms are grouping factors by declaration: canonical data
  # may store them numeric (e.g. block = 1..6), which SpATS rejects with
  # "All variables indicated in argument 'random' should be factors".
  # Convert declared grouping columns (and any random-formula variable) to
  # factor in the fitting copy; genuine numeric fixed covariates supplied
  # only through `fixed` are left numeric.
  factor_cols <- character()
  if (!is.null(design)) {
    pol2 <- afs_prop(design,"fixed_random_policy") %||% list()
    factor_cols <- c(factor_cols, pol2$fixed_columns %||% character(),
                     pol2$random_columns %||% character())
  }
  if (!is.null(random)) factor_cols <- c(factor_cols, all.vars(random))
  for (fc in intersect(unique(factor_cols), names(dd))) {
    if (!is.factor(dd[[fc]])) dd[[fc]] <- factor(dd[[fc]])
  }
  spatial_formula <- if (spatial=="SAP") {
    stats::as.formula(paste0("~ SAP(",col,", ",row,", nseg=c(",paste(nseg,collapse=","),"), degree=c(",paste(degree,collapse=","),"), pord=2, nest.div=c(",paste(nest.div,collapse=","),"))"), env=asNamespace("SpATS"))
  } else {
    stats::as.formula(paste0("~ PSANOVA(",col,", ",row,", nseg=c(",paste(nseg,collapse=","),"), degree=c(",paste(degree,collapse=","),"), pord=2, nest.div=c(",paste(nest.div,collapse=","),"))"), env=asNamespace("SpATS"))
  }
  ctrl <- tryCatch(do.call(SpATS::controlSpATS,control),error=function(e) afs_abort("AFS_E_ARGUMENT",paste0("Invalid SpATS control settings: ",conditionMessage(e))))
  fit <- tryCatch(SpATS::SpATS(response=response,genotype=genotype,genotype.as.random=genotype_as=="random",spatial=spatial_formula,fixed=fixed,random=random,data=dd,control=ctrl,...),
                  error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("SpATS fit failed: ",conditionMessage(e))))
  ff <- stats::as.formula(paste(response,"~",if(is.null(fixed))"1" else paste(deparse(fixed[[2L]]),collapse="")))
  out <- afs_model_bundle(fit,dat,design,ff,"SpATS",role="spats",REML=TRUE,
                          routing_log=tibble::tibble(step="fit_spats",selected_engine="SpATS",spatial=spatial,genotype_as=genotype_as),
                          backend_diagnostics=list(spatial=spatial,nseg=nseg,degree=degree,nest.div=nest.div,nobs=fit$nobs,deviance=fit$deviance))
  out$spatial_structure <- paste0("spats_",tolower(spatial)); out$genotype <- genotype; out$genotype_as <- genotype_as
  out$analysis_rows <- which(is.finite(dd[[response]]) & is.finite(dd[[row]]) & is.finite(dd[[col]]))
  # Warn if treatment/genotype layout is nearly aliased with row or column incidence.
  if (length(unique(dd[[genotype]])) > 1L) {
    tabr <- table(dd[[genotype]],dd[[row]]); tabc <- table(dd[[genotype]],dd[[col]])
    if (any(rowSums(tabr>0)<=1L) || any(rowSums(tabc>0)<=1L)) afs_warn("AFS_W_SPATIAL_CONFOUNDING","Some genotype levels occupy only one row or column support; inspect spatial/genotype confounding before interpretation.")
  }
  out
}
