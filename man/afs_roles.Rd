\name{afs_roles}
\alias{afs_roles}
\title{Inspect or update semantic roles}
\description{Returns the updated object and a readable role registry.}
\usage{afs_roles(x, response = NULL, treatment = NULL, genotype = NULL, check = NULL,
  block = NULL, row = NULL, col = NULL, x_coord = NULL, y_coord = NULL, fixed = NULL,
  random = NULL, overwrite = FALSE)}
\arguments{
  \item{x}{afs_data or AfsDesign object.}
  \item{response,treatment,genotype,check,block,row,col,x_coord,y_coord}{Optional semantic role assignments.}
  \item{fixed,random}{Optional fixed/random role declarations.}
  \item{overwrite}{Logical; must be TRUE to replace an incompatible existing role.}
}
\value{See the function documentation and vignette for the returned S3/S7 contract.}
\examples{
# See vignette("v00-foundations-to-advanced-tutorial", package = "agriFieldSpatial")
}
