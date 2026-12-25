#' Construct a separable AR1 x AR1 model specification
#'
#' @param row,col Row and column fields.
#' @param rho_row,rho_col Optional fixed or starting correlations.
#' @param estimate Which correlation parameters are estimated.
#' @param nugget Include independent residual/nugget variance.
#' @param backend Preferred backend.
#' @return S7 `AfsModelSpec`.
#' @examples
#' afs_ar1xar1()
#' afs_ar1xar1(rho_col=.35, estimate="row")
#' afs_ar1xar1(backend="asreml")
#' @export
afs_ar1xar1 <- function(row = "row", col = "col", rho_row = NULL, rho_col = NULL,
                         estimate = c("both","row","col","none"), nugget = TRUE,
                         backend = c("auto","native_profile","sommer_profile","INLA","asreml")) {
  estimate <- afs_match(estimate,c("both","row","col","none"),"estimate")
  backend <- afs_match(backend,c("auto","native_profile","sommer_profile","INLA","asreml"),"backend")
  afs_assert_flag(nugget,"nugget")
  for (z in list(rho_row=rho_row,rho_col=rho_col)) if (!is.null(z) && (!is.numeric(z)||length(z)!=1L||!is.finite(z)||abs(z)>=1)) afs_abort("AFS_E_ARGUMENT","Fixed/starting AR1 correlations must satisfy abs(rho) < 1.")
  if (estimate == "none" && (is.null(rho_row) || is.null(rho_col))) afs_abort("AFS_E_ARGUMENT","`estimate = 'none'` requires both `rho_row` and `rho_col`.")
  if (estimate == "row" && is.null(rho_col)) afs_abort("AFS_E_ARGUMENT","`estimate = 'row'` requires fixed `rho_col`.")
  if (estimate == "col" && is.null(rho_row)) afs_abort("AFS_E_ARGUMENT","`estimate = 'col'` requires fixed `rho_row`.")
  AfsModelSpec(
    model_id="ar1xar1", family="gaussian", fixed=NULL, random=NULL,
    residual_structure=list(type="AR1xAR1",row=row,col=col,rho_row=rho_row,rho_col=rho_col,estimate=estimate,nugget=nugget),
    spatial_structure="separable_lattice", genotype_role=NULL, backend=backend,
    estimation="REML", control=list(), validation_tier=if (backend %in% c("auto","native_profile")) "tier1-reference" else "tier2",
    metadata=list(generated_by="afs_ar1xar1",generated_version=afs_pkg_version(),parameter_bounds=c(-1,1),
                  estimation_rho_clamp=0.999,optimizer="BFGS multistart with tanh clamp and excursion penalty")
  )
}
