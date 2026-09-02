#' Generate a candidate experimental design without inventing responses
#'
#' @param design Design family.
#' @param treatments Treatment/genotype labels or a positive count.
#' @param field Optional `AfsField` defining capacity/geometry.
#' @param blocks,reps Optional design counts.
#' @param checks Optional repeated check labels.
#' @param seed Randomization seed.
#' @param backend `auto`, `FielDHub`, or `native`.
#' @param ... Backend-specific design controls.
#' @return S7 `AfsDesign` linked to candidate field metadata; no response is generated.
#' @examples
#' afs_simulate_design("rcbd", treatments=c("N0","N50","N100","N150"), reps=4, seed=501)
#' f <- AfsField(field_id="future",row=rep(1:6,each=8),col=rep(1:8,6),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
#' afs_simulate_design("rcbd", treatments=paste0("G",1:8), field=f, reps=4, seed=502)
#' \dontrun{afs_simulate_design("alpha_lattice", treatments=paste0("G",1:120), reps=2, backend="FielDHub", seed=503)}
#' @export
afs_simulate_design <- function(design = c("rcbd","row_column","alpha_lattice","augmented","p_rep"),
                                treatments, field = NULL, blocks = NULL, reps = NULL,
                                checks = NULL, seed = NULL,
                                backend = c("auto","FielDHub","native"), ...) {
  design <- afs_match(design,c("rcbd","row_column","alpha_lattice","augmented","p_rep"),"design")
  backend <- afs_match(backend,c("auto","FielDHub","native"),"backend")
  if (length(treatments)==1L && is.numeric(treatments)) {
    nt <- as.integer(treatments); if(is.na(nt)||nt<2L) afs_abort("AFS_E_DESIGN_INCONSISTENT","Numeric `treatments` must be an integer >= 2."); treatments <- paste0("T",seq_len(nt))
  }
  treatments <- as.character(treatments); if(length(treatments)<2L||anyNA(treatments)||any(!nzchar(treatments))||anyDuplicated(treatments)) afs_abort("AFS_E_DESIGN_INCONSISTENT","`treatments` must contain at least two unique non-missing labels.")
  reps <- reps %||% blocks %||% if(design=="rcbd") 3L else 2L; reps <- afs_assert_positive_integer(reps,"reps")
  blocks <- blocks %||% reps
  if(!is.numeric(blocks)||length(blocks)!=1L||is.na(blocks)||blocks<1||blocks!=as.integer(blocks)) afs_abort("AFS_E_DESIGN_INCONSISTENT","`blocks` must be NULL or a positive integer.")
  blocks <- as.integer(blocks)
  auto_backend <- identical(backend,"auto")
  if(auto_backend) backend <- if(design %in% c("rcbd","row_column")) "native" else if(requireNamespace("FielDHub",quietly=TRUE)) "FielDHub" else "native"
  if(backend=="native" && !design %in% c("rcbd","row_column")) afs_abort("AFS_E_BACKEND_MISSING",paste0("Design `",design,"` requires the optional FielDHub generator in release 1.0.0; native generation is intentionally limited to RCBD and simple row-column candidates."))
  if(backend=="FielDHub" && !requireNamespace("FielDHub",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","Backend `FielDHub` is not installed.")
  seed0 <- as.integer(seed %||% 260901L)

  if(backend=="FielDHub") {
    fn <- switch(design,rcbd="RCBD",row_column="row_column",alpha_lattice="alpha_lattice",augmented="RCBD_augmented",p_rep="partially_replicated")
    f <- getExportedValue("FielDHub",fn); dots <- list(...)
    # Keep FielDHub-native design parameters explicit. Only arguments whose
    # meaning maps one-to-one from the package-level contract are generated.
    if(design=="rcbd") {
      default_args <- list(t=length(treatments),reps=reps,seed=seed0)
    } else if(design=="row_column") {
      nrows <- dots$nrows %||% if(!is.null(field) && !is.null(afs_prop(afs_field(field),"row"))) length(unique(afs_prop(afs_field(field),"row"))) else NULL
      if(is.null(nrows)) afs_abort("AFS_E_DESIGN_INCONSISTENT","FielDHub row-column generation requires explicit `nrows` or a field with row geometry.")
      default_args <- list(t=length(treatments),nrows=as.integer(nrows),r=reps,seed=seed0); dots$nrows <- NULL
    } else if(design=="alpha_lattice") {
      k <- dots$k
      if(is.null(k)) afs_abort("AFS_E_DESIGN_INCONSISTENT","FielDHub alpha-lattice generation requires explicit incomplete-block size `k`.")
      default_args <- list(t=length(treatments),k=as.integer(k),r=reps,seed=seed0); dots$k <- NULL
    } else if(design=="augmented") {
      if(is.null(checks)||!length(checks)) afs_abort("AFS_E_DESIGN_INCONSISTENT","FielDHub augmented RCBD generation requires explicit `checks` labels/count.")
      default_args <- list(lines=length(treatments),checks=length(checks),b=blocks,seed=seed0)
    } else {
      req <- c("nrows","ncols","repGens","repUnits")
      if(!all(req%in%names(dots))) afs_abort("AFS_E_DESIGN_INCONSISTENT","FielDHub p-rep generation requires explicit `nrows`, `ncols`, `repGens`, and `repUnits` in `...`.")
      default_args <- list(nrows=dots$nrows,ncols=dots$ncols,repGens=dots$repGens,repUnits=dots$repUnits,seed=seed0)
      dots[req] <- NULL
    }
    ans <- tryCatch(do.call(f,c(default_args,dots)),error=function(e) afs_abort("AFS_E_BACKEND_CAPABILITY",paste0("FielDHub candidate generation failed: ",conditionMessage(e))))
    fb <- ans$fieldBook %||% ans$fieldbook %||% ans$book
    if(is.null(fb)||!is.data.frame(fb)) afs_abort("AFS_E_BACKEND_CAPABILITY","FielDHub did not return a recognizable fieldBook data frame.")
    pid <- if("plots"%in%names(fb)) as.character(fb$plots) else if("plot"%in%names(fb)) as.character(fb$plot) else if("PLOT"%in%names(fb)) as.character(fb$PLOT) else paste0("P",seq_len(nrow(fb)))
    trcol <- intersect(c("treatments","treatment","trt","ENTRY","TREATMENT"),names(fb)); if(!length(trcol)) afs_abort("AFS_E_BACKEND_CAPABILITY","FielDHub fieldBook does not expose a recognizable treatment column.")
    bcol <- intersect(c("blocks","block","BLOCK","REPLICATION"),names(fb)); rrcol <- intersect(c("rows","row","ROW"),names(fb)); cccol <- intersect(c("columns","column","col","COL"),names(fb))
    support <- data.frame(plot_id=pid,treatment=as.character(fb[[trcol[[1L]]]]),block=if(length(bcol)) fb[[bcol[[1L]]]] else 1,row=if(length(rrcol)) fb[[rrcol[[1L]]]] else seq_len(nrow(fb)),col=if(length(cccol)) fb[[cccol[[1L]]]] else 1,stringsAsFactors=FALSE)
    if(length(treatments)==length(unique(support$treatment))) {
      lev<-unique(support$treatment); map<-setNames(treatments,lev); support$treatment<-unname(map[support$treatment])
    }
    ffield <- AfsField(field_id=paste0("future-",substr(afs_hash(support[,c("row","col")]),1,10)),row=as.numeric(support$row),col=as.numeric(support$col),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=afs_empty_df(),metadata=list(plot_id=pid,grid=data.frame(plot_id=pid,row=support$row,col=support$col,x=NA_real_,y=NA_real_),backend_object=ans))
  } else {
    if(design=="rcbd") {
      nplot <- length(treatments)*reps; B <- rep(seq_len(reps),each=length(treatments)); tr <- unlist(lapply(seq_len(reps),function(b) afs_with_seed(seed0+b, sample(treatments,length(treatments),replace=FALSE))),use.names=FALSE)
    } else {
      nplot <- length(treatments)*reps; B <- rep(seq_len(reps),length.out=nplot); tr <- afs_with_seed(seed0,sample(rep(treatments,reps),nplot,replace=FALSE))
    }
    if(!is.null(field)) {
      ffield <- afs_field(field); fg <- afs_field_grid(ffield); capacity <- nrow(fg)
      if(nplot>capacity) afs_abort("AFS_E_DESIGN_CAPACITY",paste0("Requested design requires ",nplot," plots but the declared field contains ",capacity," candidate cells."))
      fg <- fg[seq_len(nplot),,drop=FALSE]
    } else {
      nc <- ceiling(sqrt(nplot)); nr <- ceiling(nplot/nc); rr <- rep(seq_len(nr),each=nc)[seq_len(nplot)]; cc <- rep(seq_len(nc),nr)[seq_len(nplot)]
      fg <- data.frame(plot_id=paste0("P",seq_len(nplot)),row=rr,col=cc,x=NA_real_,y=NA_real_,stringsAsFactors=FALSE)
      ffield <- AfsField(field_id=paste0("future-",substr(afs_hash(fg[,c("row","col")]),1,10)),row=as.numeric(rr),col=as.numeric(cc),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=afs_empty_df(),metadata=list(plot_id=fg$plot_id,grid=fg))
    }
    support <- data.frame(plot_id=as.character(fg$plot_id),treatment=as.character(tr),block=B,row=as.numeric(fg$row),col=as.numeric(fg$col),stringsAsFactors=FALSE)
  }
  if(anyDuplicated(support$plot_id)||anyDuplicated(paste(support$row,support$col,sep="::"))) afs_abort("AFS_E_DESIGN_INCONSISTENT","Generated candidate has duplicated plot IDs or field cells.")
  roles <- list(experimental_unit="plot_id",block="block",replicate=NULL,treatment="treatment",genotype=NULL,check=NULL,row="row",col="col",x=NULL,y=NULL,response=NULL)
  policy <- list(fixed="treatment",random="block",fixed_columns="treatment",random_columns="block")
  incidence <- table(support$block,support$treatment)
  AfsDesign(type=design,plot_id=as.character(support$plot_id),experimental_unit="plot_id",block="block",replicate=NULL,treatment="treatment",genotype=NULL,check=if(length(checks)) "treatment" else NULL,subplot=NULL,whole_plot=NULL,roles=roles,randomization=list(type=design,seed=seed0,backend=backend),fixed_random_policy=policy,metadata=list(data_hash=afs_hash(support),n_plots=nrow(support),incidence=incidence,support_data=support,field=ffield,checks=checks,backend=backend,seed=seed0,routing_log=tibble::tibble(step="simulate_design",design=design,backend=backend,seed=seed0)))
}
