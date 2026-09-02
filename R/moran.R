#' Moran diagnostic with explicit field neighborhoods
#'
#' @param x `afs_data` or `afs_model`.
#' @param variable Optional raw numeric variable. If a model is supplied, residuals are used by default.
#' @param model Optional `afs_model` baseline.
#' @param weights Rook, queen, distance, or k-nearest weights.
#' @param permutations Number of permutations; zero returns only the observed statistic.
#' @param seed Optional reproducibility seed.
#' @param alternative Two-sided, greater, or less.
#' @param ... Passed to `afs_neighbor_map()` (for example `distance=` or `k=`).
#' @return An S3 one-row `afs_moran` data frame.
#' @examples
#' d <- data.frame(plot=1:9,row=rep(1:3,each=3),col=rep(1:3,3),trt=rep(letters[1:3],3),y=c(1,2,3,2,3,4,3,4,5))
#' x <- afs_data(d,"y","plot",row="row",col="col",treatment="trt")
#' afs_moran(x, variable="y", permutations=99, seed=1)
#' \dontrun{afs_moran(x, variable="y", weights="distance", distance=1.5)}
#' g <- afs_neighbor_map(x, "rook"); g$adjacency
#' @export
afs_moran <- function(x, variable = NULL, model = NULL,
                      weights = c("rook", "queen", "distance", "k"),
                      permutations = 999, seed = NULL,
                      alternative = "two.sided", ...) {
  weights <- afs_match(weights, c("rook", "queen", "distance", "k"), "weights")
  alternative <- afs_match(alternative, c("two.sided", "greater", "less"), "alternative")
  if (!is.numeric(permutations) || length(permutations) != 1L || is.na(permutations) || permutations < 0 || permutations != as.integer(permutations)) afs_abort("AFS_E_ARGUMENT", "`permutations` must be a non-negative integer.")
  target <- afs_model_target(x, model = model, variable = variable, require_adjusted = FALSE)
  dat <- target$data; z <- target$values
  graph <- afs_neighbor_map(dat, neighbors = weights, return_graph = TRUE, ...)
  W <- as.matrix(graph$adjacency)
  ok <- is.finite(z) & rowSums(W) > 0
  if (sum(ok) < 3L) afs_abort("AFS_E_COORDINATE_INVALID", "At least three connected observations with finite target values are required for Moran's I.")
  z <- z[ok]; W <- W[ok, ok, drop = FALSE]
  if (stats::sd(z) <= sqrt(.Machine$double.eps)) afs_abort("AFS_E_ARGUMENT", "Moran's I is undefined for a constant target.")
  rs <- rowSums(W); W <- W / ifelse(rs > 0, rs, 1)
  calc <- function(v) {
    d <- v - mean(v); den <- sum(d^2); s0 <- sum(W)
    if (den <= 0 || s0 <= 0) return(NA_real_)
    length(v) / s0 * sum(W * outer(d, d)) / den
  }
  obs <- calc(z)
  p <- NA_real_; null_mean <- -1 / (length(z) - 1)
  perm_stats <- numeric()
  if (permutations > 0L) {
    perm_stats <- afs_with_seed(seed, replicate(permutations, calc(sample(z, replace = FALSE))))
    perm_stats <- perm_stats[is.finite(perm_stats)]
    if (alternative == "greater") p <- (1 + sum(perm_stats >= obs)) / (length(perm_stats) + 1)
    if (alternative == "less") p <- (1 + sum(perm_stats <= obs)) / (length(perm_stats) + 1)
    if (alternative == "two.sided") p <- (1 + sum(abs(perm_stats - null_mean) >= abs(obs - null_mean))) / (length(perm_stats) + 1)
  }
  out <- data.frame(statistic = obs, expected = null_mean, p_value = p, permutations = as.integer(permutations), alternative = alternative, weights = weights, target = target$label, adjusted = target$adjusted, n = length(z), seed = if (is.null(seed)) NA_integer_ else as.integer(seed), stringsAsFactors = FALSE)
  class(out) <- c("afs_moran", "data.frame")
  out
}
