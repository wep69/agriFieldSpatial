\name{afs_field_map}
\alias{afs_field_map}
\title{Plot field geometry and plot-level values}
\description{Creates a descriptive field map that preserves physical geometry and does not imply spatial fitting. Declared colourblind-safe palettes (viridis/Okabe-Ito), missing cells in the legend, a warning above 12 categorical levels, and \code{afs_plot_data}/\code{afs_alt_text} attributes.}
\usage{afs_field_map(x, value = NULL, fill = NULL, label = NULL, show_design = TRUE,
  show_missing = TRUE, coord = c("grid", "metric"), return_data = FALSE, ...)}
\arguments{
  \item{x}{afs_data or AfsField object.}
  \item{value,fill,label}{Optional plot-level column names for afs_data.}
  \item{show_design}{Logical; overlay block labels and declared design roles (subtitle).}
  \item{show_missing}{Logical; display unobserved cells inside the grid extent.}
  \item{coord}{Grid or metric coordinate mode.}
  \item{return_data}{Logical; return an afs_map bundle with plot and data.}
  \item{...}{Optional \code{title} and \code{label_size}.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
d <- data.frame(plot=1:6,row=rep(1:2,each=3),col=rep(1:3,2),trt=rep(c("A","B","C"),2),yield=c(4,6,5,5,7,6))
x <- afs_data(d,"yield","plot",row="row",col="col",treatment="trt")
afs_field_map(x,value="yield")
afs_field_map(x,fill="trt",label="plot")
}
