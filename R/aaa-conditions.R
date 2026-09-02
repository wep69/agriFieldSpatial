# Internal stable condition helpers -------------------------------------------

afs_abort <- function(code, message, ..., call = rlang::caller_env()) {
  rlang::abort(
    message = paste0("[", code, "] ", message),
    ...,
    class = c(code, "afs_error"),
    call = call
  )
}

afs_warn <- function(code, message, ..., call = rlang::caller_env()) {
  rlang::warn(
    message = paste0("[", code, "] ", message),
    ...,
    class = c(code, "afs_warning"),
    call = call
  )
}

afs_assert_flag <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    afs_abort("AFS_E_ARGUMENT", paste0("`", arg, "` must be TRUE or FALSE."))
  }
  invisible(x)
}

afs_col <- function(data, x, arg, required = FALSE) {
  if (is.null(x)) {
    if (required) afs_abort("AFS_E_COLUMN", paste0("`", arg, "` must name a column."))
    return(NULL)
  }
  if (!is.character(x) || length(x) != 1L || is.na(x) || !nzchar(x)) {
    afs_abort("AFS_E_COLUMN", paste0("`", arg, "` must be a single column name."))
  }
  if (!x %in% names(data)) {
    afs_abort("AFS_E_COLUMN", paste0("Column `", x, "` supplied to `", arg, "` was not found."))
  }
  x
}

afs_same_role <- function(...) {
  x <- Filter(Negate(is.null), list(...))
  length(x) != length(unique(unlist(x, use.names = FALSE)))
}

afs_hash <- function(x) digest::digest(x, algo = "sha256", serialize = TRUE)

afs_is_s7 <- function(x, class) {
  isTRUE(tryCatch(S7::S7_inherits(x, class), error = function(e) FALSE))
}

afs_prop <- function(x, name) S7::prop(x, name)

afs_empty_df <- function() data.frame(stringsAsFactors = FALSE)

afs_match <- function(x, choices, arg) {
  if (length(x) == 0L || is.null(x)) return(choices[[1L]])
  tryCatch(match.arg(x, choices), error = function(e) {
    afs_abort("AFS_E_ARGUMENT", paste0("Invalid `", arg, "`. Choose one of: ", paste(choices, collapse = ", "), "."))
  })
}
