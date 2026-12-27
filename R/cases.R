# jellyqda :: cases.R -- cases independent of documents
#
#   qda_cases()          all cases with their number of documents and passages
#   qda_case_add()       a new case, optionally with whole documents
#   qda_case_update()    rename a case or change its description
#   qda_case_delete()    delete a case (the documents stay)
#   qda_case_assign()    add a whole document, a passage or segments to a case
#   qda_case_unassign()  take documents or passages out of a case
#   qda_case_members()   what belongs to a case
#
# A case is the unit you compare: a person, a team, an organisation. Often a
# case is simply one interview -- then document variables are enough. Cases
# are needed when that does not fit:
#   * several documents per case (a person interviewed twice, interview +
#     field notes on the same team)            -> whole documents
#   * several cases per document (group interview, focus group)
#                                              -> passages, e.g. speaker turns
# Tables (schema.R): cases (name, description, meta_json with the case
# variables) and case_members (case_id, source_id, start/end; NULL = the whole
# document). Every change is one undo step. Case variables: cases_vars.R;
# building cases automatically: cases_build.R; codings per case: cases_data.R.

#' Resolve a case argument (id or name) to its row.
#' @noRd
.resolve_case <- function(case) {
  .check_one(case, "case")
  con <- qda_con()
  case_row <- if (is.numeric(case)) {
    DBI::dbGetQuery(con, "SELECT id, name, description, meta_json FROM cases WHERE id = ?",
                    params = list(.whole_id(case, "case")))
  } else {
    rows <- DBI::dbGetQuery(con, "SELECT id, name, description, meta_json FROM cases")
    rows[.is_label(rows$name, as.character(case)), , drop = FALSE]   # R/codes.R
  }
  if (nrow(case_row) == 0) stop(sprintf("No case found for '%s'.", case), call. = FALSE)
  case_row$name <- .mark_utf8(case_row$name); case_row$description <- .mark_utf8(case_row$description %||% "")
  case_row
}

#' Member ids of a case (for undo snapshots).
#' @noRd
.case_member_ids <- function(case_id) {
  DBI::dbGetQuery(qda_con(), "SELECT id FROM case_members WHERE case_id = ?", params = list(as.integer(case_id)))$id
}

#' List the cases of the project
#'
#' @return A tibble with one row per case: `id`, `name`, `description`,
#'   `documents` (number of documents with at least a part in the case),
#'   `passages` (number of passages, i.e. parts of documents), `sources`
#'   (names of the documents, comma-separated) and one column per case
#'   variable. A variable that is itself called like one of these columns
#'   gets a column of its own (`"id 1"`).
#' @seealso [qda_case_add()], [qda_case_vars()], [qda_case_matrix()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_case_add("Person A", sources = 1:2)   # interviewed twice
#' qda_cases()
#' qda_close()
qda_cases <- function() {
  con <- qda_con()
  cases <- DBI::dbGetQuery(con, "SELECT id, name, description, meta_json FROM cases ORDER BY name COLLATE NOCASE, id")
  members <- DBI::dbGetQuery(con, "SELECT m.case_id, m.source_id, m.start, s.name AS source FROM case_members m
                             JOIN sources s ON s.id = m.source_id ORDER BY m.case_id, m.source_id, m.start")
  members$source <- .mark_utf8(members$source)
  result <- tibble::tibble(
    id = as.integer(cases$id), name = .mark_utf8(cases$name),
    description = .mark_utf8(cases$description %||% character()),
    documents = vapply(cases$id, function(case_id) length(unique(members$source_id[members$case_id == case_id])),
                       integer(1)),
    passages = vapply(cases$id, function(case_id) sum(members$case_id == case_id & !is.na(members$start)), integer(1)),
    sources = vapply(cases$id, function(case_id) paste(unique(members$source[members$case_id == case_id]),
                                                       collapse = ", "), character(1)))
  case_vars <- .all_case_vars()
  var_names <- sort(unique(as.character(unlist(lapply(case_vars, names)))))
  # a variable called "id", "name" ... must not overwrite the column of that
  # name: it gets the column "id 1" (A-19, as in the case comparison, A-10)
  column_names <- .group_column_names(names(result), var_names)
  for (k in seq_along(var_names)) result[[column_names[k]]] <- vapply(
    as.character(cases$id), function(case_id) unname(case_vars[[case_id]][var_names[k]] %||% NA_character_),
    character(1), USE.NAMES = FALSE)
  attr(result, "variables") <- stats::setNames(var_names, column_names)
  result
}

#' Create a case
#'
#' A case is the unit you want to compare -- a person, a group, an
#' organisation. It can consist of several whole documents (a person
#' interviewed twice) or of passages (the speaker turns of one participant
#' in a group interview, see [qda_cases_from_speakers()]). Codings count for
#' a case when they lie in one of its documents or passages.
#'
#' @param name Unique name of the case.
#' @param sources Optional documents (ids or names) that belong to the case
#'   as a whole.
#' @param description Optional short description.
#' @return Invisibly, the new case as one-row tibble (see [qda_cases()]).
#' @seealso [qda_case_assign()], [qda_case_set_var()], [qda_cases_from_variable()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_case_add("Team North", sources = 1, description = "Project team, site North")
#' qda_cases()
#' qda_close()
qda_case_add <- function(name, sources = NULL, description = "") {
  con <- qda_con()
  .check_string(name, "name")
  name <- .clean_code_label(trimws(name))   # R/codes.R
  if (!nzchar(name)) stop("A case needs a name.", call. = FALSE)
  if (any(.is_label(DBI::dbGetQuery(con, "SELECT name FROM cases")$name, name))) {
    stop(sprintf("A case named '%s' already exists.", name), call. = FALSE)
  }
  source_ids <- vapply(sources %||% integer(), function(source) as.integer(.resolve_source(source)$id), integer(1))
  .in_one_step({
    DBI::dbExecute(con, "INSERT INTO cases (name, description, meta_json) VALUES (?, ?, '{}')",
                   params = list(name, as.character(description %||% "")))
    case_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
    for (source_id in unique(source_ids)) {
      DBI::dbExecute(con, "INSERT INTO case_members (case_id, source_id) VALUES (?, ?)",
                     params = list(case_id, source_id))
    }
    log_event("case_add", list(case_id = case_id, name = name, documents = length(unique(source_ids))),
              changes = list(.change_record("cases", .snapshot_rows("cases", integer()),
                                            .snapshot_rows("cases", case_id)),
                             .change_record("case_members", .snapshot_rows("case_members", integer()),
                                            .snapshot_rows("case_members", .case_member_ids(case_id)))),
              desc = sprintf(.t("Fall angelegt: %s"), name))
  })
  invisible(qda_cases()[qda_cases()$id == case_id, ])
}

#' Rename a case or change its description
#'
#' @param case Case id or name.
#' @param name New name (optional).
#' @param description New description (optional).
#' @return Invisibly, the case as one-row tibble.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_case_add("P1")
#' qda_case_update("P1", name = "Person 1", description = "nurse, night shifts")
#' qda_cases()
#' qda_close()
qda_case_update <- function(case, name = NULL, description = NULL) {
  con <- qda_con()
  case_row <- .resolve_case(case)
  .check_string(name, "name", null_ok = TRUE); .check_string(description, "description", null_ok = TRUE)
  new_name <- if (is.null(name)) case_row$name else .clean_code_label(trimws(as.character(name)))
  if (!nzchar(new_name)) stop("A case needs a name.", call. = FALSE)
  other_names <- DBI::dbGetQuery(con, "SELECT name FROM cases WHERE id != ?", params = list(case_row$id))$name
  if (new_name != case_row$name && any(.is_label(other_names, new_name))) {
    stop(sprintf("A case named '%s' already exists.", new_name), call. = FALSE)
  }
  before <- .snapshot_rows("cases", case_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE cases SET name = ?, description = ? WHERE id = ?",
                   params = list(new_name, as.character(description %||% case_row$description), case_row$id))
    log_event("case_update", list(case_id = case_row$id),
              changes = list(.change_record("cases", before, .snapshot_rows("cases", case_row$id))),
              desc = if (new_name != case_row$name) sprintf(.t("Fall umbenannt: %s -> %s"), case_row$name, new_name)
                     else sprintf(.t("Fall bearbeitet: %s"), case_row$name))
  })
  invisible(qda_cases()[qda_cases()$id == case_row$id, ])
}

#' Delete a case
#'
#' Removes the case and its assignments. The documents, codings and memos
#' stay untouched. Can be undone with [qda_undo()].
#'
#' @param case Case id or name.
#' @return Invisibly, `TRUE`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_case_add("P1")
#' qda_case_delete("P1")
#' qda_cases()
#' qda_close()
qda_case_delete <- function(case) {
  con <- qda_con()
  case_row <- .resolve_case(case)
  member_ids <- .case_member_ids(case_row$id)
  before <- list(.snapshot_rows("cases", case_row$id), .snapshot_rows("case_members", member_ids))
  .in_one_step({
    DBI::dbExecute(con, "DELETE FROM cases WHERE id = ?", params = list(case_row$id))   # members: ON DELETE CASCADE
    log_event("case_delete", list(case_id = case_row$id, name = case_row$name),
              changes = list(.change_record("cases", before[[1]], .snapshot_rows("cases", integer())),
                             .change_record("case_members", before[[2]], .snapshot_rows("case_members", integer()))),
              desc = sprintf(.t("Fall gel\u00f6scht: %s"), case_row$name))
  })
  invisible(TRUE)
}

#' Assign documents or passages to a case
#'
#' Without `start`/`end`/`segment` the whole document belongs to the case.
#' With `start` and `end` (character positions, 1-based, as in
#' [qda_code()]) or `segment` (segment numbers) only these passages belong to
#' it -- e.g. the turns of one participant in a group interview. A document
#' can belong to several cases. Assigning the same thing twice is ignored.
#'
#' @param case Case id or name.
#' @param source Document (id or name).
#' @param start,end Optional passage (character positions, inclusive).
#' @param segment Optional segment number(s) of the document.
#' @return Invisibly, the members of the case (see [qda_case_members()]).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_case_add("Person A")
#' qda_case_assign("Person A", 1)                   # the whole first interview
#' qda_case_assign("Person A", 2, segment = c(3, 5)) # two turns of the second
#' qda_case_members("Person A")
#' qda_close()
qda_case_assign <- function(case, source, start = NULL, end = NULL, segment = NULL) {
  con <- qda_con()
  case_row <- .resolve_case(case)
  source_row <- .resolve_source(source)
  n_chars <- nchar(source_row$frozen_text, type = "chars")
  ranges <- if (!is.null(segment)) {
    if (!length(segment) || anyNA(segment)) stop("`segment` must be one or more segment numbers.", call. = FALSE)
    segments <- .segments_for(source_row)
    unknown <- setdiff(as.integer(segment), segments$segment)
    if (length(unknown)) stop(sprintf("No segment %s in '%s'.", paste(unknown, collapse = ", "), source_row$name),
                              call. = FALSE)
    segments[segments$segment %in% as.integer(segment), c("start", "end")]
  } else if (!is.null(start) || !is.null(end)) {
    if (is.null(start) || is.null(end)) stop("Give both `start` and `end` (or neither).", call. = FALSE)
    .check_number(start, "start"); .check_number(end, "end")
    start <- as.integer(start); end <- as.integer(end)
    if (start < 1 || end < start || end > n_chars)
      stop(sprintf("Invalid passage %s-%s (the document has %d characters).", start, end, n_chars), call. = FALSE)
    data.frame(start = as.integer(start), end = as.integer(end))
  } else data.frame(start = NA_integer_, end = NA_integer_)
  existing <- DBI::dbGetQuery(con, "SELECT start, end FROM case_members WHERE case_id = ? AND source_id = ?",
                              params = list(case_row$id, source_row$id))
  range_key <- function(from, to) paste(ifelse(is.na(from), "-", from), ifelse(is.na(to), "-", to))
  ranges <- ranges[!range_key(ranges$start, ranges$end) %in% range_key(existing$start, existing$end), , drop = FALSE]
  if (nrow(ranges) == 0) return(invisible(qda_case_members(case_row$id)))
  before_ids <- .case_member_ids(case_row$id)
  .in_one_step({
    for (row in seq_len(nrow(ranges))) {
      DBI::dbExecute(con, "INSERT INTO case_members (case_id, source_id, start, end) VALUES (?, ?, ?, ?)",
                     params = list(case_row$id, source_row$id, ranges$start[row], ranges$end[row]))
    }
    new_ids <- setdiff(.case_member_ids(case_row$id), before_ids)
    log_event("case_assign", list(case_id = case_row$id, source_id = source_row$id, n = length(new_ids)),
              changes = list(.change_record("case_members", .snapshot_rows("case_members", integer()),
                                            .snapshot_rows("case_members", new_ids))),
              desc = if (is.na(ranges$start[1])) sprintf(.t("Dokument zum Fall %s: %s"), case_row$name,
                                                         .mark_utf8(source_row$name))
                     else sprintf(.t("%d Stelle(n) aus %s zum Fall %s"), length(new_ids), .mark_utf8(source_row$name),
                                  case_row$name))
  })
  invisible(qda_case_members(case_row$id))
}

#' Take documents or passages out of a case
#'
#' @param case Case id or name.
#' @param source Optional document (id or name): everything of this document
#'   is taken out of the case.
#' @param member Optional member ids (column `id` of [qda_case_members()]).
#' @return Invisibly, the remaining members of the case.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_case_add("Person A", sources = 1:2)
#' qda_case_unassign("Person A", source = 2)
#' qda_case_members("Person A")
#' qda_close()
qda_case_unassign <- function(case, source = NULL, member = NULL) {
  con <- qda_con()
  case_row <- .resolve_case(case)
  members <- DBI::dbGetQuery(con, "SELECT id, source_id FROM case_members WHERE case_id = ?",
                             params = list(case_row$id))
  if (!is.null(member)) {   # numbers, also as text ("3")
    member <- suppressWarnings(as.numeric(as.character(member)))
    if (anyNA(member)) stop("`member` must be the number (id) of a part.", call. = FALSE)
    member <- vapply(member, .whole_id, integer(1), argument = "member")   # R/utils.R
  }
  member_ids <- if (!is.null(member)) intersect(member, members$id)
              else if (!is.null(source)) members$id[members$source_id == .resolve_source(source)$id]
              else stop("Give `source` or `member`.", call. = FALSE)
  if (length(member_ids) == 0) return(invisible(qda_case_members(case_row$id)))
  before <- .snapshot_rows("case_members", member_ids)
  .in_one_step({
    DBI::dbExecute(con, sprintf("DELETE FROM case_members WHERE id IN (%s)", paste(member_ids, collapse = ",")))
    log_event("case_unassign", list(case_id = case_row$id, n = length(member_ids)),
              changes = list(.change_record("case_members", before, .snapshot_rows("case_members", integer()))),
              desc = sprintf(.t("%d Teil(e) aus dem Fall %s entfernt"), length(member_ids), case_row$name))
  })
  invisible(qda_case_members(case_row$id))
}

#' What belongs to a case
#'
#' @param case Case id or name.
#' @return A tibble, one row per member: `id`, `source_id`, `source`,
#'   `start`, `end` (`NA` for a whole document), `chars` and `text` (the
#'   passage; for whole documents the first 200 characters).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_case_add("Person A")
#' qda_case_assign("Person A", 1, segment = 2)
#' qda_case_members("Person A")
#' qda_close()
qda_case_members <- function(case) {
  case_row <- .resolve_case(case)
  members <- DBI::dbGetQuery(qda_con(), "SELECT m.id, m.source_id, s.name AS source, m.start, m.end FROM case_members m
                                   JOIN sources s ON s.id = m.source_id WHERE m.case_id = ? ORDER BY m.source_id, m.start",
                             params = list(case_row$id))
  texts <- .frozen_texts(members$source_id)
  is_whole <- is.na(members$start)
  text_lengths <- nchar(texts, type = "chars")
  from <- ifelse(is_whole, 1L, members$start); to <- ifelse(is_whole, pmin(text_lengths, 200L), members$end)
  tibble::tibble(id = as.integer(members$id), source_id = as.integer(members$source_id),
                 source = .mark_utf8(members$source),
                 start = as.integer(members$start), end = as.integer(members$end),
                 chars = as.integer(ifelse(is_whole, text_lengths, members$end - members$start + 1L)),
                 text = if (nrow(members)) substring(texts, from, to) else character())
}
