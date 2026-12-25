test_that("rank bootstrap reports top-k probability with attempted denominator", {
 data(afs_wheat_grid); x<-afs_data(afs_wheat_grid,"yield","plot_id",row="row",col="col",block="block",genotype="genotype"); m<-afs_fit_classical(yield~factor(block)+factor(genotype),x)
 b<-suppressWarnings(afs_rank_boot(m,B=3,top_k=5,seed=12)); expect_s3_class(b,"afs_rank_bootstrap")
 expect_gt(b$n_success,0); expect_true(all(b$top_k$attempted==3))
 expect_true(all(b$top_k$probability_top_k>=0 & b$top_k$probability_top_k<=1))
 expect_true("probability_top_k_mcse" %in% names(b$top_k)); expect_true(nzchar(b$estimand))
})
