#' Plot field geometry and plot-level values
#'
#' Draws the true row/column or metric layout. Missing grid cells remain visible
#' when `show_missing = TRUE`. This is descriptive mapping, not spatial fitting.
#'
#' @param x `afs_data` or `AfsField`.
#' @param value,fill,label Optional column names when `x` is `afs_data`.
#' @param show_design Overlay the declared design structure: block labels on
#'   each plot (when a block role exists and no other label was requested) and
#'   the declared design roles in the subtitle. `FALSE` draws the plain map.
#' @param show_missing Display unobserved cells inside the rectangular grid extent.
#' @param coord `"grid"` or `"metric"`.
#' @param return_data Return an S3 `afs_map` bundle instead of only the ggplot.
#' @param ... Optional `title` and `label_size` (default 3).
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
  dots <- list(...); label_size <- as.numeric(dots$label_size %||% 3)[1L]
  design_roles <- character(); block_col <- NULL; coord_unit <- NULL; fill_unit <- NULL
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
    block_col <- roles$block %||% roles$replicate %||% NULL
    map$.afs_design <- if (!is.null(block_col)) as.character(dat[[block_col]]) else NA_character_
    for (rn in c("block","replicate","treatment","genotype")) {
      if (!is.null(roles[[rn]])) design_roles <- c(design_roles, paste0(rn, "=", roles[[rn]]))
    }
    coord_unit <- afs_coord_unit(x)
    fill_unit <- afs_response_unit(x, fill)
  } else if (afs_is_s7(x,AfsField)) {
    md <- afs_prop(x,"metadata"); g <- md$grid
    if (is.null(g)) g <- data.frame(plot_id=md$plot_id,row=afs_prop(x,"row"),col=afs_prop(x,"col"),x=afs_prop(x,"x"),y=afs_prop(x,"y"))
    map <- data.frame(.afs_plot_id=as.character(g$plot_id),.afs_row=g$row,.afs_col=g$col,.afs_x=g$x,.afs_y=g$y,
                      .afs_fill="observed",.afs_label=NA_character_,.afs_status="observed",.afs_design=NA_character_,stringsAsFactors=FALSE)
    coord_unit <- afs_prop(x,"coordinate_units")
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
                          .afs_fill=NA,.afs_label=NA_character_,.afs_status="missing",.afs_design=NA_character_,stringsAsFactors=FALSE)
        map <- rbind(map,add)
      }
    }
    map$.afs_plot_x <- map$.afs_col; map$.afs_plot_y <- map$.afs_row
  } else {
    if (all(is.na(map$.afs_x)) || all(is.na(map$.afs_y))) afs_abort("AFS_E_COORDINATE_INVALID","Metric mapping requires valid x/y coordinates; use `afs_layout()` with plot dimensions or supply metric coordinates.")
    map$.afs_plot_x <- map$.afs_x; map$.afs_plot_y <- map$.afs_y
  }
  if (anyDuplicated(paste(map$.afs_plot_x[map$.afs_status=="observed"],map$.afs_plot_y[map$.afs_status=="observed"],sep="::"))) afs_abort("AFS_E_DUPLICATE_CELL","A field map cannot be constructed while multiple plots occupy the same declared location.")
  fill_name <- paste0(fill %||% value %||% "Status", afs_unit_suffix(fill_unit))
  numeric_fill <- is.numeric(map$.afs_fill)
  has_missing <- any(map$.afs_status == "missing") || anyNA(map$.afs_fill)
  if (!numeric_fill) {
    # Missing cells get their own legend entry instead of an unlabelled grey.
    fv <- as.character(map$.afs_fill)
    if (has_missing) fv[is.na(fv)] <- "missing"
    map$.afs_fill <- factor(fv, levels = c(sort(unique(fv[!is.na(fv) & fv != "missing"])),
                                           if (has_missing) "missing"))
  }
  subtitle <- if (show_design && length(design_roles))
    paste0("Design roles: ", paste(design_roles, collapse = "; "),
           if (!is.null(block_col)) paste0("; cell label = ", block_col) else "")
  else if (show_design) "No design roles declared in the source object"
  else NULL
  p <- ggplot2::ggplot(map,ggplot2::aes(x=.afs_plot_x,y=.afs_plot_y,fill=.afs_fill)) +
    ggplot2::geom_tile(linewidth=0.25,colour="grey70") +
    ggplot2::coord_equal() + theme_afs() +
    ggplot2::labs(title=afs_plot_title(dots, "Field map"), subtitle=subtitle,
      x=if(coord=="grid") "Column" else paste0("x", afs_unit_suffix(coord_unit)),
      y=if(coord=="grid") "Row" else paste0("y", afs_unit_suffix(coord_unit)),
      fill=fill_name,
      caption=if (has_missing) "Grey / 'missing' cells are unobserved positions inside the grid extent." else NULL)
  if (numeric_fill) {
    p <- p + afs_seq_scale(fill_name)
  } else {
    lv <- levels(map$.afs_fill)
    cols <- rep(.afs_pal_cat, length.out = max(length(lv), 1L))
    names(cols) <- lv
    if ("missing" %in% lv) cols[["missing"]] <- "grey85"
    n_real <- length(setdiff(lv, "missing"))
    if (n_real > 12L) afs_warn("AFS_W_PALETTE_LEVELS", paste0(
      "Categorical fill has ", n_real, " levels (> 12): colours repeat and are not ",
      "distinguishable, including under colour-vision deficiency. Prefer direct labels ",
      "(label=), faceting, or grouping levels; colour alone does not identify a level here."))
    p <- p + ggplot2::scale_fill_manual(name = fill_name, values = cols, na.value = "grey85")
  }
  if (coord=="grid") p <- p + ggplot2::scale_y_reverse()
  if (any(!is.na(map$.afs_label))) {
    p <- p + ggplot2::geom_text(ggplot2::aes(label=.afs_label),na.rm=TRUE,size=label_size)
  } else if (show_design && any(!is.na(map$.afs_design))) {
    p <- p + ggplot2::geom_text(ggplot2::aes(label=.afs_design),na.rm=TRUE,size=label_size)
  }
  p <- afs_attach_plot(p, map,
    paste0("Field map of ", fill_name, " over ", sum(map$.afs_status=="observed"),
           " observed plots", if (has_missing) " plus missing grid cells" else "", "."),
    if (numeric_fill) "sequential (viridis)" else "categorical (Okabe-Ito)")
  if (return_data) structure(list(plot=p,data=tibble::as_tibble(map),coord=coord),class="afs_map") else p
}
