\name{afs_residual_map}
\alias{afs_residual_map}
\title{Map residuals on preserved field geometry}
\usage{
afs_residual_map(model, type = c("conditional", "marginal", "pearson",
  "standardized", "dharma"), flag = NULL, ...)
}
\arguments{
\item{model}{An \code{afs_model} fitted through agriFieldSpatial.}
\item{type}{Residual definition.}
\item{flag}{Optional plot-level logical flags or logical column name.}
\item{...}{Optional \code{title}.}
}
\value{A \code{ggplot} with residual values joined to the original stable plot IDs.}
\description{Maps model residuals without silently substituting residual types and without losing the field geometry used to fit the baseline. The diverging palette is centred at zero with symmetric limits.}
\examples{
d <- data.frame(plot=1:8,block=rep(1:2,each=4),row=rep(1:2,each=4),col=rep(1:4,2),trt=rep(letters[1:4],2),y=1:8)
x <- afs_data(d,"y","plot",row="row",col="col",block="block",treatment="trt")
des <- afs_design(x,"rcbd",block="block",treatment="trt")
m <- afs_fit_classical(y ~ block + trt,x,des)
afs_residual_map(m)
}
