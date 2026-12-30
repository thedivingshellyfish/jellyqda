# jellyqda :: plot_cooccurrence.R -- qda_plot_cooccurrence(): heatmap of the
# code co-occurrence (data: qda_cooccurrence(), R/cooccurrence.R). Lower
# triangle of the code x code matrix; darker = more often together. SVG
# helpers in R/plot_svg.R.

#' Heatmap of code co-occurrence
#'
#' Shows [qda_cooccurrence()] as a triangle of code x code cells: the darker
#' a cell, the more often the two codes occur together; the number is in the
#' cell. Codes are in code-tree order, each with the colour of its code
#' family. Hovering a cell shows the details; in the app a click lists the
#' passages ([qda_cooccurrence_passages()]).
#'
#' @param x Result of [qda_cooccurrence()]; if `NULL` it is computed with
#'   `...`.
#' @param measure `"n"` (count) or `"jaccard"` (share of units with either
#'   code that have both; evens out frequent codes).
#' @param max_codes Show at most this many codes (the most frequent ones).
#' @param file Optional path: write the SVG there instead of returning it.
#' @param ... Arguments for [qda_cooccurrence()] (e.g. `unit`, `level`).
#' @return The SVG as an HTML object (printing shows it in the RStudio
#'   Viewer), or invisibly `file`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Motivation"); qda_code_add("Team")
#' qda_code(1, "Career path", segment = 5); qda_code(1, "Motivation", segment = 5)
#' qda_code(1, "Motivation", segment = 7); qda_code(1, "Team", segment = 7)
#' svg <- qda_plot_cooccurrence()
#' qda_plot_cooccurrence(file = tempfile(fileext = ".svg"))
#' qda_close()
qda_plot_cooccurrence <- function(x = NULL, measure = c("n", "jaccard"), max_codes = 30,
                                  file = NULL, ...) {
  .check_path(file, null_ok = TRUE, argument = "file"); .check_number(max_codes, "max_codes")
  max_codes <- max(0, as.numeric(max_codes))   # "9" as text was compared as text (ST-105)
  measure <- match.arg(measure)
  if (is.null(x)) x <- qda_cooccurrence(...)
  .check_cooccurrence(x, "qda_plot_cooccurrence(source = 1)")
  codes <- attr(x, "codes"); info <- attr(x, "info")
  if (measure == "jaccard" && identical(info$unit, "overlap")) measure <- "n"
  if (!is.null(codes) && nrow(codes) > max_codes) {
    keep <- sort(order(-codes$n)[seq_len(max_codes)])
    codes <- codes[keep, , drop = FALSE]
  }
  n_codes <- if (is.null(codes)) 0L else nrow(codes)
  title <- .t("Code-\u00dcberschneidungen")
  if (n_codes < 2) {
    return(.svg_out(.svg_doc(420, 40, sprintf('<text x="0" y="24" class="muted">%s</text>',
                                              .svg_esc(.t("Zu wenige Codes f\u00fcr eine Matrix."))), title), file, x))
  }
  values <- matrix(0, n_codes, n_codes); counts <- matrix(0L, n_codes, n_codes)
  index_a <- match(x$code_a, codes$code); index_b <- match(x$code_b, codes$code)
  in_plot <- !is.na(index_a) & !is.na(index_b)
  measure_values <- if (measure == "n") x$n else x$jaccard
  for (pair in which(in_plot)) {
    values[index_a[pair], index_b[pair]] <- values[index_b[pair], index_a[pair]] <- measure_values[pair]
    counts[index_a[pair], index_b[pair]] <- counts[index_b[pair], index_a[pair]] <- x$n[pair]
  }
  max_value <- max(values, na.rm = TRUE)
  labels <- paste0(strrep("\u2002", pmax(0L, codes$depth - 1L)), .svg_short(codes$label, 26))
  cell_size <- 26; gap <- 2
  label_width <- .svg_text_width(labels) + 22                       # row labels + swatch
  top_margin <- ceiling(.svg_text_width(labels) * 0.72) + 16       # column labels at -45 degrees
  row_positions <- 2:n_codes; col_positions <- 1:(n_codes - 1)
  x0 <- label_width; y0 <- top_margin
  total_width <- x0 + length(col_positions) * cell_size + top_margin
  total_height <- y0 + length(row_positions) * cell_size + 8   # room for the rotated labels
  unit_label <- switch(info$unit, segment = .t("Segmente"), document = .t("Dokumente"),
                       overlap = .t("\u00fcberlappende Codings"))
  # cell_marks(): SVG of one matrix cell at (cx, cy): the shaded square with
  # tooltip (clickable when the codes co-occur) and, if they do, the number
  cell_marks <- function(row_position, col_position, cx, cy) {
    value <- values[row_position, col_position]; step <- .viz_step(value, max_value)
    count <- counts[row_position, col_position]
    tooltip <- sprintf(.t("%s \u00d7 %s: %d %s gemeinsam"), codes$code[row_position], codes$code[col_position],
                       count, unit_label)
    if (measure == "jaccard" && count > 0) tooltip <- paste0(tooltip, sprintf(" (Jaccard %.2f)", value))
    click <- if (count > 0) {
      sprintf(' data-a="%s" data-b="%s"', .svg_esc(codes$code[row_position]), .svg_esc(codes$code[col_position]))
    } else ""
    cell <- sprintf('<rect class="q%d" x="%.1f" y="%.1f" width="%d" height="%d" rx="3"%s><title>%s</title></rect>',
                    step, cx + gap / 2, cy + gap / 2, cell_size - gap, cell_size - gap, click, .svg_esc(tooltip))
    if (count == 0) return(cell)
    cell_label <- if (measure == "n") as.character(count) else sub("^0", "", sprintf("%.2f", value))
    c(cell, sprintf('<text class="val %s" x="%.1f" y="%.1f" text-anchor="middle">%s</text>',
                    if (step >= 4) "hi" else "lo", cx + cell_size / 2, cy + cell_size / 2 + 3.5, cell_label))
  }
  marks <- character()
  # column labels (rotated) with swatches
  for (column in seq_along(col_positions)) {
    cx <- x0 + (column - 1) * cell_size + cell_size / 2
    marks <- c(marks, sprintf('<g transform="translate(%.1f,%.1f) rotate(-45)"><rect x="0" y="-5" width="9" height="9" rx="2" fill="%s"/><text x="13" y="3">%s</text></g>',
                              cx, y0 - 6, .svg_esc(codes$color[col_positions[column]]),
                              .svg_esc(labels[col_positions[column]])))
  }
  for (row in seq_along(row_positions)) {
    row_position <- row_positions[row]; cy <- y0 + (row - 1) * cell_size
    marks <- c(marks, sprintf('<rect x="4" y="%.1f" width="9" height="9" rx="2" fill="%s"/><text x="18" y="%.1f">%s</text>',
                              cy + cell_size / 2 - 5, .svg_esc(codes$color[row_position]), cy + cell_size / 2 + 4,
                              .svg_esc(labels[row_position])))
    for (column in seq_len(min(row, length(col_positions)))) {
      marks <- c(marks, cell_marks(row_position, col_positions[column], x0 + (column - 1) * cell_size, cy))
    }
  }
  desc <- sprintf(.t("%d Codes; Zahl = %s; dunkler = h\u00e4ufiger gemeinsam."), n_codes,
                  if (measure == "n") unit_label else .t("Jaccard-Index"))
  .svg_out(.svg_doc(total_width, total_height, marks, title, desc), file, x)
}
