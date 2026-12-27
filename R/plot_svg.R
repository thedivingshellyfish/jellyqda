# jellyqda :: plot_svg.R -- shared helpers for the SVG graphics
#
# All graphics (plot_cooccurrence.R, plot_portrait.R, plot_network.R) are
# plain SVG written by R: no extra packages, no JavaScript library, works
# offline in the RStudio Viewer, in the app and in the printable report.
# Every mark carries a <title> (native hover tooltip) and data-* attributes
# that the app uses for clicks (inst/app/www/js/18-visuals.js).
#
# Colour: code identity = colour of the code family (as everywhere in
# jellyqda), always together with the code name; magnitude = one blue ramp,
# light -> dark (7 steps), with its own steps for dark mode.

# XML namespace of SVG: an identifier, never fetched (needed so that a saved
# .svg file opens as a graphic). The offline test allows exactly this string.
.SVG_NS <- "http://www.w3.org/2000/svg"

# Sequential blue ramp, light mode (low -> high) and dark mode (low -> high).
.VIZ_SEQ_LIGHT <- c("#cce3fd", "#9dc8f7", "#6aabf1", "#338ced", "#2370cd", "#1757ac", "#0e3d7e")
.VIZ_SEQ_DARK  <- c("#16324f", "#1b4f8a", "#1f64b4", "#2f80dc", "#5a9ded", "#8cbcf4", "#c4defb")

#' Step (1..7) of a value on the sequential ramp; 0 = value 0 / NA.
#' @param values numeric vector
#' @param max_value the value of step 7
#' @return integer vector of steps 0..7
#' @noRd
.viz_step <- function(values, max_value) {
  steps <- integer(length(values))
  positive <- !is.na(values) & values > 0 & is.finite(max_value) & max_value > 0
  steps[positive] <- pmin(7L, pmax(1L, as.integer(ceiling(7 * values[positive] / max_value))))
  steps
}

#' Stylesheet for the graphics (light + dark mode of the app).
#' @return one CSS string
#' @noRd
.viz_css <- function() {
  light <- paste(sprintf(".jqv .q%d{fill:%s}", 1:7, .VIZ_SEQ_LIGHT), collapse = "")
  dark <- paste(sprintf("[data-bs-theme=\"dark\"] .jqv .q%d{fill:%s}", 1:7, .VIZ_SEQ_DARK), collapse = "")
  paste0(
    ".jqv{font-family:system-ui,-apple-system,'Segoe UI',sans-serif}",
    ".jqv text{fill:#2b3440;font-size:11px}",
    ".jqv .muted{fill:#5d6875}",
    ".jqv .q0{fill:#f1f3f6}",
    ".jqv .none{fill:#e4e8ed}",
    ".jqv .val{font-size:10px;font-variant-numeric:tabular-nums;pointer-events:none}",
    ".jqv .val.hi{fill:#ffffff}",          # number on a dark cell (light mode)
    ".jqv .edge{stroke:#8a96a3;stroke-opacity:.55;stroke-linecap:round}",
    ".jqv .node{stroke:#ffffff;stroke-width:2}",
    ".jqv [data-a]:hover,.jqv [data-jump]:hover{opacity:.75;cursor:pointer}",
    ".jqv .edge[data-a]:hover{stroke-opacity:1;stroke:#2370cd}",
    light,
    "[data-bs-theme=\"dark\"] .jqv text{fill:#e3e7ec}",
    "[data-bs-theme=\"dark\"] .jqv .muted{fill:#a9b3bf}",
    "[data-bs-theme=\"dark\"] .jqv .q0{fill:#242b33}",
    "[data-bs-theme=\"dark\"] .jqv .none{fill:#323b45}",
    # dark mode: the ramp runs dark -> light, so high values need dark numbers
    "[data-bs-theme=\"dark\"] .jqv .val{fill:#e3e7ec}",
    "[data-bs-theme=\"dark\"] .jqv .val.hi{fill:#0e1a26}",
    "[data-bs-theme=\"dark\"] .jqv .edge{stroke:#7d8894}",
    "[data-bs-theme=\"dark\"] .jqv .node{stroke:#1b2128}",
    dark)
}

#' Escape text for SVG (also for attribute values).
#' @param text character vector
#' @return escaped character vector
#' @noRd
.svg_esc <- function(text) htmltools::htmlEscape(.drop_control_chars(text), attribute = TRUE)

#' Shorten labels for axes ("..." at the end).
#' @param text character vector
#' @param max_chars longest label kept as is
#' @return character vector of at most `max_chars` characters each
#' @noRd
.svg_short <- function(text, max_chars = 28) ifelse(nchar(text) > max_chars, paste0(substr(text, 1, max_chars - 1), "\u2026"), text)

#' Approximate width of the longest text in pixels (11px system font).
#' @param text character vector
#' @param px_per_char average width of a character
#' @return one whole number of pixels
#' @noRd
.svg_text_width <- function(text, px_per_char = 6.3) ceiling(max(c(0, nchar(text))) * px_per_char)

#' Assemble a complete <svg> element.
#' @param width,height size in pixels
#' @param body SVG marks (character vector)
#' @param title accessible name and tooltip
#' @param desc longer description
#' @return one SVG string
#' @noRd
.svg_doc <- function(width, height, body, title, desc = "") {
  sprintf(paste0('<svg class="jqv" xmlns="%s" width="%d" height="%d" ',
                 'viewBox="0 0 %d %d" role="img" aria-label="%s"><title>%s</title><desc>%s</desc>',
                 '<style>%s</style>%s</svg>'),
          .SVG_NS, as.integer(width), as.integer(height), as.integer(width), as.integer(height),
          .svg_esc(title), .svg_esc(title), .svg_esc(desc), .viz_css(), paste(body, collapse = ""))
}

#' Legend for code families: swatch + name, wrapped into rows.
#' @param labels,colors names and colours of the families
#' @param x0,y0 top left corner
#' @param width available width
#' @return list(svg = character, height = numeric)
#' @noRd
.svg_legend <- function(labels, colors, x0, y0, width) {
  if (length(labels) == 0) return(list(svg = "", height = 0))
  x_pos <- x0; y_pos <- y0; marks <- character()
  for (item in seq_along(labels)) {
    item_width <- 18 + .svg_text_width(labels[item]) + 16
    if (x_pos + item_width > x0 + width && x_pos > x0) { x_pos <- x0; y_pos <- y_pos + 18 }
    marks <- c(marks, sprintf('<rect x="%.1f" y="%.1f" width="11" height="11" rx="3" fill="%s"/><text x="%.1f" y="%.1f">%s</text>',
                          x_pos, y_pos, .svg_esc(colors[item]), x_pos + 16, y_pos + 9.5, .svg_esc(labels[item])))
    x_pos <- x_pos + item_width
  }
  list(svg = paste(marks, collapse = ""), height = y_pos - y0 + 18)
}

#' Stop if `x` is not the result of qda_cooccurrence(): anything else gave a graphic
#' that says "too few codes", even in a project full of codings (ST-91).
#' In: `x`, `example` (the call for one document, shown in the message).
#' @noRd
.check_cooccurrence <- function(x, example) {
  if (!is.data.frame(x) || !all(c("code_a", "code_b", "n") %in% names(x)) || is.null(attr(x, "codes"))) {
    stop("`x` must be the result of qda_cooccurrence(); for one document: ", example, ".", call. = FALSE)
  }
}

#' Return value of the qda_plot_*() functions: the SVG, shown in the RStudio
#' Viewer when printed, or written to `file`.
#' @param svg SVG string
#' @param file optional path
#' @param data table behind the graphic
#' @return invisibly `file`, or an htmltools object with attribute "data"
#' @noRd
.svg_out <- function(svg, file = NULL, data = NULL) {
  if (!is.null(file)) {
    if (dir.exists(file)) stop(sprintf("`file` is a folder, not a file: %s", file), call. = FALSE)
    # a missing folder is created, as in qda_export() (ST-91)
    dir.create(dirname(file), recursive = TRUE, showWarnings = FALSE)
    writeLines(enc2utf8(svg), file, useBytes = TRUE)
    return(invisible(file))
  }
  widget <- htmltools::browsable(htmltools::HTML(svg))
  attr(widget, "data") <- data
  widget
}
