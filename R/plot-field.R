#' Plot field geometry and plot-level values
#'
#' Draws the true row/column or metric layout. Missing grid cells remain visible
#' when `show_missing = TRUE`. This is descriptive mapping, not spatial fitting.
#'
#' @param x `afs_data` or `AfsField`.
#' @param value,fill,label Optional column names when `x` is `afs_data`.
#' @param show_design Retained for design-overlay compatibility; release 0.4.0 uses declared fill/labels only.
#' @param show_missing Display unobserved cells inside the rectangular grid extent.
#' @param coord `"grid"` or `"metric"`.
#' @param return_data Return an S3 `afs_map` bundle instead of only the ggplot.
#' @param ... Reserved for future map adapters.
#' @return A `ggplot2` plot or, with `return_data=TRUE`, an `afs_map` object with `$plot` and `$data`.
#' @examples
#' d <- data.frame(plot=1:6,row=rep(1:2,each=3),col=rep(1:3,2),trt=rep(c("A","B","C"),2),yield=c(4,6,5,5,7,6))
#' x <- afs_data(d,"yield","plot",row="row",col="col",treatment="trt")
#' afs_field_map(x,value="yield")
#' afs_field_map(x,fill="trt",label="plot")
#' \dontrun{afs_field_map(x,coord="metric")}
#' @export

afs_field_map <- function(x, value = NULL, fill = NULL, label = NULL, show_design = TRUE,
                          show_missing = TRUE, coord = c("grid","metric"), return_data = FALSE, ...) {
  afs_assert_flag(show_design,"show_design"); afs_assert_flag(show_missing,"show_missing"); afs_assert_flag(return_data,"return_data")
  coord <- afs_match(coord,c("grid","metric"),"coord")
  if (inherits(x,"afs_data")) {
    dat <- as.data.frame(x); roles <- attr(x,"afs_roles",exact=TRUE)
    pid <- roles$plot_id; rr <- roles$row; cc <- roles$col; xx <- roles$x; yy <- roles$y
    value <- if (!is.null(value)) afs_col(dat,value,"value") else NULL
    fill <- if (!is.null(fill)) afs_col(dat,fill,"fill") else value
    label <- if (!is.null(label)) afs_col(dat,label,"label") else NULL
    map <- data.frame(.afs_plot_id=as.character(dat[[pid]]), stringsAsFactors=FALSE)
    map$.afs_row <- if(is.null(rr)) NA_real_ else dat[[rr]]; map$.afs_col <- if(is.null(cc)) NA_real_ else dat[[cc]]
    map$.afs_x <- if(is.null(xx)) NA_real_ else dat[[xx]]; map$.afs_y <- if(is.null(yy)) NA_real_ else dat[[yy]]
    map$.afs_fill <- if(is.null(fill)) "observed" else dat[[fill]]
    map$.afs_label <- if(is.null(label)) NA_character_ else as.character(dat[[label]])
    map$.afs_status <- "observed"
  } else if (afs_is_s7(x,AfsField)) {
    md <- afs_prop(x,"metadata"); g <- md$grid
    if (is.null(g)) g <- data.frame(plot_id=md$plot_id,row=afs_prop(x,"row"),col=afs_prop(x,"col"),x=afs_prop(x,"x"),y=afs_prop(x,"y"))
    map <- data.frame(.afs_plot_id=as.character(g$plot_id),.afs_row=g$row,.afs_col=g$col,.afs_x=g$x,.afs_y=g$y,
                      .afs_fill="observed",.afs_label=NA_character_,.afs_status="observed",stringsAsFactors=FALSE)
    if (!is.null(value) || !is.null(fill) || !is.null(label)) afs_warn("AFS_W_MAP_FIELD_ONLY","`value`, `fill`, and `label` are ignored when mapping a standalone `AfsField` without linked trial variables.")
  } else afs_abort("AFS_E_ARGUMENT","`x` must be `afs_data` or `AfsField`.")

  if (coord=="grid") {
    if (all(is.na(map$.afs_row)) || all(is.na(map$.afs_col))) afs_abort("AFS_E_COORDINATE_INVALID","Grid mapping requires valid row/column positions.")
    if (show_missing) {
      full <- expand.grid(.afs_row=seq(min(map$.afs_row,na.rm=TRUE),max(map$.afs_row,na.rm=TRUE)),
                          .afs_col=seq(min(map$.afs_col,na.rm=TRUE),max(map$.afs_col,na.rm=TRUE)))
      key <- paste(map$.afs_row,map$.afs_col,sep="::"); fkey <- paste(full$.afs_row,full$.afs_col,sep="::"); miss <- !fkey %in% key
      if (any(miss)) {
        add <- data.frame(.afs_plot_id=NA_character_,.afs_row=full$.afs_row[miss],.afs_col=full$.afs_col[miss],.afs_x=NA_real_,.afs_y=NA_real_,
                          .afs_fill=NA,.afs_label=NA_character_,.afs_status="missing",stringsAsFactors=FALSE)
        map <- rbind(map,add)
      }
    }
    map$.afs_plot_x <- map$.afs_col; map$.afs_plot_y <- map$.afs_row
  } else {
    if (all(is.na(map$.afs_x)) || all(is.na(map$.afs_y))) afs_abort("AFS_E_COORDINATE_INVALID","Metric mapping requires valid x/y coordinates; use `afs_layout()` with plot dimensions or supply metric coordinates.")
    map$.afs_plot_x <- map$.afs_x; map$.afs_plot_y <- map$.afs_y
  }
  if (anyDuplicated(paste(map$.afs_plot_x[map$.afs_status=="observed"],map$.afs_plot_y[map$.afs_status=="observed"],sep="::"))) afs_abort("AFS_E_DUPLICATE_CELL","A field map cannot be constructed while multiple plots occupy the same declared location.")
  p <- ggplot2::ggplot(map,ggplot2::aes(x=.afs_plot_x,y=.afs_plot_y,fill=.afs_fill)) +
    ggplot2::geom_tile(linewidth=0.25,colour="grey70") +
    ggplot2::coord_equal() + ggplot2::theme_minimal() +
    ggplot2::labs(x=if(coord=="grid") "Column" else "x", y=if(coord=="grid") "Row" else "y", fill=fill %||% value %||% "Status")
  if (coord=="grid") p <- p + ggplot2::scale_y_reverse()
  if (any(!is.na(map$.afs_label))) p <- p + ggplot2::geom_text(ggplot2::aes(label=.afs_label),na.rm=TRUE,size=3)
  if (return_data) structure(list(plot=p,data=tibble::as_tibble(map),coord=coord),class="afs_map") else p
}
