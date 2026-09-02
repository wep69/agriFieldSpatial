#' Validate trial, field, design, or analysis-plan semantics
#'
#' @param x An `afs_data`, `AfsField`, `AfsDesign`, or `AfsSpatialPlan` object.
#' @param design Optional `AfsDesign` when `x` is trial data.
#' @param checks Validation checks to run.
#' @param level `"basic"` or `"full"`.
#' @param strict If `TRUE`, any FAIL becomes an error after the audit table is assembled.
#' @return An S3 `afs_validation` object; input data are never modified.
#' @examples
#' d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(LETTERS[1:4],2),y=1:8)
#' x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
#' des <- afs_design(x,"rcbd",block="block",treatment="trt")
#' afs_validate(x,des)
#' \dontrun{afs_validate(x,des,checks="unknown")}
#' afs_validate(des)
#' @export

afs_validate <- function(x, design = NULL, checks = c("identity","geometry","design",
                         "estimability","support","missingness","spacing","confounding"),
                         level = c("basic","full"), strict = FALSE) {
  level <- afs_match(level,c("basic","full"),"level"); afs_assert_flag(strict,"strict")
  allowed <- c("identity","geometry","design","estimability","support","missingness","spacing","confounding")
  bad <- setdiff(checks,allowed); if (length(bad)) afs_abort("AFS_E_ARGUMENT",paste0("Unknown validation checks: ",paste(bad,collapse=", "),"."))
  rows <- list(); add <- function(check,status,code,message,details=NA_character_) {
    rows[[length(rows)+1L]] <<- data.frame(check=check,status=status,code=code,message=message,details=details,stringsAsFactors=FALSE)
  }
  dat <- NULL; field <- NULL; des <- design
  if (inherits(x,"afs_data")) { dat <- x; field <- attr(x,"afs_field",exact=TRUE) }
  else if (afs_is_s7(x,AfsField)) field <- x
  else if (afs_is_s7(x,AfsDesign)) des <- x
  else if (afs_is_s7(x,AfsSpatialPlan)) {
    add("plan","PASS","AFS_OK_PLAN","The spatial plan is structurally valid and frozen.",afs_prop(x,"metadata")$plan_hash %||% NA_character_)
  } else afs_abort("AFS_E_ARGUMENT","Unsupported object type for `afs_validate()`.")
  if (!is.null(des) && !afs_is_s7(des,AfsDesign)) afs_abort("AFS_E_ARGUMENT","`design` must be an `AfsDesign` object.")

  if ("identity" %in% checks && !is.null(dat)) {
    pid <- dat[[attr(dat,"afs_plot_id",exact=TRUE)]]
    if (anyDuplicated(pid)) add("identity","FAIL","AFS_E_DUPLICATE_PLOT_ID","Duplicated experimental-unit IDs were found.") else add("identity","PASS","AFS_OK_IDENTITY","Experimental-unit IDs are unique.")
  }
  if ("geometry" %in% checks && !is.null(field)) {
    rr <- afs_prop(field,"row"); cc <- afs_prop(field,"col"); xx <- afs_prop(field,"x"); yy <- afs_prop(field,"y")
    if ((is.null(rr)||is.null(cc)) && (is.null(xx)||is.null(yy))) add("geometry","FAIL","AFS_E_COORDINATE_INVALID","No complete field coordinate system is available.")
    else add("geometry","PASS","AFS_OK_GEOMETRY","Field coordinates define a usable layout.")
  }
  if ("design" %in% checks) {
    if (is.null(des)) add("design","WARN","AFS_E_DESIGN_UNDEFINED","No `AfsDesign` was supplied; design-aware checks are limited.")
    else add("design","PASS","AFS_OK_DESIGN",paste0("Design semantics are available as `",afs_prop(des,"type"),"`."))
  }
  support <- if (!is.null(dat)) dat else if (!is.null(des)) afs_prop(des,"metadata")$support_data else NULL
  roles <- if (!is.null(des)) afs_prop(des,"roles") else if (!is.null(dat)) attr(dat,"afs_roles",exact=TRUE) else list()
  target <- roles$treatment %||% roles$genotype
  if ("support" %in% checks && !is.null(support) && !is.null(target) && target %in% names(support)) {
    tt <- table(support[[target]],useNA="ifany"); if (any(tt==0L)) add("support","FAIL","AFS_E_DESIGN_INCONSISTENT","At least one declared treatment/genotype has no observations.")
    else add("support","PASS","AFS_OK_SUPPORT",paste0(length(tt)," treatment/genotype levels have observed support."),paste(tt,collapse=","))
  }
  if ("missingness" %in% checks && !is.null(dat)) {
    resp <- attr(dat,"afs_response",exact=TRUE); p <- mean(is.na(dat[[resp]]))
    status <- if (p==0) "PASS" else "WARN"; code <- if (p==0) "AFS_OK_MISSINGNESS" else "AFS_W_MISSING_RESPONSE"
    add("missingness",status,code,sprintf("Observed response missingness is %.1f%%.",100*p),sprintf("%d/%d",sum(is.na(dat[[resp]])),nrow(dat)))
  }
  if ("spacing" %in% checks && !is.null(field)) {
    rr <- afs_prop(field,"row"); cc <- afs_prop(field,"col")
    if (!is.null(rr) && !is.null(cc)) {
      ur <- sort(unique(rr[!is.na(rr)])); uc <- sort(unique(cc[!is.na(cc)])); dr <- diff(ur); dc <- diff(uc)
      regular <- (length(dr)<2 || length(unique(signif(dr,12)))==1L) && (length(dc)<2 || length(unique(signif(dc,12)))==1L)
      add("spacing",if (regular) "PASS" else "WARN",if (regular) "AFS_OK_SPACING" else "AFS_W_IRREGULAR_GRID",if (regular) "Row/column spacing is regular in index space." else "Row/column spacing is irregular; later lattice models require care.")
    } else add("spacing","PASS","AFS_OK_SPACING","Metric coordinates are available; regular lattice spacing is not required.")
  }
  if ("estimability" %in% checks && !is.null(support) && !is.null(target) && target %in% names(support)) {
    if (length(unique(support[[target]][!is.na(support[[target]])])) < 2L) {
      add("estimability","FAIL","AFS_E_DESIGN_INCONSISTENT","The target factor has fewer than two observed levels.")
    } else {
      mm_data <- data.frame(.target=factor(support[[target]]))
      block_name <- roles$block
      if (!is.null(block_name) && block_name %in% names(support)) mm_data$.block <- factor(support[[block_name]])
      keep <- stats::complete.cases(mm_data)
      mm_data <- droplevels(mm_data[keep,,drop=FALSE])
      if (!nrow(mm_data) || nlevels(mm_data$.target) < 2L) {
        add("estimability","FAIL","AFS_E_DESIGN_INCONSISTENT","Too few complete block/target observations remain for a foundational estimability screen.")
      } else {
        form <- if (".block" %in% names(mm_data)) stats::as.formula("~ .block + .target") else stats::as.formula("~ .target")
        mm <- stats::model.matrix(form, data=mm_data)
        q <- qr(mm); rank <- q$rank; pcols <- ncol(mm)
        if (rank < pcols) {
        aliased <- colnames(mm)[q$pivot[seq.int(rank + 1L, pcols)]]
        add("estimability","FAIL","AFS_E_DESIGN_INCONSISTENT",
            "The foundational block-plus-target design matrix is rank deficient.",
            paste0("rank=",rank,"/",pcols,"; aliased=",paste(aliased,collapse=",")))
        } else {
          add("estimability","PASS","AFS_OK_ESTIMABILITY",
              "The foundational block-plus-target design matrix has full column rank.",
              paste0("rank=",rank,"/",pcols))
        }
      }
    }
  }
  if ("confounding" %in% checks && !is.null(support) && !is.null(target)) {
    rowc <- roles$row; colc <- roles$col; conf <- character()
    if (!is.null(rowc) && all(c(rowc,target) %in% names(support))) {
      tab <- table(support[[rowc]],support[[target]]); if (nrow(tab)>1 && all(rowSums(tab>0)<=1)) conf <- c(conf,"row")
    }
    if (!is.null(colc) && all(c(colc,target) %in% names(support))) {
      tab <- table(support[[colc]],support[[target]]); if (nrow(tab)>1 && all(rowSums(tab>0)<=1)) conf <- c(conf,"column")
    }
    if (length(conf)) add("confounding","WARN","AFS_W_SPATIAL_CONFOUNDING",paste0("Treatment/genotype placement is strongly aligned with field ",paste(conf,collapse=" and ")," direction(s); spatial and treatment effects may be difficult to separate."))
    else add("confounding","PASS","AFS_OK_CONFOUNDING","No complete row/column alignment with the declared target was detected by the foundational screen.")
  }
  out <- if (length(rows)) do.call(rbind,rows) else data.frame(check=character(),status=character(),code=character(),message=character(),details=character())
  structure(list(results=tibble::as_tibble(out), level=level, strict=strict,
                 summary=table(factor(out$status,levels=c("PASS","WARN","FAIL")))),class="afs_validation") -> ans
  if (strict && any(out$status=="FAIL")) afs_abort("AFS_E_VALIDATION",paste0("Validation failed: ",paste(out$code[out$status=="FAIL"],collapse=", "),"."), validation=ans)
  ans
}
