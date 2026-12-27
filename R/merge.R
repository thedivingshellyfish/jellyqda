# jellyqda :: merge.R -- qda_merge(): bring the work of a team copy back
#
# Team workflow: one person sets up the project (documents, code system,
# coding guideline) and hands out copies (e.g. qda_intercoder_copy(), or
# simply the file). Everyone codes their part -- or imports and codes their
# own interviews. qda_merge() then takes everything from such a copy into
# the open project:
#
#   documents   matched by their frozen text; where several have the same
#               text, by their name (R/match_sources.R). Documents that
#               exist only in the copy are added (add_documents = TRUE)
#   codes       matched by their path ("Team / Support"); missing codes are
#               created below the right parent; empty guideline fields are
#               filled in
#   codings     added unless the same code already covers the same passage;
#               then its empty fields (comment, paraphrase, generalisation)
#               are filled in, a different text is a conflict
#   memos       added unless an identical memo is already there
#   variables   document and case variables: missing ones are added; a
#               different value is a conflict -- the open project keeps its own
#   summaries   summary grid cells that are still empty here
#   cases       matched by name; members and variables as above
#
# The copy is only read (opened read-only). With dry_run = TRUE nothing is
# written (the merge runs in a transaction that is rolled back), so the app
# can show what would happen. A real merge first writes a backup -- merging
# is not undone with Ctrl+Z but by restoring that backup (qda_backup()).
# It is also a barrier for undo (R/history.R): undoing an older step, e.g. a
# new code, would delete the merged codings with it. A merge that changed
# nothing is no barrier; it is logged as "merge_unchanged".

#' Read one table of the other project. Columns that do not exist there
#' come back as NA, so older project files can be merged too.
#' @param other_con connection to the other project
#' @param table table name
#' @param columns wanted column names
#' @return data.frame with exactly `columns` (empty if the table is missing)
#' @noRd
.merge_read <- function(other_con, table, columns) {
  if (!table %in% DBI::dbListTables(other_con)) {
    return(as.data.frame(stats::setNames(replicate(length(columns), logical(), simplify = FALSE), columns)))
  }
  existing_columns <- DBI::dbGetQuery(other_con, sprintf("PRAGMA table_info(%s)", table))$name
  rows <- DBI::dbGetQuery(other_con, sprintf("SELECT %s FROM %s ORDER BY id",
                                             paste0('"', intersect(columns, existing_columns), '"', collapse = ", "),
                                             table))
  for (column in setdiff(columns, existing_columns)) rows[[column]] <- rep(NA, nrow(rows))
  for (column in names(rows)) rows[[column]] <- .mark_utf8(rows[[column]])
  rows[, columns, drop = FALSE]
}

#' Variables from a meta_json string.
#' @param json meta_json text (NULL or invalid JSON give no variables)
#' @return named character vector
#' @noRd
.merge_vars <- function(json) {
  vars <- .read_details(json)$variables
  if (is.null(vars)) character() else { vars <- unlist(vars); stats::setNames(as.character(vars), names(vars)) }
}

#' Add the variables `theirs` to the meta_json `our_json`; existing values are kept.
#' @param our_json meta_json text of the open project's row
#' @param theirs named character vector of the other project's variables
#' @return list(json = new meta_json, added = number added, conflicts = number of different values)
#' @noRd
.merge_fill_vars <- function(our_json, theirs) {
  meta <- .read_details(our_json)
  # damaged: leave it as it is, adding would replace what is left (ST-31)
  if (is.null(meta)) return(list(json = our_json, added = 0L, conflicts = length(theirs)))
  if (is.null(meta$variables)) meta$variables <- list()
  added <- 0L; conflicts <- 0L
  for (var_name in names(theirs)) {
    current <- meta$variables[[var_name]]
    if (is.null(current)) { meta$variables[[var_name]] <- theirs[[var_name]]; added <- added + 1L }
    else if (!identical(as.character(current), theirs[[var_name]])) conflicts <- conflicts + 1L
  }
  list(json = .to_json(meta), added = added, conflicts = conflicts)
}

#' Bring the notes of a coding that both projects have together: empty fields
#' are filled in, other texts stay as they are.
#' In: `con`, `coding_id` (our coding), `theirs` (one row of their codings).
#' Out: TRUE if a field has a different text in both projects (a conflict).
#' @noRd
.merge_coding_notes <- function(con, coding_id, theirs) {
  ours <- DBI::dbGetQuery(con, "SELECT memo, paraphrase, generalization FROM codings WHERE id = ?",
                          params = list(coding_id))
  conflict <- FALSE
  for (field in names(ours)) {
    our_text <- .mark_utf8(.text_or_empty(ours[[field]]))
    their_text <- .text_or_empty(theirs[[field]])
    if (!nzchar(their_text) || identical(our_text, their_text)) next
    if (nzchar(our_text)) { conflict <- TRUE; next }
    DBI::dbExecute(con, sprintf("UPDATE codings SET %s = ? WHERE id = ?", field),
                   params = list(their_text, coding_id))
  }
  conflict
}

#' Merge another project file into the open project
#'
#' Takes documents, codes, codings, memos, variables, summary grid cells and
#' cases from another jellyqda project -- typically the copy a team member
#' coded -- into the open project. Documents are recognised by their text
#' (several with the same text: by their name),
#' codes by their path; nothing that is already there is added twice, and
#' where both projects have a different value (a variable, a summary, a comment
#' on a coding, a definition, anchor example or coding rule, the description of
#' a case) the open project keeps its own and the difference is counted
#' as a conflict. A document that could be several of the open project is left
#' out with its codings and counted as a conflict, too.
#'
#' Run it with `dry_run = TRUE` first to see what would be added. A real
#' merge writes a backup of the open project first (into `backup_dir`); it is
#' not undone with [qda_undo()] but by restoring that backup, and steps from
#' before the merge can no longer be undone (unless the merge changed
#' nothing). The other file is only read.
#'
#' @param other Path to the other `.jellyqda` file.
#' @param add_documents Logical; also add documents that exist only in the
#'   other project (default `TRUE`). With `FALSE` their codings are skipped.
#' @param dry_run Logical; only report what would be merged.
#' @param backup Logical; write a backup before merging (default `TRUE`).
#' @param backup_dir Folder for this backup. May be left out if [qda_open()] was
#'   called with `backup_dir`, and in the app; otherwise jellyqda asks for it.
#' @return A tibble with one row per kind of data: `what`, `added`,
#'   `already` (already there, skipped) and `conflicts`. Attributes `"file"`,
#'   `"dry_run"`, `"different_codes"` (paths of the codes with another
#'   definition, anchor example or coding rule) and `"unclear_documents"` (names of the documents left out
#'   because they could not be told apart).
#' @seealso [qda_intercoder_copy()] to hand out copies,
#'   [qda_intercoder_adopt()] to take over single codings
#' @export
#' @examples
#' dir <- tempfile()
#' qda_open(file.path(dir, "team.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Team")
#' copy <- qda_intercoder_copy(file.path(dir, "anna.jellyqda"))   # a copy for Anna
#' qda_code(1, "Team", segment = 3)                                 # you code document 1
#' qda_close()
#' qda_open(copy)                                                   # Anna codes document 2
#' qda_code(2, "Career path", segment = 2); qda_code_add("Motivation")
#' qda_code(2, "Motivation", segment = 4)
#' qda_close()
#' qda_open(file.path(dir, "team.jellyqda"))
#' qda_merge(copy, dry_run = TRUE)                                  # what would happen?
#' qda_merge(copy, backup_dir = file.path(dir, "backups"))
#' qda_codings()[, c("source", "code")]
#' qda_close()
qda_merge <- function(other, add_documents = TRUE, dry_run = FALSE, backup = TRUE, backup_dir = NULL) {
  con <- qda_con()
  .check_flag(add_documents, "add_documents"); .check_flag(dry_run, "dry_run"); .check_flag(backup, "backup")
  .check_path(backup_dir, null_ok = TRUE, argument = "backup_dir")
  .check_path(other, argument = "other")
  other <- normalizePath(other, mustWork = TRUE)
  if (.is_open_project(other)) stop("That is the open project itself.", call. = FALSE)
  other_con <- DBI::dbConnect(RSQLite::SQLite(), other, flags = RSQLite::SQLITE_RO)
  on.exit(DBI::dbDisconnect(other_con), add = TRUE)
  if (!all(c("sources", "codes", "codings") %in% DBI::dbListTables(other_con)))
    stop("This is not a jellyqda project file.", call. = FALSE)
  their <- list(
    sources = .merge_read(other_con, "sources", c("id", "name", "format", "frozen_text", "meta_json")),
    codes = .merge_read(other_con, "codes",
                        c("id", "label", "parent_id", "color", "description", "anchor", "coding_rule")),
    codings = .merge_read(other_con, "codings",
                          c("id", "source_id", "code_id", "start", "end", "memo", "paraphrase", "generalization")),
    memos = .merge_read(other_con, "memos",
                        c("id", "kind", "title", "text_", "source_id", "code_id", "start", "end", "created_at",
                          "updated_at")),
    summaries = .merge_read(other_con, "summaries", c("id", "code_id", "source_id", "text_", "updated_at")),
    segments = .merge_read(other_con, "segments", c("id", "source_id", "start", "end")),
    cases = .merge_read(other_con, "cases", c("id", "name", "description", "meta_json")),
    members = .merge_read(other_con, "case_members", c("id", "case_id", "source_id", "start", "end")))
  if (!dry_run && isTRUE(backup)) {
    backup_dir <- backup_dir %||% .backup_folder()
    .need_path(is.null(backup_dir), 'qda_merge(other, backup_dir = "my-backups")')
  }
  counts <- list()
  count <- function(what, added = 0L, already = 0L, conflicts = 0L) {
    so_far <- counts[[what]] %||% c(0L, 0L, 0L)
    counts[[what]] <<- so_far + c(added, already, conflicts)
  }
  # the only way back after a merge, so the rotation must not delete it (EN-3)
  backup_file <- if (!dry_run && isTRUE(backup)) .write_backup(backup_dir, quiet = TRUE, action = NULL, label = "_before-merge")
  # one step (R/steps.R); a dry run does everything and takes it back at the end
  finished <- FALSE
  # stopped by an error, nothing merged: no backup that stays forever (ST-34).
  # Deleted last, when everything is taken back
  on.exit(if (!finished && !is.null(backup_file)) unlink(backup_file, expand = FALSE), add = TRUE)
  .begin_step()
  on.exit(if (!finished) .end_step(save = FALSE), add = TRUE, after = FALSE)
  # rows written on this connection so far; `added` alone misses filled-in
  # guideline fields and notes, and new members of a case
  rows_written <- function() DBI::dbGetQuery(con, "SELECT total_changes() AS n")$n
  rows_before <- rows_written()

  # --- documents: by text ------------------------------------------------------------
  our_sources <- DBI::dbGetQuery(con, "SELECT id, name, meta_json FROM sources ORDER BY id")
  our_sources$name <- .mark_utf8(our_sources$name)
  our_sources$hash <- .ic_hash(.frozen_texts(our_sources$id))   # R/intercoder_data.R
  their$sources$hash <- .ic_hash(their$sources$frozen_text)
  matches <- .match_sources(our_sources, their$sources)         # R/match_sources.R
  source_map <- stats::setNames(rep(NA_integer_, nrow(their$sources)), their$sources$id)
  for (row in seq_len(nrow(their$sources))) {
    their_source <- their$sources[row, ]
    match_row <- matches$row[row]
    if (matches$unclear[row]) {
      count("documents", conflicts = 1L)
    } else if (!is.na(match_row)) {
      source_map[[as.character(their_source$id)]] <- our_sources$id[match_row]
      filled <- .merge_fill_vars(DBI::dbGetQuery(con, "SELECT meta_json FROM sources WHERE id = ?",
                                                 params = list(our_sources$id[match_row]))$meta_json,
                                 .merge_vars(their_source$meta_json))
      if (filled$added > 0) DBI::dbExecute(con, "UPDATE sources SET meta_json = ? WHERE id = ?",
                                           params = list(filled$json, our_sources$id[match_row]))
      count("documents", already = 1L); count("variables", added = filled$added, conflicts = filled$conflicts)
    } else if (isTRUE(add_documents)) {
      taken_names <- DBI::dbGetQuery(con, "SELECT name FROM sources")$name
      meta <- .read_details(their_source$meta_json) %||% list()
      meta$merged_from <- basename(other); meta$original <- NULL     # the original file is not copied along
      DBI::dbExecute(con, "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, ?, ?, ?)",
                     params = list(.unique_name(.clean_code_label(their_source$name), .mark_utf8(taken_names)), their_source$format,
                                   their_source$frozen_text, .to_json(meta)))
      new_source_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      source_map[[as.character(their_source$id)]] <- new_source_id
      segments <- their$segments[their$segments$source_id == their_source$id, , drop = FALSE]
      for (segment_row in seq_len(nrow(segments)))
        DBI::dbExecute(con, "INSERT INTO segments (source_id, start, end) VALUES (?, ?, ?)",
                       params = list(new_source_id, segments$start[segment_row], segments$end[segment_row]))
      count("documents", added = 1L)
    }
  }
  skipped_documents <- sum(is.na(source_map) & !matches$unclear)

  # --- codes: by path, parents first ----------------------------------------------------
  their$codes$color <- .safe_color(their$codes$color)
  code_tree <- .code_tree(their$codes)
  their_paths <- stats::setNames(.code_paths(their$codes), their$codes$id)
  code_map <- stats::setNames(rep(NA_integer_, nrow(their$codes)), their$codes$id)
  different_codes <- character()   # paths of codes with another definition, example or rule
  for (their_code_id in code_tree$id) {
    their_row <- their$codes[their$codes$id == their_code_id, ]
    our_codes <- DBI::dbGetQuery(con, "SELECT id, label, parent_id, description, anchor, coding_rule FROM codes")
    our_paths <- stats::setNames(.code_paths(our_codes), our_codes$id)
    match_row <- .match_paths(their_paths[[as.character(their_code_id)]], our_paths)   # R/codes.R
    if (!is.na(match_row)) {
      code_map[[as.character(their_code_id)]] <- our_codes$id[match_row]
      their_fields <- c(description = their_row$description, anchor = their_row$anchor,
                        coding_rule = their_row$coding_rule)
      current <- c(description = our_codes$description[match_row], anchor = our_codes$anchor[match_row],
                   coding_rule = our_codes$coding_rule[match_row])
      to_fill <- names(their_fields)[!is.na(their_fields) & nzchar(their_fields) & (is.na(current) | !nzchar(current))]
      for (field in to_fill) DBI::dbExecute(con, sprintf("UPDATE codes SET %s = ? WHERE id = ?", field),
                                            params = list(their_fields[[field]], our_codes$id[match_row]))
      differs <- !is.na(their_fields) & nzchar(their_fields) & !is.na(current) & nzchar(current) &
        .mark_utf8(current) != .mark_utf8(their_fields)
      if (any(differs)) different_codes <- c(different_codes, their_paths[[as.character(their_code_id)]])
      count("codes", already = 1L, conflicts = as.integer(any(differs)))
    } else {
      parent_id <- if (is.na(their_row$parent_id)) NA_integer_ else code_map[[as.character(their_row$parent_id)]]
      DBI::dbExecute(con, "INSERT INTO codes (label, parent_id, color, description, anchor, coding_rule) VALUES (?, ?, ?, ?, ?, ?)",
                     params = list(.clean_code_label(their_row$label), parent_id, their_row$color,
                                   .or(their_row$description, ""), .or(their_row$anchor, ""),
                                   .or(their_row$coding_rule, "")))
      code_map[[as.character(their_code_id)]] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      count("codes", added = 1L)
    }
  }

  # --- codings ---------------------------------------------------------------------------
  our_codings <- DBI::dbGetQuery(con, "SELECT id, source_id, code_id, start, end FROM codings")
  coding_ids <- our_codings$id   # in the order of coding_keys
  coding_keys <- paste(our_codings$source_id, our_codings$code_id, our_codings$start, our_codings$end)
  for (row in seq_len(nrow(their$codings))) {
    their_row <- their$codings[row, ]
    source_id <- source_map[[as.character(their_row$source_id)]]; code_id <- code_map[[as.character(their_row$code_id)]]
    if (is.na(source_id) || is.na(code_id)) next       # document not added (add_documents = FALSE)
    row_key <- paste(source_id, code_id, their_row$start, their_row$end)
    if (row_key %in% coding_keys) {
      conflict <- .merge_coding_notes(con, coding_ids[match(row_key, coding_keys)], their_row)
      count("codings", already = 1L, conflicts = as.integer(conflict)); next
    }
    DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo, paraphrase, generalization) VALUES (?, ?, ?, ?, ?, ?, ?)",
                   params = list(source_id, code_id, their_row$start, their_row$end, .or(their_row$memo, ""),
                                 .or(their_row$paraphrase, ""), .or(their_row$generalization, "")))
    coding_ids <- c(coding_ids, DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id)
    coding_keys <- c(coding_keys, row_key); count("codings", added = 1L)
  }

  # --- memos -----------------------------------------------------------------------------
  our_memos <- DBI::dbGetQuery(con, "SELECT kind, title, text_, source_id, code_id, start, end FROM memos")
  memo_key <- function(kind, title, text, source_id, code_id, start, end)
    paste(kind, title, text, source_id, code_id, start, end, sep = "\r")
  memo_keys <- memo_key(our_memos$kind, .mark_utf8(our_memos$title), .mark_utf8(our_memos$text_),
                        our_memos$source_id, our_memos$code_id, our_memos$start, our_memos$end)
  for (row in seq_len(nrow(their$memos))) {
    their_row <- their$memos[row, ]
    kind <- .or(their_row$kind, "project")
    source_id <- if (is.na(their_row$source_id)) NA_integer_ else source_map[[as.character(their_row$source_id)]]
    code_id <- if (is.na(their_row$code_id)) NA_integer_ else code_map[[as.character(their_row$code_id)]]
    if ((!is.na(their_row$source_id) && is.na(source_id)) || (!is.na(their_row$code_id) && is.na(code_id))) next
    row_key <- memo_key(kind, .or(their_row$title, ""), their_row$text_, source_id, code_id, their_row$start,
                        their_row$end)
    if (row_key %in% memo_keys) { count("memos", already = 1L); next }
    DBI::dbExecute(con, "INSERT INTO memos (kind, title, text_, source_id, code_id, start, end, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                   params = list(kind, .or(their_row$title, ""), their_row$text_, source_id, code_id,
                                 their_row$start, their_row$end, .or(their_row$created_at, .now()),
                                 their_row$updated_at))
    memo_keys <- c(memo_keys, row_key); count("memos", added = 1L)
  }

  # --- summary grid ----------------------------------------------------------------------
  for (row in seq_len(nrow(their$summaries))) {
    their_row <- their$summaries[row, ]
    source_id <- source_map[[as.character(their_row$source_id)]]; code_id <- code_map[[as.character(their_row$code_id)]]
    if (is.na(source_id) || is.na(code_id) || !nzchar(.or(their_row$text_, ""))) next
    existing_summary <- DBI::dbGetQuery(con, "SELECT id, text_ FROM summaries WHERE code_id = ? AND source_id = ?",
                                        params = list(code_id, source_id))
    if (nrow(existing_summary) && nzchar(existing_summary$text_)) {
      if (identical(.mark_utf8(existing_summary$text_), their_row$text_)) count("summaries", already = 1L)
      else count("summaries", conflicts = 1L)
      next
    }
    DBI::dbExecute(con, "INSERT INTO summaries (code_id, source_id, text_, updated_at) VALUES (?, ?, ?, ?)
                         ON CONFLICT(code_id, source_id) DO UPDATE SET text_ = excluded.text_, updated_at = excluded.updated_at",
                   params = list(code_id, source_id, their_row$text_, .now()))
    count("summaries", added = 1L)
  }

  # --- cases -----------------------------------------------------------------------------
  for (row in seq_len(nrow(their$cases))) {
    their_row <- their$cases[row, ]
    existing_case <- DBI::dbGetQuery(con, "SELECT id, name, description, meta_json FROM cases")
    existing_case <- utils::head(existing_case[.is_label(existing_case$name, their_row$name), , drop = FALSE], 1)
    if (nrow(existing_case)) {
      case_id <- existing_case$id
      our_description <- .mark_utf8(.text_or_empty(existing_case$description))
      their_description <- .text_or_empty(their_row$description)
      count("cases", already = 1L, conflicts = as.integer(nzchar(our_description) && nzchar(their_description) &&
                                                            our_description != their_description))
      if (!nzchar(our_description) && nzchar(their_description)) {
        DBI::dbExecute(con, "UPDATE cases SET description = ? WHERE id = ?", params = list(their_description, case_id))
      }
      filled <- .merge_fill_vars(existing_case$meta_json, .merge_vars(their_row$meta_json))
      if (filled$added > 0) DBI::dbExecute(con, "UPDATE cases SET meta_json = ? WHERE id = ?",
                                           params = list(filled$json, case_id))
      count("variables", added = filled$added, conflicts = filled$conflicts)
    } else {
      DBI::dbExecute(con, "INSERT INTO cases (name, description, meta_json) VALUES (?, ?, ?)",
                     params = list(.clean_code_label(their_row$name), .or(their_row$description, ""), .or(their_row$meta_json, "{}")))
      case_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      count("cases", added = 1L)
    }
    our_members <- DBI::dbGetQuery(con, "SELECT source_id, start, end FROM case_members WHERE case_id = ?",
                                   params = list(case_id))
    member_keys <- paste(our_members$source_id, our_members$start, our_members$end)
    their_members <- their$members[their$members$case_id == their_row$id, , drop = FALSE]
    for (member_row in seq_len(nrow(their_members))) {
      source_id <- source_map[[as.character(their_members$source_id[member_row])]]
      if (is.na(source_id)) next
      row_key <- paste(source_id, their_members$start[member_row], their_members$end[member_row])
      if (row_key %in% member_keys) next
      DBI::dbExecute(con, "INSERT INTO case_members (case_id, source_id, start, end) VALUES (?, ?, ?, ?)",
                     params = list(case_id, source_id, their_members$start[member_row], their_members$end[member_row]))
      member_keys <- c(member_keys, row_key)
    }
  }

  kinds <- c("documents", "codes", "codings", "memos", "variables", "summaries", "cases")
  result <- tibble::tibble(
    what = kinds,
    added = vapply(kinds, function(kind) (counts[[kind]] %||% c(0L, 0L, 0L))[1], numeric(1), USE.NAMES = FALSE),
    already = vapply(kinds, function(kind) (counts[[kind]] %||% c(0L, 0L, 0L))[2], numeric(1), USE.NAMES = FALSE),
    conflicts = vapply(kinds, function(kind) (counts[[kind]] %||% c(0L, 0L, 0L))[3], numeric(1), USE.NAMES = FALSE))
  result$added <- as.integer(result$added); result$already <- as.integer(result$already)
  result$conflicts <- as.integer(result$conflicts)
  attr(result, "file") <- basename(other); attr(result, "dry_run") <- isTRUE(dry_run)
  attr(result, "skipped_documents") <- as.integer(skipped_documents)
  attr(result, "different_codes") <- different_codes
  attr(result, "unclear_documents") <- their$sources$name[matches$unclear]
  if (!isTRUE(dry_run)) {
    action <- if (rows_written() > rows_before) "merge" else "merge_unchanged"
    # nothing merged, nothing to go back to: no backup that stays forever (EN-22)
    if (!is.null(backup_file) && action == "merge") log_event("backup", list(file = backup_file))
    log_event(action, list(file = basename(other), added = as.list(stats::setNames(result$added, result$what)),
                           conflicts = sum(result$conflicts)),
              desc = sprintf(.t("Projekt zusammengef\u00fchrt: %s (%d Codings, %d Memos neu)"), basename(other),
                             result$added[result$what == "codings"], result$added[result$what == "memos"]))
  }
  .end_step(save = !isTRUE(dry_run))
  finished <- TRUE
  if (!isTRUE(dry_run) && action == "merge_unchanged" && !is.null(backup_file)) unlink(backup_file, expand = FALSE)
  if (!isTRUE(dry_run)) .backup_if_due()   # R/backup.R
  result
}
