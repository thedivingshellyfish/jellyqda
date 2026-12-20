# jellyqda :: view.R -- qda_view(): frozen text with colored <mark> codings
# as HTML for the RStudio Viewer; segment numbers included.

# Viewer ---------------------------------------------------------------------

#' View a source in the RStudio Viewer with segment numbers and codings
#'
#' Renders the frozen text of a source as HTML: every paragraph is a numbered
#' **segment** (the unit you address in [qda_code()]), and all codings are
#' highlighted in the color of their code. In RStudio the HTML opens in the
#' Viewer pane; elsewhere it is written to a temp file (opened in a browser
#' when interactive).
#'
#' @param source Source id or unique name.
#' @param open Logical; open the HTML in the RStudio Viewer / browser.
#' @return Invisibly, the HTML string.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' html <- qda_view(1, open = FALSE)   # open = TRUE shows it in the Viewer
#' substr(html, 1, 80)
#' qda_close()
qda_view <- function(source, open = TRUE) {
  qda_con()   # stops if no project is open
  source_row <- .resolve_source(source)
  segments <- .segments_for(source_row)            # stored or automatic segments
  codings <- .codings_of(source_row$id)
  dup_ids <- .dup_ids(codings)
  memos <- .passage_memos_of(source_row$id)
  escape <- htmltools::htmlEscape
  # same marking as the app (render.R): overlaps grey with a number, the
  # code names appear as tooltip
  body <- vapply(seq_len(nrow(segments)), function(i) {
    sprintf('<div class="seg"><span class="segnum">Segment %d</span><span class="segtext">%s</span></div>',
            i, .marked_html(source_row$frozen_text, segments$start[i], segments$end[i], codings, dup_ids,
                            memos = memos))
  }, character(1))
  html <- paste0(
    "<!DOCTYPE html><html><head><meta charset=\"utf-8\"><style>",
    .report_css("view.css", sep = ""),
    "</style></head><body>",
    sprintf('<div class="src">%s <small>(%s, %d chars, %d segments)</small></div>',
            escape(source_row$name), escape(source_row$format), nchar(source_row$frozen_text, type = "chars"),
            nrow(segments)),
    paste(body, collapse = "\n"),
    "</body></html>"
  )
  if (isTRUE(open)) {
    html_file <- tempfile(fileext = ".html")
    writeLines(html, html_file, useBytes = TRUE)
    if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
      rstudioapi::viewer(html_file)
    } else if (interactive()) {
      utils::browseURL(html_file)
    }
  }
  invisible(html)
}
