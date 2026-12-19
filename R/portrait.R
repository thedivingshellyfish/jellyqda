# jellyqda :: portrait.R -- qda_portrait(): the data of a document portrait
# (which codes in which segment, in text order). The strips are drawn by
# qda_plot_portrait() (R/plot_portrait.R) and shown in the app's graphics
# window and the report.

#' Document portrait: which codes appear where in a document
#'
#' Walks through every document segment by segment (in text order) and
#' lists the codes each segment contains. Drawn as a strip per document
#' ([qda_plot_portrait()]), this shows at a glance *where* in an interview a
#' theme comes up -- at the start, throughout, only at the end -- and makes
#' interviews comparable.
#'
#' @param source Optional documents (ids or names); default all.
#' @param level `"top"` (default: code families, one colour each) or
#'   `"code"` (every code and subcode).
#' @param min_overlap Minimum number of characters a coding must overlap a
#'   segment to count.
#' @return A tibble with one row per segment and code (segments without
#'   codes have `code = NA`): `source_id`, `source`, `segment`, `start`,
#'   `end`, `pos` (share of the document before the segment, 0--1),
#'   `width` (share of the document the segment takes), `code`, `color`.
#' @seealso [qda_plot_portrait()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Motivation")
#' qda_code(1, "Career path", segment = 3)
#' qda_code(1, "Motivation", segment = 7)
#' qda_portrait()
#' qda_close()
qda_portrait <- function(source = NULL, level = c("top", "code"), min_overlap = 1L) {
  level <- match.arg(level)
  con <- qda_con()
  sources <- DBI::dbGetQuery(con, "SELECT id, name, frozen_text FROM sources ORDER BY id")
  sources$frozen_text <- .mark_utf8(sources$frozen_text); sources$name <- .mark_utf8(sources$name)
  if (!is.null(source)) {
    source_ids <- vapply(source, function(source_arg) .resolve_source(source_arg)$id, numeric(1))
    sources <- sources[sources$id %in% source_ids, , drop = FALSE]
  }
  empty <- tibble::tibble(source_id = integer(), source = character(), segment = integer(),
                          start = integer(), end = integer(), pos = numeric(), width = numeric(),
                          code = character(), color = character())
  units <- .units_for(sources, "segment")
  if (nrow(units) == 0) return(empty)
  code_tree <- .code_categories()
  codings <- DBI::dbGetQuery(con, "SELECT source_id, code_id, start, end FROM codings")
  codings <- codings[codings$source_id %in% sources$id, , drop = FALSE]
  codings$sid <- codings$source_id
  codings$cat <- .category_of(code_tree, codings$code_id, level)
  category_keys <- unique(if (level == "top") code_tree$root_path else code_tree$path)
  categories <- category_keys[category_keys %in% codings$cat]
  unit_marks <- .mark_units(units, codings, categories, max(1L, as.integer(min_overlap)))
  # position along the document: characters before the segment / all characters
  text_lengths <- nchar(sources$frozen_text, type = "chars")[match(units$source_id, sources$id)]
  position <- (units$start - 1) / text_lengths
  width <- (units$end - units$start + 1) / text_lengths
  category_colors <- code_tree$root_color[match(categories,
                                                if (level == "top") code_tree$root_path else code_tree$path)]
  # one row per (segment, code) plus one row per uncoded segment -- vectorised
  coded <- if (length(categories)) which(unit_marks, arr.ind = TRUE) else matrix(integer(), ncol = 2)
  uncoded <- which(if (length(categories)) rowSums(unit_marks) == 0 else rep(TRUE, nrow(units)))
  cells <- data.frame(i = c(coded[, 1], uncoded), j = c(coded[, 2], rep(NA_integer_, length(uncoded))))
  cells <- cells[order(cells$i, cells$j), , drop = FALSE]
  cells$code <- categories[cells$j]; cells$color <- category_colors[cells$j]
  cell_units <- units[cells$i, , drop = FALSE]
  tibble::tibble(source_id = as.integer(cell_units$source_id), source = cell_units$source,
                 segment = as.integer(cell_units$segment),
                 start = as.integer(cell_units$start), end = as.integer(cell_units$end), pos = position[cells$i],
                 width = width[cells$i], code = cells$code, color = cells$color)
}
