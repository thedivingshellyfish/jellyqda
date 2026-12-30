# jellyqda :: plot_portrait.R -- qda_plot_portrait(): one strip per document
# (data: qda_portrait(), R/portrait.R). Each segment is a block whose width
# is its share of the document; a segment with several codes is split into
# stacked bands, one per code (in code-tree order); uncoded segments are grey.
# SVG helpers in R/plot_svg.R.

#' Document portraits: one coloured strip per document
#'
#' Draws [qda_portrait()]: every document is a strip from its start (left)
#' to its end (right), every segment a block as wide as its share of the
#' text, coloured by the codes it contains. Strips of several documents
#' underneath each other show where in the interviews the themes come up.
#' Hovering a block names the segment and its codes; in the app a click
#' jumps to the segment.
#'
#' @param x Result of [qda_portrait()]; if `NULL` it is computed with `...`.
#' @param width Width of the strips in pixels.
#' @param interactive Logical; `TRUE` (default) gives every block a tooltip
#'   and a click target (app, Viewer). `FALSE` (used for the printed report)
#'   leaves them out and merges neighbouring segments with the same codes --
#'   the picture is the same, the file much smaller in large projects.
#' @param file Optional path: write the SVG there instead of returning it.
#' @param ... Arguments for [qda_portrait()] (e.g. `level`, `source`).
#' @return The SVG as an HTML object (printing shows it in the RStudio
#'   Viewer), or invisibly `file`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Team")
#' qda_code(1, "Career path", segment = 3)
#' qda_code(2, "Team", segment = 5)
#' svg <- qda_plot_portrait()
#' qda_close()
qda_plot_portrait <- function(x = NULL, width = 760, interactive = TRUE, file = NULL, ...) {
  .check_path(file, null_ok = TRUE, argument = "file"); .check_number(width, "width")
  width <- as.numeric(width)   # a number, also as text ("760", ST-105)
  if (is.null(x)) x <- qda_portrait(...)
  needed <- c("source_id", "source", "segment", "code", "color", "pos", "width", "start")
  if (!is.data.frame(x) || !all(needed %in% names(x))) {
    stop("`x` must be the result of qda_portrait(); for one document: qda_plot_portrait(source = 1).", call. = FALSE)
  }
  title <- .t("Dokument-Portraits")
  if (nrow(x) == 0) {
    return(.svg_out(.svg_doc(420, 40, sprintf('<text x="0" y="24" class="muted">%s</text>',
                                              .svg_esc(.t("Keine Dokumente."))), title), file, x))
  }
  documents <- unique(x[, c("source_id", "source")])
  labels <- .svg_short(documents$source, 30)
  label_width <- .svg_text_width(labels) + 12
  strip_height <- 18; row_height <- 26
  total_width <- label_width + width + 10
  marks <- character()
  for (doc in seq_len(nrow(documents))) {
    y_top <- 4 + (doc - 1) * row_height
    marks <- c(marks, sprintf('<text x="0" y="%.1f">%s<title>%s</title></text>', y_top + 13, .svg_esc(labels[doc]),
                              .svg_esc(documents$source[doc])))
    doc_rows <- x[x$source_id == documents$source_id[doc], , drop = FALSE]
    if (!isTRUE(interactive)) doc_rows <- .portrait_merge(doc_rows)
    # vectorised: one <rect> per row (segment x code); k-th of m codes of a
    # segment = k-th horizontal band
    segment_ids <- doc_rows$segment
    n_bands <- stats::ave(seq_along(segment_ids), segment_ids, FUN = length)
    band <- stats::ave(seq_along(segment_ids), segment_ids, FUN = seq_along)
    code_labels <- ifelse(is.na(doc_rows$code), NA_character_, gsub(" / ", " \u203a ", doc_rows$code, fixed = TRUE))
    segment_tips <- tapply(code_labels, segment_ids, function(segment_labels)
      if (all(is.na(segment_labels))) "" else paste(segment_labels[!is.na(segment_labels)], collapse = ", "))
    tips <- segment_tips[as.character(segment_ids)]
    tips <- ifelse(nzchar(tips), sprintf("Seg %d: %s", segment_ids, tips),
                   sprintf(.t("Seg %d: nicht codiert"), segment_ids))
    block_x <- label_width + doc_rows$pos * width
    block_width <- pmax(1, doc_rows$width * width - 1)   # 1px gap between blocks
    band_height <- strip_height / n_bands
    fill_attr <- ifelse(is.na(doc_rows$code), 'class="none"', sprintf('fill="%s"', .svg_esc(doc_rows$color)))
    marks <- c(marks, if (isTRUE(interactive))
               sprintf('<rect %s x="%.2f" y="%.2f" width="%.2f" height="%.2f" data-jump="1" data-src="%d" data-pos="%d"><title>%s</title></rect>',
                       fill_attr, block_x, y_top + (band - 1) * band_height, block_width, band_height,
                       doc_rows$source_id,
                       doc_rows$start, .svg_esc(tips))
               else sprintf('<rect %s x="%.1f" y="%.1f" width="%.1f" height="%.1f"/>', fill_attr, block_x,
                            y_top + (band - 1) * band_height, block_width, band_height))
  }
  # axis: start / end of the document + legend of the codes
  axis_y <- 4 + nrow(documents) * row_height
  marks <- c(marks, sprintf('<text class="muted" x="%.1f" y="%.1f">%s</text><text class="muted" x="%.1f" y="%.1f" text-anchor="end">%s</text>',
                            label_width, axis_y + 6, .svg_esc(.t("Anfang")), label_width + width, axis_y + 6,
                            .svg_esc(.t("Ende"))))
  legend_codes <- unique(x$code[!is.na(x$code)])
  legend_colors <- x$color[match(legend_codes, x$code)]
  legend <- .svg_legend(c(gsub(" / ", " \u203a ", legend_codes, fixed = TRUE), .t("nicht codiert")),
                        c(legend_colors, "#e4e8ed"), label_width, axis_y + 18, width)
  total_height <- axis_y + 22 + legend$height
  desc <- sprintf(.t("%d Dokument(e); Breite eines Blocks = Anteil am Text; Farbe = Code."), nrow(documents))
  .svg_out(.svg_doc(total_width, total_height, c(marks, legend$svg), title, desc), file, x)
}

#' Merge neighbouring segments of one document that contain the same codes
#' into one block (for the non-interactive drawing: same picture, fewer
#' elements). Rows: segment x code as from qda_portrait().
#' @param doc_rows the rows of qda_portrait() for one document
#' @return the rows of the first segment of each run, widened to cover the run
#' @noRd
.portrait_merge <- function(doc_rows) {
  segment_ids <- unique(doc_rows$segment)
  signature <- vapply(segment_ids, function(segment_id)
    paste(sort(doc_rows$code[doc_rows$segment == segment_id]), collapse = "|"), character(1))
  run_id <- cumsum(c(TRUE, signature[-1] != signature[-length(signature)]))
  first_rows <- doc_rows[match(segment_ids, doc_rows$segment), , drop = FALSE]
  last_end <- tapply(first_rows$pos + first_rows$width, run_id, max)
  kept_segments <- segment_ids[!duplicated(run_id)]
  merged <- doc_rows[doc_rows$segment %in% kept_segments, , drop = FALSE]
  runs <- run_id[match(merged$segment, segment_ids)]
  merged$width <- as.numeric(last_end[as.character(runs)]) - merged$pos
  merged
}
