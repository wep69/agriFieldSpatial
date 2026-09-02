# Internal operating-characteristic analysis for one simulated experiment ------

afs_power_native_analysis <- function(sim_data, design, target, effect, alpha, truth_state) {
  roles <- afs_prop(design,"roles") %||% list(); y <- ".afs_response"
  if (!y %in% names(sim_data)) afs_abort("AFS_E_POWER_TARGET","Simulation output lacks `.afs_response`.")
  term <- roles$treatment %||% roles$genotype
  if (is.null(term) || !term %in% names(sim_data)) afs_abort("AFS_E_POWER_TARGET","The design must declare a treatment or genotype role for native operating-characteristic evaluation.")
  b <- roles$block
  rhs <- paste0("factor(`",term,"`)")
  if (!is.null(b) && b %in% names(sim_data)) rhs <- paste0("factor(`",b,"`) + ",rhs)
  f <- stats::as.formula(paste0(y," ~ ",rhs))
  fit <- stats::lm(f,data=sim_data)
  pred <- stats::fitted(fit); res <- stats::residuals(fit); sigma <- summary(fit)$sigma
  out <- list(success=TRUE,estimate=NA_real_,se=NA_real_,reject=NA,coverage=NA_real_,rmse=sqrt(mean((pred-sim_data$.afs_truth_mean)^2,na.rm=TRUE)),bias=mean(pred-sim_data$.afs_truth_mean,na.rm=TRUE),pev=NA_real_,sed=NA_real_,rank_accuracy=NA_real_)
  if(target=="test") {
    aa <- stats::anova(fit); rn <- rownames(aa); hit <- grep(paste0("factor\\(`",term,"`\\)"),rn)
    if(!length(hit)) hit <- grep("factor",rn)
    pv <- if(length(hit)) aa$`Pr(>F)`[hit[[length(hit)]]] else NA_real_
    out$p_value <- pv; out$reject <- is.finite(pv) && pv < alpha
    # Pairwise effect estimate when two explicit labels are provided.
    if(is.character(effect) && length(effect)==2L) {
      lev <- effect; means <- tapply(sim_data[[y]],sim_data[[term]],mean,na.rm=TRUE)
      if(all(lev%in%names(means))) out$estimate <- unname(means[[lev[[2L]]]]-means[[lev[[1L]]]])
    }
  } else if(target=="selection") {
    k <- if(is.list(effect)) as.integer(effect$top_k %||% 1L) else if(is.numeric(effect)&&length(effect)==1L) as.integer(effect) else 1L
    k <- max(1L,min(k,length(unique(sim_data[[term]]))))
    est <- tapply(sim_data[[y]],as.character(sim_data[[term]]),mean,na.rm=TRUE)
    tru <- NULL
    if(!is.null(truth_state$genotype_effects)) tru <- truth_state$genotype_effects
    if(is.null(tru) && !is.null(truth_state$treatment_effects)) tru <- truth_state$treatment_effects
    if(is.null(tru) && !is.null(truth_state$user$genotype_effects)) tru <- truth_state$user$genotype_effects
    if(is.null(tru) && !is.null(truth_state$user$treatment_effects)) tru <- truth_state$user$treatment_effects
    if(is.null(tru) || is.null(names(tru))) afs_abort("AFS_E_POWER_TARGET","Selection operating characteristics require named treatment/genotype truth effects.")
    common <- intersect(names(est),names(tru)); if(length(common)<k) afs_abort("AFS_E_POWER_TARGET","Selection truth and estimated labels do not contain enough common entries.")
    top_e <- names(sort(est[common],decreasing=TRUE))[seq_len(k)]; top_t <- names(sort(tru[common],decreasing=TRUE))[seq_len(k)]
    out$rank_accuracy <- length(intersect(top_e,top_t))/k; out$selection_accuracy <- out$rank_accuracy; out$estimated_top <- top_e; out$true_top <- top_t
  } else {
    # Prediction target: assess population-mean prediction of the known latent mean.
    out$coverage <- mean(sim_data$.afs_truth_mean >= pred - stats::qnorm(.975)*sigma & sim_data$.afs_truth_mean <= pred + stats::qnorm(.975)*sigma,na.rm=TRUE)
  }
  out
}

afs_power_one <- function(design, truth_state, analysis, effect, alpha, target, seed) {
  sim <- afs_simulate(design=design,truth=truth_state$user %||% truth_state,spatial=truth_state$spatial %||% NULL,genetic=truth_state$genetic %||% NULL,response=truth_state$response %||% list(family="gaussian"),n=1,seed=seed,backend="auto",return_truth=TRUE)
  dat <- sim$draws[[1L]]
  if(is.function(analysis)) {
    ans <- analysis(dat,design=design,truth=truth_state,effect=effect,alpha=alpha,target=target)
    if(!is.list(ans)) afs_abort("AFS_E_POWER_TARGET","A custom `analysis` function must return a named list of operating-characteristic values.")
    ans$success <- ans$success %||% TRUE
  } else {
    if(!is.character(analysis)||length(analysis)!=1L||!analysis%in%c("recommended","classical")) afs_abort("AFS_E_POWER_TARGET","`analysis` must be `recommended`, `classical`, or a user function.")
    ans <- afs_power_native_analysis(dat,design,target,effect,alpha,truth_state)
  }
  ans$seed <- seed; ans$simulation_hash <- sim$simulation_hash; ans
}

#' Estimate design-aware spatial operating characteristics
#'
#' Simulates responses under explicit truth and applies the same declared
#' analysis rule to every replicate. Failures remain in the denominator and
#' Monte Carlo uncertainty is reported for proportion metrics.
#'
#' @param design `AfsDesign` candidate.
#' @param truth Explicit simulation truth or a distribution/list of truth states.
#' @param analysis `recommended`, `classical`, or a user analysis function.
#' @param effect Explicit test/selection target.
#' @param n_sim Number of simulated experiments.
#' @param alpha Type-I error threshold.
#' @param target `test`, `selection`, or `prediction`.
#' @param seed Reproducible seed.
#' @param parallel Use optional reproducible `future.apply` execution.
#' @param ... Reserved controls.
#' @return S3 `afs_power` with replicate ledger, operating characteristics, failures, and Monte Carlo SE.
#' @examples
#' d <- afs_simulate_design("rcbd",c("A","B","C","D"),reps=4,seed=601)
#' tr <- list(intercept=10,treatment_effects=c(A=0,B=.3,C=.6,D=.9),response=list(family="gaussian",sd=1))
#' afs_power(d,tr,effect=c("A","D"),n_sim=50,target="test",seed=602)
#' g <- list(intercept=5,treatment_effects=c(A=0,B=.2,C=.5,D=1),response=list(family="gaussian",sd=1))
#' afs_power(d,g,effect=list(top_k=2),n_sim=50,target="selection",seed=603)
#' afs_power(d,tr,n_sim=40,target="prediction",seed=604)
#' @export
afs_power <- function(design, truth, analysis = "recommended", effect = NULL,
                      n_sim = 1000, alpha = 0.05,
                      target = c("test","selection","prediction"),
                      seed = NULL, parallel = FALSE, ...) {
  if(!afs_is_s7(design,AfsDesign)) afs_abort("AFS_E_DESIGN_UNDEFINED","`design` must be an `AfsDesign`.")
  n_sim <- afs_assert_positive_integer(n_sim,"n_sim"); target <- afs_match(target,c("test","selection","prediction"),"target"); afs_assert_flag(parallel,"parallel")
  if(!is.numeric(alpha)||length(alpha)!=1L||!is.finite(alpha)||alpha<=0||alpha>=1) afs_abort("AFS_E_POWER_TARGET","`alpha` must be in (0,1).")
  if(target=="test" && is.null(effect)) afs_abort("AFS_E_POWER_TARGET","A test operating characteristic requires an explicit `effect` target, for example the two treatment labels of interest.")
  if(target=="selection" && is.null(effect)) effect <- list(top_k=1L)
  states <- afs_truth_state_list(truth,n_sim); seeds <- afs_sim_seed_stream(n_sim,seed)
  one <- function(i) tryCatch(afs_power_one(design,states[[i]],analysis,effect,alpha,target,seeds[[i]]),error=function(e) list(success=FALSE,seed=seeds[[i]],error=conditionMessage(e)))
  res <- if(parallel) {
    if(!requireNamespace("future.apply",quietly=TRUE)) afs_abort("AFS_E_BACKEND_MISSING","`parallel=TRUE` requires optional package `future.apply`.")
    future.apply::future_lapply(seq_len(n_sim),one,future.seed=TRUE)
  } else lapply(seq_len(n_sim),one)
  ok <- vapply(res,function(z)isTRUE(z$success),logical(1)); failures <- tibble::tibble(sim_id=which(!ok),seed=seeds[!ok],message=vapply(res[!ok],function(z)z$error%||%"unknown failure",character(1)))
  tab <- tibble::tibble(sim_id=seq_len(n_sim),seed=seeds,success=ok)
  pull <- function(nm) vapply(res,function(z)as.numeric(z[[nm]]%||%NA_real_)[1L],numeric(1))
  for(nm in c("reject","estimate","se","coverage","rmse","bias","pev","sed","rank_accuracy","selection_accuracy")) tab[[nm]] <- pull(nm)
  prop_sum <- function(v) {v<-v[ok & is.finite(v)]; if(!length(v))return(c(estimate=NA_real_,mcse=NA_real_,n=0)); p<-mean(v);c(estimate=p,mcse=sqrt(p*(1-p)/length(v)),n=length(v))}
  mean_sum <- function(v) {v<-v[ok & is.finite(v)]; if(!length(v))return(c(estimate=NA_real_,mcse=NA_real_,n=0));c(estimate=mean(v),mcse=stats::sd(v)/sqrt(length(v)),n=length(v))}
  rows <- list()
  if(target=="test") rows$power_or_type1 <- prop_sum(tab$reject)
  if(target=="selection") rows$rank_accuracy <- mean_sum(tab$rank_accuracy)
  if(target=="prediction") rows$coverage <- mean_sum(tab$coverage)
  for(nm in c("rmse","bias","pev","sed")) if(any(is.finite(tab[[nm]]))) rows[[nm]] <- mean_sum(tab[[nm]])
  summary <- if(length(rows)) do.call(rbind,lapply(names(rows),function(nm)data.frame(metric=nm,estimate=rows[[nm]][["estimate"]],mcse=rows[[nm]][["mcse"]],n_success=rows[[nm]][["n"]]))) else data.frame(metric=character(),estimate=numeric(),mcse=numeric(),n_success=integer())
  failure_rate <- mean(!ok); summary <- rbind(summary,data.frame(metric="failure_rate",estimate=failure_rate,mcse=sqrt(failure_rate*(1-failure_rate)/n_sim),n_success=n_sim))
  if(any(!ok)) afs_warn("AFS_W_BOOTSTRAP_FAILURES",paste0(sum(!ok)," of ",n_sim," simulation/analysis replicates failed and remain in the operating-characteristic denominator."))
  structure(list(target=target,effect=effect,analysis=analysis,n_sim=n_sim,alpha=alpha,replicates=tab,summary=tibble::as_tibble(summary),failures=failures,n_success=sum(ok),failure_rate=failure_rate,seeds=seeds,truth=truth,design=design,routing_log=tibble::tibble(step="operating_characteristics",target=target,n_sim=n_sim,paired_truth=FALSE,seed=as.integer(seed%||%260901L))),class="afs_power")
}
