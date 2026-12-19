# jellyqda :: units.R -- units of analysis, shared by several analyses
#
# A unit of analysis is a range of a document: a segment (e.g. a speaker
# turn, see segments.R) or the whole document. Analyses that ask "is code X
# present in this unit?" build a logical matrix units x categories here:
#   * intercoder agreement (intercoder_data.R): one matrix per coder,
#   * code co-occurrence (cooccurrence.R): codes appearing in the same unit.
# A category is a code path ("Parent / Child") or, with level = "top", the
# path of the top-level code (the whole code family).

#' Units of analysis for some documents.
#' @param sources data frame with id, name, frozen_text (one row per document)
#' @param unit "segment" or "document"
#' @return data.frame source_id, source, segment, start, end (segments of one
#'   document in text order, not overlapping)
#' @noRd
.units_for <- function(sources, unit = c("segment", "document")) {
  unit <- match.arg(unit)
  empty <- data.frame(source_id = integer(), source = character(), segment = integer(),
                      start = integer(), end = integer(), stringsAsFactors = FALSE)
  if (nrow(sources) == 0) return(empty)
  # stored segments of all documents in one query (instead of loading every
  # text again per document); documents without stored segments use the
  # automatic blank-line segments of the text we already have
  stored_segments <- if (unit == "segment") DBI::dbGetQuery(qda_con(), sprintf(
    "SELECT source_id, start, end FROM segments WHERE source_id IN (%s) ORDER BY source_id, start",
    paste(as.integer(sources$id), collapse = ","))) else NULL
  units <- lapply(seq_len(nrow(sources)), function(i) {
    if (unit == "document") {
      text_length <- nchar(sources$frozen_text[i], type = "chars")
      if (is.na(text_length) || text_length == 0) return(NULL)
      return(data.frame(source_id = sources$id[i], source = sources$name[i], segment = NA_integer_,
                        start = 1L, end = text_length, stringsAsFactors = FALSE))
    }
    stored_of_source <- stored_segments[stored_segments$source_id == sources$id[i], , drop = FALSE]
    segments <- if (nrow(stored_of_source)) {
      data.frame(segment = seq_len(nrow(stored_of_source)), start = stored_of_source$start,
                 end = stored_of_source$end)
    } else .segments_of(sources$frozen_text[i])
    if (nrow(segments) == 0) return(NULL)
    data.frame(source_id = rep(sources$id[i], nrow(segments)), source = rep(sources$name[i], nrow(segments)),
               segment = segments$segment, start = segments$start, end = segments$end, stringsAsFactors = FALSE)
  })
  units <- do.call(rbind, units)
  if (is.null(units)) empty else units
}

#' Logical matrix units x categories: TRUE where a coding of the category
#' overlaps the unit by at least `min_overlap` characters.
#' @param units from .units_for()
#' @param codings data frame with sid (source id of the unit), start, end, cat
#' @param categories character vector of categories (the columns)
#' @param min_overlap characters a coding must share with a unit
#' @return logical matrix, one row per unit, one column per category
#' @noRd
.mark_units <- function(units, codings, categories, min_overlap = 1L) {
  present <- matrix(FALSE, nrow(units), length(categories))   # columns in the order of `cats`
  if (nrow(codings) == 0 || nrow(units) == 0 || length(categories) == 0) return(present)
  codings <- codings[codings$cat %in% categories, , drop = FALSE]
  category_column <- match(codings$cat, categories)
  # per document: units are sorted and do not overlap, so the units a coding
  # touches are found with findInterval() instead of comparing all units
  for (source_id in unique(codings$sid)) {
    unit_rows <- which(units$source_id == source_id)
    if (length(unit_rows) == 0) next
    unit_starts <- units$start[unit_rows]; unit_ends <- units$end[unit_rows]
    coding_rows <- which(codings$sid == source_id)
    first_unit <- findInterval(codings$start[coding_rows] - 1L, unit_ends) + 1L   # first unit ending at/after start
    last_unit <- findInterval(codings$end[coding_rows], unit_starts)                # last unit starting at/before end
    for (k in seq_along(coding_rows)) {
      if (first_unit[k] > last_unit[k]) next
      candidates <- first_unit[k]:last_unit[k]
      coding_row <- coding_rows[k]
      # characters the coding shares with each candidate unit
      overlap <- pmin(unit_ends[candidates], codings$end[coding_row]) -
        pmax(unit_starts[candidates], codings$start[coding_row]) + 1L
      hit_rows <- unit_rows[candidates[overlap >= min_overlap]]
      if (length(hit_rows)) present[hit_rows, category_column[coding_row]] <- TRUE
    }
  }
  present
}

#' Codes of the active project with path, root path, colours and depth (tree
#' order) -- the categories for unit-based analyses.
#' @noRd
.code_categories <- function() {
  codes <- DBI::dbGetQuery(qda_con(), "SELECT id, label, parent_id, color FROM codes ORDER BY id")
  codes$label <- .mark_utf8(codes$label)
  code_tree <- .code_tree(codes)
  code_tree$path <- .code_paths(code_tree)
  code_tree$root_path <- code_tree$path[match(code_tree$root_id, code_tree$id)]
  code_tree
}

#' Category of each code id: its path or the path of its top-level code.
#' In: `code_tree` (from .code_categories()), `code_ids`, `level` ("code" or
#' "top"). Out: one category per code id (NA for an unknown id).
#' @noRd
.category_of <- function(code_tree, code_ids, level = "code") {
  categories <- if (level == "top") code_tree$root_path else code_tree$path
  categories[match(code_ids, code_tree$id)]
}
