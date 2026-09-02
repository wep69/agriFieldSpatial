\name{afs_spatial_trend}
\alias{afs_spatial_trend}
\title{Extract an explicitly fitted spatial trend}
\usage{afs_spatial_trend(model, grid = NULL, component = c("total", "smooth", "row", "col"), se = FALSE, ...)}
\arguments{
\item{model}{Supported SpATS or SPDE \code{afs_model}.}
\item{grid}{Prediction/extraction grid where supported.}
\item{component}{Requested fitted spatial component.}
\item{se}{Retain uncertainty where backend supports it.}
\item{...}{Compatible backend arguments.}
}
\value{An S3 \code{afs_spatial_trend} with coordinates, fitted component, provenance, and uncertainty when available.}
\description{Extracts spatial components without recomputing or re-smoothing raw observations.}
\examples{
\dontrun{afs_spatial_trend(spats_model)}
\dontrun{afs_spatial_trend(spats_model,component="smooth",grid=c(80,80))}
\dontrun{afs_spatial_trend(spde_model,se=TRUE)}
}
