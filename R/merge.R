# jellyqda :: merge.R -- qda_merge(): bring the work of a team copy back
#
# Team workflow: one person sets up the project (documents, code system,
# coding guideline) and hands out copies (e.g. qda_intercoder_copy(), or
# simply the file). Everyone codes their part -- or imports and codes their
# own interviews. qda_merge() then takes everything from such a copy into
# the open project:
#
#   documents   matched by their frozen text (not by name); documents that
#               exist only in the copy are added (add_documents = TRUE)
#   codes       matched by their path ("Team / Support"); missing codes are
#               created below the right parent; empty guideline fields are
#               filled in
#   codings     added unless the same code already covers the same passage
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

#' A value, or `default` when it is NULL, empty or NA.
#' @param value a single value or NULL
#' @param default what to return instead
#' @return `value` or `default`
#' @noRd
.or <- function(value, default) if (is.null(value) || length(value) == 0 || is.na(value)) default else value

#' Variables from a meta_json string.
#' @param json meta_json text (NULL or invalid JSON give no variables)
#' @return named character vector
#' @noRd
.merge_vars <- function(json) {
  vars <- tryCatch(jsonlite::fromJSON(json %||% "{}")$variables, error = function(e) NULL)
  if (is.null(vars)) character() else { vars <- unlist(vars); stats::setNames(as.character(vars), names(vars)) }
}

#' Add the variables `theirs` to the meta_json `our_json`; existing values are kept.
#' @param our_json meta_json text of the open project's row
#' @param theirs named character vector of the other project's variables
#' @return list(json = new meta_json, added = number added, conflicts = number of different values)
#' @noRd
.merge_fill_vars <- function(our_json, theirs) {
  meta <- tryCatch(jsonlite::fromJSON(our_json %||% "{}"), error = function(e) list())
  if (is.null(meta$variables)) meta$variables <- list()
  added <- 0L; conflicts <- 0L
  for (var_name in names(theirs)) {
    current <- meta$variables[[var_name]]
    if (is.null(current)) { meta$variables[[var_name]] <- theirs[[var_name]]; added <- added + 1L }
    else if (!identical(as.character(current), theirs[[var_name]])) conflicts <- conflicts + 1L
  }
  list(json = .to_json(meta), added = added, conflicts = conflicts)
}

#' Merge another project file into the open project
#'
#' Takes documents, codes, codings, memos, variables, summary grid cells and
#' cases from another jellyqda project -- typically the copy a team member
#' coded -- into the open project. Documents are recognised by their text,
#' codes by their path; nothing that is already there is added twice, and
#' where both projects have a different value (a variable, a summary) the
#' open project keeps its own and the difference is counted as a conflict.
#'
#' Run it with `dry_run = TRUE` first to see what would be added. A real
#' merge writes a backup of the open project first ([qda_backup()]); it is
#' not undone with [qda_undo()] but by restoring that backup. The other file
#' is only read.
#'
#' @param other Path to the other `.jellyqda` file.
#' @param add_documents Logical; also add documents that exist only in the
#'   other project (default `TRUE`). With `FALSE` their codings are skipped.
#' @param dry_run Logical; only report what would be merged.
#' @param backup Logical; write a backup before merging (default `TRUE`).
#' @return A tibble with one row per kind of data: `what`, `added`,
#'   `already` (already there, skipped) and `conflicts`. Attributes `"file"`
#'   and `"dry_run"`.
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
#' qda_merge(copy)
#' qda_codings()[, c("source", "code")]
#' qda_close()
qda_merge <- function(other, add_documents = TRUE, dry_run = FALSE, backup = TRUE) {
  con <- qda_con()
  other <- normalizePath(other, mustWork = TRUE)
  if (identical(other, normalizePath(project_path(), mustWork = FALSE)))
    stop("That is the open project itself.", call. = FALSE)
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
  counts <- list()
  count <- function(what, added = 0L, already = 0L, conflicts = 0L) {
    so_far <- counts[[what]] %||% c(0L, 0L, 0L)
    counts[[what]] <<- so_far + c(added, already, conflicts)
  }
  if (!dry_run && isTRUE(backup)) qda_backup(quiet = TRUE)
  DBI::dbBegin(con)
  finished <- FALSE
  on.exit(if (!finished) try(DBI::dbRollback(con), silent = TRUE), add = TRUE)

  # --- documents: by text ------------------------------------------------------------
  text_hash <- function(x) vapply(x, digest::digest, character(1), algo = "md5", serialize = FALSE, USE.NAMES = FALSE)
  our_sources <- DBI::dbGetQuery(con, "SELECT id, name, meta_json FROM sources ORDER BY id")
  our_hashes <- text_hash(.frozen_texts(our_sources$id))
  source_map <- stats::setNames(rep(NA_integer_, nrow(their$sources)), their$sources$id)
  for (row in seq_len(nrow(their$sources))) {
    their_source <- their$sources[row, ]
    match_row <- match(text_hash(their_source$frozen_text), our_hashes)
    if (!is.na(match_row)) {
      source_map[[as.character(their_source$id)]] <- our_sources$id[match_row]
      filled <- .merge_fill_vars(DBI::dbGetQuery(con, "SELECT meta_json FROM sources WHERE id = ?",
                                                 params = list(our_sources$id[match_row]))$meta_json,
                                 .merge_vars(their_source$meta_json))
      if (filled$added > 0) DBI::dbExecute(con, "UPDATE sources SET meta_json = ? WHERE id = ?",
                                           params = list(filled$json, our_sources$id[match_row]))
      count("documents", already = 1L); count("variables", added = filled$added, conflicts = filled$conflicts)
    } else if (isTRUE(add_documents)) {
      taken_names <- DBI::dbGetQuery(con, "SELECT name FROM sources")$name
      meta <- tryCatch(jsonlite::fromJSON(their_source$meta_json %||% "{}"), error = function(e) list())
      meta$merged_from <- basename(other); meta$original <- NULL     # the original file is not copied along
      DBI::dbExecute(con, "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, ?, ?, ?)",
                     params = list(.unique_name(their_source$name, .mark_utf8(taken_names)), their_source$format,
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
  skipped_documents <- sum(is.na(source_map))

  # --- codes: by path, parents first ----------------------------------------------------
  code_tree <- .code_tree(transform(their$codes,
                                    color = ifelse(is.na(their$codes$color), "#E69F00", their$codes$color)))
  their_paths <- stats::setNames(.code_paths(their$codes), their$codes$id)
  code_map <- stats::setNames(rep(NA_integer_, nrow(their$codes)), their$codes$id)
  for (their_code_id in code_tree$id) {
    their_row <- their$codes[their$codes$id == their_code_id, ]
    our_codes <- DBI::dbGetQuery(con, "SELECT id, label, parent_id, description, anchor, coding_rule FROM codes")
    our_paths <- stats::setNames(.code_paths(our_codes), our_codes$id)
    match_row <- match(their_paths[[as.character(their_code_id)]], our_paths)
    if (!is.na(match_row)) {
      code_map[[as.character(their_code_id)]] <- our_codes$id[match_row]
      their_fields <- c(description = their_row$description, anchor = their_row$anchor,
                        coding_rule = their_row$coding_rule)
      current <- c(description = our_codes$description[match_row], anchor = our_codes$anchor[match_row],
                   coding_rule = our_codes$coding_rule[match_row])
      to_fill <- names(their_fields)[!is.na(their_fields) & nzchar(their_fields) & (is.na(current) | !nzchar(current))]
      for (field in to_fill) DBI::dbExecute(con, sprintf("UPDATE codes SET %s = ? WHERE id = ?", field),
                                            params = list(their_fields[[field]], our_codes$id[match_row]))
      count("codes", already = 1L)
    } else {
      parent_id <- if (is.na(their_row$parent_id)) NA_integer_ else code_map[[as.character(their_row$parent_id)]]
      DBI::dbExecute(con, "INSERT INTO codes (label, parent_id, color, description, anchor, coding_rule) VALUES (?, ?, ?, ?, ?, ?)",
                     params = list(their_row$label, parent_id, .or(their_row$color, "#E69F00"),
                                   .or(their_row$description, ""), .or(their_row$anchor, ""),
                                   .or(their_row$coding_rule, "")))
      code_map[[as.character(their_code_id)]] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      count("codes", added = 1L)
    }
  }

  # --- codings ---------------------------------------------------------------------------
  our_codings <- DBI::dbGetQuery(con, "SELECT source_id, code_id, start, end FROM codings")
  coding_keys <- paste(our_codings$source_id, our_codings$code_id, our_codings$start, our_codings$end)
  for (row in seq_len(nrow(their$codings))) {
    their_row <- their$codings[row, ]
    source_id <- source_map[[as.character(their_row$source_id)]]; code_id <- code_map[[as.character(their_row$code_id)]]
    if (is.na(source_id) || is.na(code_id)) next       # document not added (add_documents = FALSE)
    row_key <- paste(source_id, code_id, their_row$start, their_row$end)
    if (row_key %in% coding_keys) { count("codings", already = 1L); next }
    DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo, paraphrase, generalization) VALUES (?, ?, ?, ?, ?, ?, ?)",
                   params = list(source_id, code_id, their_row$start, their_row$end, .or(their_row$memo, ""),
                                 .or(their_row$paraphrase, ""), .or(their_row$generalization, "")))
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
                                 their_row$start, their_row$end, .or(their_row$created_at, .now()), their_row$updated_at))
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
    existing_case <- DBI::dbGetQuery(con, "SELECT id, meta_json FROM cases WHERE name = ?",
                                     params = list(their_row$name))
    if (nrow(existing_case)) {
      case_id <- existing_case$id; count("cases", already = 1L)
      filled <- .merge_fill_vars(existing_case$meta_json, .merge_vars(their_row$meta_json))
      if (filled$added > 0) DBI::dbExecute(con, "UPDATE cases SET meta_json = ? WHERE id = ?",
                                           params = list(filled$json, case_id))
      count("variables", added = filled$added, conflicts = filled$conflicts)
    } else {
      DBI::dbExecute(con, "INSERT INTO cases (name, description, meta_json) VALUES (?, ?, ?)",
                     params = list(their_row$name, .or(their_row$description, ""), .or(their_row$meta_json, "{}")))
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
  if (isTRUE(dry_run)) {
    DBI::dbRollback(con)
  } else {
    DBI::dbCommit(con)
    log_event("merge", list(file = basename(other), added = as.list(stats::setNames(result$added, result$what)),
                            conflicts = sum(result$conflicts)),
              desc = sprintf(.t("Projekt zusammengef\u00fchrt: %s (%d Codings, %d Memos neu)"), basename(other),
                             result$added[result$what == "codings"], result$added[result$what == "memos"]))
  }
  finished <- TRUE
  result
}
