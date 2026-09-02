\name{afs_simulate_field}
\alias{afs_simulate_field}
\title{Simulate realistic field-error components}
\usage{
afs_simulate_field(
  layout,
  spatial_trend = NULL,
  noise = NULL,
  extraneous = NULL,
  ratio = NULL,
  n = 1,
  seed = NULL,
  engine = c("auto", "FieldSimR", "native"),
  ...
)
}
\arguments{
\item{layout}{An \code{AfsField} or \code{afs_data}.}
\item{spatial_trend}{Spatial/global trend specification.}
\item{noise}{Random-noise variance specification.}
\item{extraneous}{Row, column, or serpentine extraneous-effect specification.}
\item{ratio}{Named component proportions.}
\item{n}{Number of fields.}
\item{seed}{Seed.}
\item{engine}{Simulation engine.}
\item{...}{Optional backend controls.}
}
\value{An S3 \code{afs_simulation}.}
\description{Generates separable spatial, random-noise and extraneous field-error components and records all scaling.}
\examples{
f <- AfsField(field_id="f",row=rep(1:4,each=4),col=rep(1:4,4),x=NULL,y=NULL,plot_width=NULL,plot_length=NULL,coordinate_units=NULL,orientation=NULL,crs=NULL,missing_cells=data.frame(),metadata=list())
afs_simulate_field(f, spatial_trend=list(type="linear",x=1,y=.2), seed=1)
afs_simulate_field(f, extraneous=list(type="row_strip",sd=1), ratio=c(spatial=.2,noise=.4,extraneous=.4), seed=2)
afs_simulate_field(f, spatial_trend=list(type="spatial",model="matern",variance=1,range=3), seed=3, engine="native")
}
