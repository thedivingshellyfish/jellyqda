# jellyqda :: plot_network.R -- qda_plot_network(): codes as nodes, lines
# for co-occurrence (data: qda_cooccurrence(), R/cooccurrence.R).
# Layout "circle" (default: codes in tree order around a circle, code
# families next to each other, deterministic, good for print) or "force" (a
# small Fruchterman-Reingold layout: related codes move together).
# SVG helpers in R/plot_svg.R.

#' Positions of the nodes, in a unit square [0, 1] x [0, 1].
#' @param n_nodes number of nodes
#' @param edges data.frame a, b (node numbers), w (weight)
#' @param layout "circle" or "force"
#' @param iterations steps of the force layout
#' @return numeric matrix n_nodes x 2 (x, y)
#' @noRd
.net_layout <- function(n_nodes, edges, layout = "circle", iterations = 300) {
  angles <- -pi / 2 + 2 * pi * (seq_len(n_nodes) - 1) / max(1, n_nodes)
  positions <- cbind(0.5 + 0.5 * cos(angles), 0.5 + 0.5 * sin(angles))
  if (layout == "circle" || n_nodes < 3 || nrow(edges) == 0) return(positions)
  # Fruchterman-Reingold, started on the circle (deterministic)
  ideal_length <- sqrt(1 / n_nodes); temperature <- 0.1
  weights <- edges$w / max(edges$w)
  for (step in seq_len(iterations)) {
    displacement <- array(0, c(n_nodes, 2))
    dx <- outer(positions[, 1], positions[, 1], "-"); dy <- outer(positions[, 2], positions[, 2], "-")
    dist <- sqrt(dx^2 + dy^2) + 1e-6
    repulsion <- ideal_length^2 / dist; diag(repulsion) <- 0
    displacement[, 1] <- rowSums(dx / dist * repulsion); displacement[, 2] <- rowSums(dy / dist * repulsion)
    for (edge in seq_len(nrow(edges))) {
      from <- edges$a[edge]; to <- edges$b[edge]
      vx <- positions[from, 1] - positions[to, 1]; vy <- positions[from, 2] - positions[to, 2]
      distance <- sqrt(vx^2 + vy^2) + 1e-6
      attraction <- distance^2 / ideal_length * (0.3 + 0.7 * weights[edge])
      displacement[from, ] <- displacement[from, ] - c(vx, vy) / distance * attraction
      displacement[to, ] <- displacement[to, ] + c(vx, vy) / distance * attraction
    }
    shift_length <- sqrt(rowSums(displacement^2)) + 1e-9
    positions <- positions + displacement / shift_length * pmin(shift_length, temperature)
    temperature <- temperature * 0.985
  }
  rescale <- function(coords)
    if (diff(range(coords)) < 1e-9) rep(0.5, length(coords)) else (coords - min(coords)) / diff(range(coords))
  cbind(rescale(positions[, 1]), rescale(positions[, 2]))
}

#' Code network: codes as circles, lines for co-occurrence
#'
#' Draws [qda_cooccurrence()] as a network: every code is a circle (colour
#' of its code family, size = how often it was used), a line connects two
#' codes that occur together (thicker = more often). With `layout =
#' "circle"` the codes sit in code-tree order around a circle, so code
#' families stay next to each other; `layout = "force"` pulls related codes
#' together. Hovering shows the numbers; in the app a click on a line lists
#' the passages.
#'
#' @param x Result of [qda_cooccurrence()]; if `NULL` it is computed with
#'   `...`.
#' @param min_n Draw only lines for pairs that occur together at least this
#'   often.
#' @param layout `"circle"` or `"force"`.
#' @param size Width and height of the drawing area in pixels.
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
#' svg <- qda_plot_network()
#' svg <- qda_plot_network(layout = "force", level = "top")
#' qda_close()
qda_plot_network <- function(x = NULL, min_n = 1L, layout = c("circle", "force"), size = 560,
                             file = NULL, ...) {
  .check_path(file, null_ok = TRUE, argument = "file")
  .check_number(min_n, "min_n"); .check_number(size, "size")
  min_n <- as.numeric(min_n); size <- as.numeric(size)   # numbers, also as text ("560", ST-105)
  layout <- match.arg(layout)
  if (is.null(x)) x <- qda_cooccurrence(...)
  .check_cooccurrence(x, "qda_plot_network(source = 1)")
  codes <- attr(x, "codes"); info <- attr(x, "info")
  title <- .t("Code-Netzwerk")
  n_codes <- if (is.null(codes)) 0L else nrow(codes)
  if (n_codes < 2) {
    return(.svg_out(.svg_doc(420, 40, sprintf('<text x="0" y="24" class="muted">%s</text>',
                                              .svg_esc(.t("Zu wenige Codes f\u00fcr ein Netzwerk."))), title), file, x))
  }
  shown_pairs <- x[x$n >= max(1L, as.integer(min_n)), , drop = FALSE]
  edges <- data.frame(a = match(shown_pairs$code_a, codes$code), b = match(shown_pairs$code_b, codes$code),
                      w = shown_pairs$n)
  edges <- edges[!is.na(edges$a) & !is.na(edges$b), , drop = FALSE]
  positions <- .net_layout(n_codes, edges, layout)
  labels <- .svg_short(codes$label, 24)
  pad_x <- .svg_text_width(labels) + 24; pad_y <- 34
  total_width <- size + 2 * pad_x; total_height <- size + 2 * pad_y
  node_x <- pad_x + positions[, 1] * size; node_y <- pad_y + positions[, 2] * size
  max_n <- max(1, codes$n); max_weight <- if (nrow(edges)) max(edges$w) else 1
  radius <- 6 + 12 * sqrt(codes$n / max_n)
  unit_label <- switch(info$unit, segment = .t("Segmente"), document = .t("Dokumente"),
                       overlap = .t("\u00fcberlappende Codings"))
  marks <- character()
  edge_order <- order(edges$w)                       # thick lines on top
  for (edge in edge_order) {
    from <- edges$a[edge]; to <- edges$b[edge]
    tooltip <- sprintf(.t("%s \u2013 %s: %d %s gemeinsam"), codes$code[from], codes$code[to], edges$w[edge], unit_label)
    marks <- c(marks, sprintf('<line class="edge" x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke-width="%.1f" data-a="%s" data-b="%s"><title>%s</title></line>',
                              node_x[from], node_y[from], node_x[to], node_y[to], 1 + 7 * edges$w[edge] / max_weight,
                              .svg_esc(codes$code[from]), .svg_esc(codes$code[to]), .svg_esc(tooltip)))
  }
  for (node in seq_len(n_codes)) {
    tooltip <- sprintf(.t("%s: %d %s"), codes$code[node], codes$n[node], unit_label)
    marks <- c(marks, sprintf('<circle class="node" cx="%.1f" cy="%.1f" r="%.1f" fill="%s"%s><title>%s</title></circle>',
                              node_x[node], node_y[node], radius[node], .svg_esc(codes$color[node]), "",
                              .svg_esc(tooltip)))
    # label outside the node: to the right on the right half, to the left otherwise
    on_right <- positions[node, 1] >= 0.5
    marks <- c(marks, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s">%s</text>',
                              node_x[node] + (if (on_right) 1 else -1) * (radius[node] + 5), node_y[node] + 4,
                              if (on_right) "start" else "end", .svg_esc(labels[node])))
  }
  desc <- sprintf(.t("%d Codes, %d Verbindungen; Kreisgr\u00f6\u00dfe = H\u00e4ufigkeit, Linienst\u00e4rke = gemeinsam in %s."),
                  n_codes, nrow(edges), unit_label)
  .svg_out(.svg_doc(total_width, total_height, marks, title, desc), file, x)
}
