#' Generate feasible future-design candidates
#'
#' Creates multiple randomized layouts per requested design family and preserves
#' every rejected candidate with its reason. No response is simulated.
#'
#' @param field `AfsField` field geometry/capacity.
#' @param treatments Treatment/genotype labels or count.
#' @param designs Candidate design families.
#' @param constraints Named logistical constraints; commonly `reps`, `blocks`, `checks`, and optional family-specific lists.
#' @param n_candidates Total number of random candidate layouts requested.
#' @param seed Reproducible seed.
#' @param backend `auto`, `native`, or `FielDHub`.
#' @param ... Passed to `afs_simulate_design()`.
#' @return S3 `afs_design_candidates`.
#' @examples
#' f <- AfsField(field_id="f",row=rep(1:8,each=8),col=rep(1:8,8),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
#' afs_design_candidates(f,paste0("G",1:12),designs="rcbd",constraints=list(reps=4),n_candidates=4,seed=701)
#' afs_design_candidates(f,c("N0","N50","N100","N150"),designs=c("rcbd","row_column"),constraints=list(reps=4),n_candidates=6,seed=702)
#' \dontrun{afs_design_candidates(f,paste0("G",1:40),designs=c("alpha_lattice","p_rep"),constraints=list(reps=2),n_candidates=8,backend="FielDHub",seed=703)}
#' @export
afs_design_candidates <- function(field, treatments,
                                  designs = c("rcbd","row_column","alpha_lattice","p_rep"),
                                  constraints = list(), n_candidates = 20,
                                  seed = NULL, backend = "auto", ...) {
  field <- afs_field(field); n_candidates <- afs_assert_positive_integer(n_candidates,"n_candidates")
  designs <- unique(as.character(designs)); allowed<-c("rcbd","row_column","alpha_lattice","augmented","p_rep")
  bad<-setdiff(designs,allowed); if(length(bad)||!length(designs)) afs_abort("AFS_E_DESIGN_INCONSISTENT",paste0("Unsupported candidate design family/families: ",paste(bad,collapse=", "),"."))
  if(!is.list(constraints)) afs_abort("AFS_E_DESIGN_INCONSISTENT","`constraints` must be a named list.")
  if(!is.character(backend)||length(backend)!=1L||is.na(backend)||!backend%in%c("auto","native","FielDHub")) afs_abort("AFS_E_BACKEND_CAPABILITY","`backend` must be auto, native, or FielDHub.")
  seeds<-afs_sim_seed_stream(n_candidates,seed); fam<-designs[rep(seq_along(designs),length.out=n_candidates)]
  out<-list(); rejected<-list(); accepted_meta<-list()
  for(i in seq_len(n_candidates)) {
    di<-fam[[i]]; local <- constraints[[di]] %||% list(); if(!is.list(local)) local<-list()
    reps <- local$reps %||% constraints$reps %||% NULL; blocks <- local$blocks %||% constraints$blocks %||% NULL; checks <- local$checks %||% constraints$checks %||% NULL
    args <- c(list(design=di,treatments=treatments,field=field,blocks=blocks,reps=reps,checks=checks,seed=seeds[[i]],backend=backend),list(...),local[setdiff(names(local),c("reps","blocks","checks"))])
    fit <- tryCatch(do.call(afs_simulate_design,args),error=function(e)e)
    if(inherits(fit,"error")) {
      rejected[[length(rejected)+1L]]<-data.frame(candidate_id=paste0(di,"_",i),design=di,seed=seeds[[i]],reason=conditionMessage(fit),stringsAsFactors=FALSE)
    } else {
      id<-paste0(di,"_",formatC(i,width=3,flag="0")); out[[id]]<-fit; accepted_meta[[length(accepted_meta)+1L]]<-data.frame(candidate_id=id,design=di,seed=seeds[[i]],n_plots=length(afs_prop(fit,"plot_id")),backend=afs_prop(fit,"metadata")$backend%||%backend,stringsAsFactors=FALSE)
    }
  }
  if(!length(out)) afs_abort("AFS_E_DESIGN_CAPACITY","No feasible candidate design was generated under the declared field capacity, backends, and constraints.")
  acc<-tibble::as_tibble(do.call(rbind,accepted_meta)); rej<-if(length(rejected))tibble::as_tibble(do.call(rbind,rejected)) else tibble::tibble(candidate_id=character(),design=character(),seed=integer(),reason=character())
  structure(list(candidates=out,accepted=acc,rejected=rej,field=field,treatments=treatments,constraints=constraints,n_requested=n_candidates,n_accepted=length(out),seed=as.integer(seed%||%260901L),routing_log=tibble::tibble(step="design_candidates",requested=n_candidates,accepted=length(out),rejected=nrow(rej),paired_generation=TRUE)),class="afs_design_candidates")
}
