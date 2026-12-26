# jellyqda :: cases_data.R -- which codings belong to which case
#
# Internal helpers for everything that counts or filters by case
# (qda_case_matrix(unit = "case"), qda_query(case = ...), export, report):
#   .case_ranges()   every case as character ranges (a whole document =
#                    1 .. length of the text)
#   .coding_cases()  pairs (coding, case): a coding belongs to a case when it
#                    overlaps one of the case's ranges by >= min_overlap chars
# A coding can belong to several cases (e.g. a passage both speakers share).

#' All cases as ranges: case_id, case, source_id, start, end.
#' @param case_ids optional case ids to keep (NULL = all cases)
#' @return data.frame, one row per member; whole documents get 1 .. text length
#' @noRd
.case_ranges <- function(case_ids = NULL) {
  members <- DBI::dbGetQuery(qda_con(), "SELECT m.case_id, c.name AS case_name, m.source_id, m.start, m.end
                                   FROM case_members m JOIN cases c ON c.id = m.case_id ORDER BY m.case_id, m.source_id, m.start")
  if (!is.null(case_ids)) members <- members[members$case_id %in% case_ids, , drop = FALSE]
  is_whole <- is.na(members$start)
  if (any(is_whole)) {
    text_lengths <- nchar(.frozen_texts(members$source_id[is_whole]), type = "chars")
    members$start[is_whole] <- 1L; members$end[is_whole] <- text_lengths
  }
  data.frame(case_id = as.integer(members$case_id), case = .mark_utf8(members$case_name),
             source_id = as.integer(members$source_id),
             start = as.integer(members$start), end = as.integer(members$end), stringsAsFactors = FALSE)
}

#' Which coding lies in which case.
#' @param codings data.frame with source_id, start, end
#' @param min_overlap characters a coding must share with a case range
#' @param ranges case ranges from .case_ranges()
#' @return data.frame of unique pairs: `i` (row number in `codings`), `case_id`
#' @noRd
.coding_cases <- function(codings, min_overlap = 1L, ranges = .case_ranges()) {
  empty <- data.frame(i = integer(), case_id = integer())
  if (nrow(codings) == 0 || nrow(ranges) == 0) return(empty)
  pairs <- lapply(seq_len(nrow(ranges)), function(range_row) {
    case_range <- ranges[range_row, ]
    overlap <- pmin(codings$end, case_range$end) - pmax(codings$start, case_range$start) + 1L
    coding_rows <- which(codings$source_id == case_range$source_id & overlap >= min_overlap)
    if (length(coding_rows)) data.frame(i = coding_rows, case_id = case_range$case_id) else NULL
  })
  pairs <- do.call(rbind, pairs)
  if (is.null(pairs)) empty else unique(pairs)
}

#' Does a passage (source_id, start, end) lie in one of the cases? (vectorised)
#' @return logical vector, one value per passage
#' @noRd
.in_cases <- function(source_id, start, end, case_ids, min_overlap = 1L) {
  ranges <- .case_ranges(case_ids)
  inside <- logical(length(source_id))
  for (range_row in seq_len(nrow(ranges))) {
    overlap <- pmin(end, ranges$end[range_row]) - pmax(start, ranges$start[range_row]) + 1L
    inside <- inside | (source_id == ranges$source_id[range_row] & overlap >= min_overlap)
  }
  inside
}

#' Cases as one flat table (export, report): one row per member with the
#' case variables as columns.
#' @noRd
.cases_table <- function() {
  cases <- qda_cases()
  variables <- attr(cases, "variables")   # column name -> variable
  # a variable called "case" or "source" gets a column of its own, too (A-19)
  column_names <- .group_column_names(c("case", "description", "source", "start", "end"), variables)
  rows <- lapply(seq_len(nrow(cases)), function(row) {
    members <- qda_case_members(cases$id[row])
    if (nrow(members) == 0) members <- tibble::tibble(source = NA_character_, start = NA_integer_, end = NA_integer_)
    case_rows <- tibble::tibble(case = cases$name[row], description = cases$description[row], source = members$source,
                                start = members$start, end = members$end)
    for (k in seq_along(variables)) case_rows[[column_names[k]]] <- cases[[names(variables)[k]]][row]
    case_rows
  })
  if (length(rows)) do.call(rbind, rows) else tibble::tibble(case = character(), description = character(),
                                                             source = character(), start = integer(), end = integer())
}
