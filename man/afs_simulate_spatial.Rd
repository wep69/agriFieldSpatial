\name{afs_simulate_spatial}
\alias{afs_simulate_spatial}
\title{Simulate a spatial process on a field layout}
\usage{
afs_simulate_spatial(
  layout,
  model = "matern",
  variance = 1,
  range = NULL,
  nugget = 0,
  anisotropy = NULL,
  conditional = FALSE,
  data = NULL,
  n = 1,
  seed = NULL,
  engine = c("gstat", "GSTools", "native"),
  ...
)
}
\arguments{
\item{layout}{Field layout.}
\item{model}{Covariance family.}
\item{variance}{Structured spatial variance.}
\item{range}{Positive range/scale.}
\item{nugget}{Independent nugget variance.}
\item{anisotropy}{Optional geometric anisotropy.}
\item{conditional}{Condition on observed values.}
\item{data}{Numeric conditioning vector aligned to the layout.}
\item{n}{Number of fields.}
\item{seed}{Seed.}
\item{engine}{Spatial simulation engine.}
\item{...}{Optional shape/backend controls.}
}
\value{An S3 \code{afs_simulation}.}
\description{Simulates an explicit Gaussian spatial process while retaining the covariance truth and seed stream.}
\examples{
f <- AfsField(field_id="f",row=rep(1:4,each=4),col=rep(1:4,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
afs_simulate_spatial(f,"matern",variance=1,range=3,seed=1,engine="native")
afs_simulate_spatial(f,"exponential",variance=.5,range=2,anisotropy=list(angle=90,ratio=2),seed=2,engine="native")
z <- rep(NA_real_,16); z[c(1,16)] <- c(0,.5); afs_simulate_spatial(f,"gaussian",range=3,conditional=TRUE,data=z,seed=3,engine="native")
}
