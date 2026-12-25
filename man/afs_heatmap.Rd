\name{afs_heatmap}
\alias{afs_heatmap}
\title{Diagnostic field heatmap}
\usage{
afs_heatmap(x, value = NULL, statistic = c("value", "mean", "residual"),
  scale = c("none", "center", "z"), show_data = TRUE, ...)
}
\arguments{
\item{x}{An \code{afs_data} or \code{afs_model}.}
\item{value}{Numeric plot-level variable for non-residual displays.}
\item{statistic}{\code{value}, \code{mean} (treatment/genotype group mean per plot; error without a grouping role), or \code{residual}.}
\item{scale}{Display-only scaling: none, center, or z-score.}
\item{show_data}{Overlay plot centers.}
\item{...}{Optional \code{title}.}
}
\value{A \code{ggplot} with display data and scaling metadata attached as attributes.}
\description{Creates a plot-level diagnostic heatmap without fitting or implying a spatial process. Scaling never changes the canonical observations. Residual and centred/z displays use a diverging palette centred at zero with symmetric limits; other displays use viridis.}
\examples{
d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),y=1:9)
x <- afs_data(d,"y","plot",row="row",col="col")
afs_heatmap(x,"y")
afs_heatmap(x,"y",scale="z")
}
