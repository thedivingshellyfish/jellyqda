# jellyqda :: query.R -- code queries ("complex coding retrieval")
#
#   qda_query()          passages that contain ALL of some codes, ANY of
#                        others and NONE of a third group -- optionally only
#                        in documents with certain variable values
#   qda_query_to_code()  code the hits with a (new) code; the codings and a
#                        newly created code are one undo step (ST-19)
#
# A passage is a unit of analysis (R/units.R): a segment (default, e.g. a
# speaker turn) or a whole document. A code counts with its subcodes unless
# subcodes = FALSE. `case` restricts the search to the passages of some
# cases (cases_data.R). The app shows this as the tab "Abfrage" in the analysis
# window (R/app_server_query.R).

#' Code ids a query term stands for: the code (path or unique label) and, if
#' `subcodes`, all codes below it.
#' @param term code path or unique label
#' @param code_tree code table from .code_categories() (id, path, label, ...)
#' @param subcodes TRUE to include all codes below the matched code
#' @return integer vector of code ids; stops if the term matches no or several codes
#' @noRd
.query_ids <- function(term, code_tree, subcodes) {
  term <- as.character(term)
  code_id <- code_tree$id[.is_label(code_tree$path, term)]
  if (length(code_id) == 0) code_id <- code_tree$id[.is_label(code_tree$label, term)]
  if (length(code_id) == 0) stop(sprintf("No code found for '%s'.", term), call. = FALSE)
  if (length(code_id) > 1) stop(sprintf("'%s' matches several codes; use the path.", term), call. = FALSE)
  if (isTRUE(subcodes)) .code_descendants(code_tree, code_id) else code_id
}

#' Find passages by a combination of codes (AND / OR / NOT)
#'
#' Lists every passage (segment or document) that contains **all** codes in
#' `all`, **at least one** code in `any` and **none** of the codes in
#' `none` -- for example "Workload and Leadership in the same speaker turn,
#' but not Family", only among documents with `role = "nurse"`. This answers
#' questions such as "how do participants talk about A when B comes up too?"
#' and compares subgroups.
#'
#' @param all,any,none Codes (paths such as `"Motivation / Meaning"` or
#'   unique labels). At least one of `all` or `any` is needed.
#' @param vars Optional filter on document variables: a named list, e.g.
#'   `list(role = "nurse")` or `list(role = c("nurse", "doctor"))`.
#' @param unit `"segment"` (codes in the same segment) or `"document"`.
#' @param subcodes Logical; a code also counts when one of its subcodes is
#'   coded (default `TRUE`).
#' @param source Optional documents (ids or names) to search.
#' @param case Optional cases (ids or names, see [qda_case_add()]): only
#'   passages that lie in one of these cases.
#' @param min_overlap Minimum number of characters a coding must overlap a
#'   passage.
#' @return A tibble, one row per hit: `source_id`, `source`, `segment`,
#'   `start`, `end`, `codes` (the queried codes present), `text`. Attribute
#'   `"info"`: the query and how many passages / documents were searched.
#' @seealso [qda_query_to_code()], [qda_cooccurrence()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Motivation"); qda_code_add("Team")
#' qda_code(1, "Career path", segment = 5); qda_code(1, "Motivation", segment = 5)
#' qda_code(1, "Motivation", segment = 7); qda_code(2, "Team", segment = 5)
#' qda_source_set_var(1, "role", "project lead")
#' qda_query(all = c("Career path", "Motivation"))        # both in the same segment
#' qda_query(any = c("Motivation", "Team"), none = "Career path")
#' qda_query(any = "Motivation", vars = list(role = "project lead"))
#' qda_case_add("Person A"); qda_case_assign("Person A", 1, segment = 5:7)
#' qda_query(any = "Motivation", case = "Person A")      # only this person's passages
#' qda_close()
qda_query <- function(all = NULL, any = NULL, none = NULL, vars = NULL,
                      unit = c("segment", "document"), subcodes = TRUE,
                      source = NULL, min_overlap = 1L, case = NULL) {
  unit <- match.arg(unit)
  .check_flag(subcodes, "subcodes")
  all <- unique(as.character(all)); any <- unique(as.character(any)); none <- unique(as.character(none))
  if (anyNA(c(all, any, none))) stop("`all`, `any` and `none` must be codes (not NA).", call. = FALSE)
  if (length(all) == 0 && length(any) == 0) stop("Give at least one code in `all` or `any`.", call. = FALSE)
  # without names the filter would be ignored, and the result looks filtered (A-15)
  if (length(vars) && (is.null(names(vars)) || !all(nzchar(names(vars))))) {
    stop("`vars` must be a named list, e.g. list(role = \"nurse\").", call. = FALSE)
  }
  con <- qda_con()
  sources <- DBI::dbGetQuery(con, "SELECT id, name FROM sources ORDER BY id")
  sources$name <- .mark_utf8(sources$name)
  if (!is.null(source)) {
    source_ids <- vapply(source, function(source_arg) .resolve_source(source_arg)$id, numeric(1))
    sources <- sources[sources$id %in% source_ids, , drop = FALSE]
  }
  # variable filter: every given variable must have one of the given values
  if (length(vars)) {
    source_vars <- .all_source_vars()
    vars <- lapply(vars, .clean_code_label)   # EN-40
    keep <- vapply(as.character(sources$id), function(source_key) {
      doc_vars <- source_vars[[source_key]]
      all(vapply(names(vars), function(name) {
        key <- .variable_key(name, as.list(doc_vars))   # a document can hold both spellings (ST-66)
        !is.na(doc_vars[key]) && doc_vars[[key]] %in% as.character(vars[[name]])
      }, logical(1)))
    }, logical(1))
    sources <- sources[keep, , drop = FALSE]
  }
  sources$frozen_text <- .frozen_texts(sources$id)
  code_tree <- .code_categories()
  terms <- c(all, any, none)
  term_codes <- lapply(terms, .query_ids, code_tree = code_tree, subcodes = subcodes)
  units <- .units_for(sources, unit)
  codings <- DBI::dbGetQuery(con, "SELECT source_id, code_id, start, end FROM codings")
  codings <- codings[codings$source_id %in% sources$id, , drop = FALSE]
  # one column per query term: the term's codings (code + subcodes)
  marks_per_term <- lapply(seq_along(terms), function(term_index) {
    term_codings <- codings[codings$code_id %in% term_codes[[term_index]], c("source_id", "start", "end"), drop = FALSE]
    if (nrow(term_codings)) data.frame(sid = term_codings$source_id, start = term_codings$start,
                                       end = term_codings$end, cat = terms[term_index]) else NULL
  })
  marks <- do.call(rbind, marks_per_term)
  if (is.null(marks)) marks <- data.frame(sid = integer(), start = integer(), end = integer(), cat = character())
  unit_marks <- .mark_units(units, marks, terms, .min_overlap(min_overlap))
  term_columns <- function(set) match(set, terms)
  is_hit <- rep(TRUE, nrow(units))
  if (length(all)) is_hit <- is_hit & rowSums(unit_marks[, term_columns(all), drop = FALSE]) == length(all)
  if (length(any)) is_hit <- is_hit & rowSums(unit_marks[, term_columns(any), drop = FALSE]) > 0
  if (length(none)) is_hit <- is_hit & rowSums(unit_marks[, term_columns(none), drop = FALSE]) == 0
  if (!is.null(case)) {   # no case chosen: no hits, as with `source` (ST-94)
    case_ids <- vapply(case, function(case_arg) as.integer(.resolve_case(case_arg)$id), integer(1))
    is_hit <- is_hit & .in_cases(units$source_id, units$start, units$end, case_ids)
  }
  hit_rows <- which(is_hit)
  present <- lapply(hit_rows, function(row) terms[unit_marks[row, ] & terms %in% c(all, any)])
  hit_units <- units[hit_rows, , drop = FALSE]
  result <- tibble::tibble(source_id = as.integer(hit_units$source_id), source = hit_units$source,
                           segment = as.integer(hit_units$segment),
                           start = as.integer(hit_units$start), end = as.integer(hit_units$end),
                           codes = vapply(present, paste, character(1), collapse = ", "),
                           text = .passages(hit_units$source_id, hit_units$start, hit_units$end))
  attr(result, "info") <- list(all = all, any = any, none = none, vars = vars, unit = unit, case = case,
                               subcodes = subcodes, units = nrow(units), documents = nrow(sources),
                               present = present)   # the codes of each hit, one by one
  result
}

#' Code the hits of a query with a code
#'
#' Turns the result of [qda_query()] into codings: every hit (segment or
#' document) is coded with `code`. A code that does not exist yet is created
#' first (as a top-level code, or below `parent`; a path such as
#' `"Career path / New"` creates `New` below the existing code `Career path`).
#' Without hits nothing is created. The codings -- together with a code
#' created here -- form one action: Ctrl+Z / [qda_undo()] removes them again.
#' Hits that already carry this code over the same range are skipped.
#'
#' @param hits Result of [qda_query()].
#' @param code Code (path or unique label), or the label or path of a new code.
#' @param parent For a new code: its parent code (optional).
#' @return Invisibly, a tibble of the new codings.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Motivation")
#' qda_code(1, "Career path", segment = 5); qda_code(1, "Motivation", segment = 5)
#' hits <- qda_query(all = c("Career path", "Motivation"))
#' qda_query_to_code(hits, "Career and motivation")
#' qda_codings()[, c("code", "start", "end")]
#' qda_close()
qda_query_to_code <- function(hits, code, parent = NULL) {
  con <- qda_con()
  .check_string(code, "code")
  if (!is.data.frame(hits) || (nrow(hits) > 0 && !all(c("source_id", "start", "end") %in% names(hits)))) {
    stop("`hits` must be the result of qda_query().", call. = FALSE)
  }
  code <- as.character(code)
  code_tree <- .code_categories()
  code_id <- code_tree$id[.is_label(code_tree$path, code)]
  if (length(code_id) == 0) code_id <- code_tree$id[.is_label(code_tree$label, code)]
  if (length(code_id) > 1) stop(sprintf("'%s' matches several codes; use the path.", code), call. = FALSE)
  # no hits: return before a new code would be created (an empty code is clutter)
  if (nrow(hits) == 0) return(invisible(tibble::tibble(id = integer(), source_id = integer(),
                                                       code_id = integer(), start = integer(), end = integer())))
  # a new code and its codings are one step: no empty code after an error
  .in_one_step({
    new_code <- integer()
    if (length(code_id) == 0) {
      label <- code
      if (is.null(parent) && grepl(" / ", code, fixed = TRUE)) {
        # a path "Parent / New": create New below the existing parent instead of a
        # top-level code with " / " in its label (qda_code_add() refuses that)
        parts <- strsplit(code, " / ", fixed = TRUE)[[1]]
        parent_path <- paste(parts[-length(parts)], collapse = " / ")
        parent <- code_tree$id[.is_label(code_tree$path, parent_path)]
        if (length(parent) != 1) stop(sprintf("Parent code '%s' not found.", parent_path), call. = FALSE)
        label <- parts[length(parts)]
      }
      # no event of its own: the new code is part of the coding step below, so
      # one Ctrl+Z removes code and codings together (stress test ST-19)
      code_id <- .code_insert(label, parent = parent)$id
      new_code <- code_id
    }
    existing <- DBI::dbGetQuery(con, "SELECT source_id, start, end FROM codings WHERE code_id = ?",
                                params = list(code_id))
    new_hits <- hits[!paste(hits$source_id, hits$start, hits$end) %in%
                       paste(existing$source_id, existing$start, existing$end), , drop = FALSE]
    coding_ids <- integer(nrow(new_hits))
    if (nrow(new_hits)) {
      for (row in seq_len(nrow(new_hits))) {
        DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, '')",
                       params = list(new_hits$source_id[row], as.integer(code_id), new_hits$start[row],
                                     new_hits$end[row]))
        coding_ids[row] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      }
      label <- DBI::dbGetQuery(con, "SELECT label FROM codes WHERE id = ?", params = list(code_id))$label
      log_event("coding_add", list(code_id = code_id, query = TRUE, n = length(coding_ids),
                                   new_code = length(new_code) > 0),
                changes = c(if (length(new_code)) list(.change_record("codes", .snapshot_rows("codes", integer()),
                                                                      .snapshot_rows("codes", new_code))),
                            list(.change_record("codings", .snapshot_rows("codings", integer()),
                                                .snapshot_rows("codings", coding_ids)))),
                desc = sprintf(.t("Abfrage-Treffer codiert: %d Stellen mit '%s'"), length(coding_ids),
                               .mark_utf8(label)))
    }
  })
  invisible(tibble::tibble(id = coding_ids, source_id = as.integer(new_hits$source_id), code_id = as.integer(code_id),
                           start = as.integer(new_hits$start), end = as.integer(new_hits$end)))
}
