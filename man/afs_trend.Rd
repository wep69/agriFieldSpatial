\name{afs_trend}
\alias{afs_trend}
\title{Diagnose large-scale directional field trend}
\usage{
afs_trend(x, model = NULL, response = NULL, coordinates = c("rowcol", "xy"),
  degree = c(1, 2), smooth = FALSE, adjust_design = TRUE, ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{afs_model}.}
\item{model}{Optional design-aware baseline.}
\item{response}{Explicit raw variable when the screen is exploratory.}
\item{coordinates}{Row/column or metric coordinates.}
\item{degree}{Polynomial degree 1 or 2.}
\item{smooth}{Use optional \pkg{mgcv} two-dimensional smoothing.}
\item{adjust_design}{Require a design-adjusted baseline target.}
\item{...}{Additional arguments for the optional smoother.}
}
\value{An \code{afs_trend} object with fitted diagnostic model, surface data, and summary.}
\description{Estimates large-scale directional trend for diagnosis and later candidate generation. A smoother is diagnostic only and is not a spatial model selection step.}
\examples{
d <- expand.grid(row=1:4,col=1:4); d$plot <- seq_len(nrow(d)); d$y <- 2+d$col-d$row
x <- afs_data(d,"y","plot",row="row",col="col")
afs_trend(x,response="y",adjust_design=FALSE)
}
