# jellyqda :: cooccurrence.R -- code co-occurrence ("code overlaps")
#
#   qda_cooccurrence()           which codes occur together, how often
#   qda_cooccurrence_passages()  the passages where two codes occur together
#
# "Together" depends on `unit`:
#   * "segment"  (default) both codes in the same segment (e.g. speaker turn)
#   * "document" both codes somewhere in the same document
#   * "overlap"  the two codings overlap in the text (share characters)
# Units and categories come from R/units.R (shared with intercoder agreement).
# The plots built on these numbers are in R/plot_cooccurrence.R (heatmap)
# and R/plot_network.R (code network).

#' Resolve a code argument for unit-based analyses to its category (path, or
#' top-level path with level = "top"). Accepts a path or a unique label.
#' @param code code path or label
#' @param code_tree code table from .code_categories()
#' @param level "code" or "top"
#' @return one category key (character); stops if no or several codes match
#' @noRd
.resolve_category <- function(code, code_tree, level) {
  .check_one(code, "code")
  code <- as.character(code)
  category_keys <- if (level == "top") code_tree$root_path else code_tree$path
  key_row <- .match_paths(code, category_keys)   # R/codes.R
  if (!is.na(key_row)) return(category_keys[key_row])
  path_row <- .match_paths(code, code_tree$path)
  if (!is.na(path_row)) return(.category_of(code_tree, code_tree$id[path_row], level))
  matches <- code_tree$id[.is_label(code_tree$label, code)]
  if (length(matches) == 1) return(.category_of(code_tree, matches, level))
  if (length(matches) > 1) stop(sprintf("'%s' matches several codes; use the path.", code), call. = FALSE)
  stop(sprintf("No code found for '%s'.", code), call. = FALSE)
}

#' The data behind co-occurrence: documents, units, categories, matrix.
#' @param unit "segment", "document" or "overlap"
#' @param level "code" or "top"
#' @param source optional documents (ids or names)
#' @param min_overlap characters a coding must share with a unit
#' @return list(src = documents, tr = code tree, cd = codings with sid/cat,
#'   cats = categories in use, units = units (NULL for "overlap"),
#'   M = logical unit x category matrix (NULL for "overlap"))
#' @noRd
.cooc_build <- function(unit, level, source, min_overlap) {
  con <- qda_con()
  sources <- DBI::dbGetQuery(con, "SELECT id, name, frozen_text FROM sources ORDER BY id")
  sources$frozen_text <- .mark_utf8(sources$frozen_text); sources$name <- .mark_utf8(sources$name)
  if (!is.null(source)) {
    source_ids <- vapply(source, function(source_arg) .resolve_source(source_arg)$id, numeric(1))
    sources <- sources[sources$id %in% source_ids, , drop = FALSE]
  }
  code_tree <- .code_categories()
  codings <- DBI::dbGetQuery(con, "SELECT id, source_id, code_id, start, end FROM codings ORDER BY source_id, start")
  codings <- codings[codings$source_id %in% sources$id, , drop = FALSE]
  codings$sid <- codings$source_id
  codings$cat <- .category_of(code_tree, codings$code_id, level)
  codings <- codings[!is.na(codings$cat), , drop = FALSE]
  category_keys <- unique(if (level == "top") code_tree$root_path else code_tree$path)
  categories <- category_keys[category_keys %in% codings$cat]
  units <- if (unit == "overlap") NULL else .units_for(sources, unit)
  unit_marks <- if (unit == "overlap") NULL else .mark_units(units, codings, categories,
                                                             max(1L, as.integer(min_overlap)))
  list(src = sources, tr = code_tree, cd = codings, cats = categories, units = units, M = unit_marks)
}

#' Pairs of codings that overlap (same document, at least `min_overlap`
#' shared characters, different categories).
#' @param codings data.frame with sid, start, end, cat
#' @return two-column integer matrix of row numbers in `codings`
#' @noRd
.cooc_overlap_pairs <- function(codings, min_overlap = 1L) {
  pairs <- list()
  for (source_id in unique(codings$sid)) {
    rows <- which(codings$sid == source_id)
    if (length(rows) < 2) next
    rows <- rows[order(codings$start[rows])]
    for (position in seq_along(rows)[-length(rows)]) {
      current <- rows[position]; later <- rows[(position + 1):length(rows)]
      later <- later[codings$start[later] <= codings$end[current]]          # sorted by start
      if (!length(later)) next
      overlap <- pmin(codings$end[current], codings$end[later]) -
        pmax(codings$start[current], codings$start[later]) + 1L
      later <- later[overlap >= min_overlap & codings$cat[later] != codings$cat[current]]
      if (length(later)) pairs[[length(pairs) + 1]] <- cbind(current, later)
    }
  }
  if (length(pairs) == 0) return(matrix(integer(), ncol = 2))
  do.call(rbind, pairs)
}

#' Code co-occurrence: which codes appear together, and how often
#'
#' Counts for every pair of codes how often they appear **together**: in the
#' same segment (default, e.g. the same speaker turn), in the same document,
#' or as overlapping codings. Typical questions: which themes are talked
#' about together? Which categories are hard to tell apart (they are always
#' coded together)? The result is the basis of the heatmap
#' ([qda_plot_cooccurrence()]) and the code network ([qda_plot_network()]).
#'
#' @param unit `"segment"` (both codes in the same segment), `"document"`
#'   (somewhere in the same document) or `"overlap"` (the codings share
#'   text).
#' @param level `"code"` (every code and subcode) or `"top"` (code families:
#'   a code together with its subcodes).
#' @param source Optional documents (ids or names); default all.
#' @param min_overlap Minimum number of characters a coding must overlap a
#'   unit (or, with `unit = "overlap"`, the other coding).
#' @return A tibble with one row per pair of codes that occur together,
#'   most frequent first: `code_a`, `code_b` (paths), `n` (units -- or, with
#'   `unit = "overlap"`, pairs of codings -- with both), `n_a`, `n_b` (units
#'   with each code, or its number of codings), `jaccard` (`n / (n_a + n_b -
#'   n)`: 1 = always together; `NA` for `unit = "overlap"`). Attribute
#'   `"codes"`: one row per code (`code`, `label`, `depth`, `color`, `n`);
#'   attribute `"info"`: unit, level, number of units and documents.
#' @seealso [qda_cooccurrence_passages()], [qda_plot_cooccurrence()],
#'   [qda_plot_network()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Motivation"); qda_code_add("Team")
#' qda_code(1, "Career path", segment = 5)
#' qda_code(1, "Motivation", start = 300, end = 420)
#' qda_code(1, "Motivation", segment = 7)
#' qda_code(1, "Team", segment = 7)
#' qda_cooccurrence()
#' qda_cooccurrence(unit = "overlap")
#' qda_close()
qda_cooccurrence <- function(unit = c("segment", "document", "overlap"), level = c("code", "top"),
                             source = NULL, min_overlap = 1L) {
  unit <- match.arg(unit); level <- match.arg(level)
  basis <- .cooc_build(unit, level, source, min_overlap)
  categories <- basis$cats; n_categories <- length(categories)
  if (unit == "overlap") {
    n_per_category <- vapply(categories, function(category) sum(basis$cd$cat == category), integer(1),
                             USE.NAMES = FALSE)
    counts <- matrix(0L, n_categories, n_categories)
    pairs_overlap <- .cooc_overlap_pairs(basis$cd, max(1L, as.integer(min_overlap)))
    if (nrow(pairs_overlap)) {
      first <- match(basis$cd$cat[pairs_overlap[, 1]], categories)
      second <- match(basis$cd$cat[pairs_overlap[, 2]], categories)
      for (pair in seq_along(first)) {
        counts[first[pair], second[pair]] <- counts[first[pair], second[pair]] + 1L
        counts[second[pair], first[pair]] <- counts[second[pair], first[pair]] + 1L
      }
    }
    n_units <- NA_integer_
  } else {
    counts <- if (n_categories) crossprod(basis$M * 1L) else matrix(0L, 0, 0)
    storage.mode(counts) <- "integer"
    n_per_category <- if (n_categories) diag(counts) else integer()
    n_units <- nrow(basis$units)
  }
  pairs <- if (n_categories > 1) which(upper.tri(counts) & counts > 0, arr.ind = TRUE) else matrix(integer(), ncol = 2)
  n_both <- counts[pairs]; n_a <- n_per_category[pairs[, 1]]; n_b <- n_per_category[pairs[, 2]]
  result <- tibble::tibble(code_a = categories[pairs[, 1]], code_b = categories[pairs[, 2]], n = as.integer(n_both),
                           n_a = as.integer(n_a), n_b = as.integer(n_b),
                           jaccard = if (unit == "overlap") rep(NA_real_, length(n_both))
                                     else n_both / (n_a + n_b - n_both))
  result <- result[order(-result$n, match(result$code_a, categories), match(result$code_b, categories)), , drop = FALSE]
  code_tree <- basis$tr; category_keys <- if (level == "top") code_tree$root_path else code_tree$path
  code_rows <- match(categories, category_keys)
  attr(result, "codes") <- tibble::tibble(code = categories, label = code_tree$label[code_rows],
                                          depth = if (level == "top") rep(1L, n_categories)
                                                  else code_tree$depth[code_rows],
                                          color = code_tree$root_color[code_rows], n = as.integer(n_per_category))
  attr(result, "info") <- list(unit = unit, level = level, units = n_units, documents = nrow(basis$src),
                               min_overlap = max(1L, as.integer(min_overlap)))
  result
}

#' The passages where two codes occur together
#'
#' The units (segments or documents) that contain both codes -- or, with
#' `unit = "overlap"`, the stretches of text where codings of the two codes
#' overlap. This is what you read after spotting a pair in
#' [qda_cooccurrence()], the heatmap or the network.
#'
#' @inheritParams qda_cooccurrence
#' @param code_a,code_b Code paths (e.g. `"Career path / Small company"`) or
#'   unique labels; with `level = "top"` the top-level codes.
#' @return A tibble: `source_id`, `source`, `segment`, `start`, `end`,
#'   `text`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Motivation"); qda_code_add("Team")
#' qda_code(1, "Motivation", segment = 7)
#' qda_code(1, "Team", segment = 7)
#' qda_cooccurrence_passages("Motivation", "Team")
#' qda_close()
qda_cooccurrence_passages <- function(code_a, code_b, unit = c("segment", "document", "overlap"),
                                      level = c("code", "top"), source = NULL, min_overlap = 1L) {
  unit <- match.arg(unit); level <- match.arg(level)
  basis <- .cooc_build(unit, level, source, min_overlap)
  category_a <- .resolve_category(code_a, basis$tr, level); category_b <- .resolve_category(code_b, basis$tr, level)
  text_of <- function(source_ids) basis$src$frozen_text[match(source_ids, basis$src$id)]
  empty <- tibble::tibble(source_id = integer(), source = character(), segment = integer(),
                          start = integer(), end = integer(), text = character())
  if (unit == "overlap") {
    codings <- basis$cd[basis$cd$cat %in% c(category_a, category_b), , drop = FALSE]
    pairs <- .cooc_overlap_pairs(codings, max(1L, as.integer(min_overlap)))
    if (nrow(pairs) == 0) return(empty)
    starts <- pmax(codings$start[pairs[, 1]], codings$start[pairs[, 2]])
    ends <- pmin(codings$end[pairs[, 1]], codings$end[pairs[, 2]])
    source_ids <- codings$sid[pairs[, 1]]
    result <- tibble::tibble(source_id = as.integer(source_ids),
                             source = basis$src$name[match(source_ids, basis$src$id)],
                             segment = NA_integer_, start = as.integer(starts), end = as.integer(ends))
  } else {
    if (!all(c(category_a, category_b) %in% basis$cats)) return(empty)
    both <- which(basis$M[, match(category_a, basis$cats)] & basis$M[, match(category_b, basis$cats)])
    if (length(both) == 0) return(empty)
    both_units <- basis$units[both, , drop = FALSE]
    result <- tibble::tibble(source_id = as.integer(both_units$source_id), source = both_units$source,
                             segment = as.integer(both_units$segment), start = as.integer(both_units$start),
                             end = as.integer(both_units$end))
  }
  result$text <- .substring_or_empty(text_of(result$source_id), result$start, result$end)
  result[order(result$source_id, result$start), , drop = FALSE]
}
