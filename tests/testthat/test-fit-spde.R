test_that("SPDE is explicit Tier-2 and requires INLA", {
  z <- expand.grid(x=1:5,y=1:5); z$plot_id <- paste0("p",1:25); z$block <- factor(z$y); z$g <- factor(rep(LETTERS[1:5],times=5)); z$response <- 10 + as.numeric(z$g) + sin(z$x/2)
  d <- afs_data(z,"response","plot_id",x="x",y="y",block="block",genotype="g")
  des <- afs_design(d,"custom",block="block",genotype="g",fixed="genotype",random="block")
  if (!requireNamespace("INLA",quietly=TRUE)) {
    expect_error(afs_fit_spde(response ~ g,d,des,coordinates=c("x","y")),class="AFS_E_BACKEND_MISSING")
  }
})

test_that("SPDE prior pairs are validated before backend call", {
  z <- data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),g=factor(rep(c("A","B"),3)),response=1:6)
  d <- afs_data(z,"response","plot_id",x="x",y="y",genotype="g")
  des <- afs_design(d,"custom",genotype="g",fixed="genotype")
  if (requireNamespace("INLA",quietly=TRUE)) expect_error(afs_fit_spde(response ~ g,d,des,prior_range=c(-1,.05)),class="AFS_E_ARGUMENT")
})

test_that("SPDE response-family guards precede silent binomial translation", {
  z <- data.frame(plot_id=paste0("p",1:6),x=c(0,1,2,0,1,2),y=c(0,0,0,1,1,1),g=factor(rep(c("A","B"),3)),success=c(0,1,1,0,1,1),total=rep(2,6))
  d <- afs_data(z,"success","plot_id",x="x",y="y",genotype="g")
  des <- afs_design(d,"custom",genotype="g",fixed="genotype")
  if (requireNamespace("INLA",quietly=TRUE)) {
    expect_error(afs_fit_spde(cbind(success,total-success) ~ g,d,des,coordinates=c("x","y"),family="binomial"), class="AFS_E_BACKEND_CAPABILITY")
  }
})
