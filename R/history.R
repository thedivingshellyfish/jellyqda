# jellyqda :: history.R -- snapshot-based undo / redo
#
# Idea: every undoable action stores, in its audit-trail event
# (events.details), a snapshot of the affected database rows BEFORE and AFTER
# the action:
#
#   details$changes = list(
#     list(table = "codings", before = <rows>, after = <rows>),
#     list(table = "codes",   before = <rows>, after = <rows>), ...)
#
# Undo  = restore the "before" rows of the last action.
# Redo  = restore the "after"  rows of the last undone action.
#
# This works the same way for every action (codings, codes incl. cascading
# deletes, memos, variables, summaries, segments ...) -- no per-action undo
# code needed. Events written by older jellyqda versions have no snapshot;
# for those the old per-action logic in undo.R (.legacy_undo) is used.
#
# The undo/redo stacks are not stored separately; they are recomputed from
# the events table (.history_state), so the history survives restarts and is
# part of the audit trail.

# Snapshots ------------------------------------------------------------------

# Columns stored in snapshots. sources: only meta_json (variables), never the
# (possibly huge and anyway immutable) frozen text.
.SNAPSHOT_COLUMNS <- list(
  sources   = c("id", "meta_json"),
  codes     = c("id", "label", "parent_id", "color", "description", "anchor", "coding_rule"),
  codings   = c("id", "source_id", "code_id", "start", "end", "memo", "paraphrase", "generalization"),
  memos     = c("id", "kind", "title", "text_", "source_id", "code_id", "start", "end",
                "created_at", "updated_at"),
  summaries = c("id", "code_id", "source_id", "text_", "updated_at"),
  segments  = c("id", "source_id", "start", "end"),
  cases     = c("id", "name", "description", "meta_json"),
  case_members = c("id", "case_id", "source_id", "start", "end")
)

# Order in which tables are written when restoring (parents before children)
# and deleted (children before parents).
.SNAPSHOT_TABLE_ORDER <- c("sources", "codes", "codings", "memos", "summaries", "segments",
                           "cases", "case_members")

#' Read the current rows of a table, only the columns kept in snapshots.
#' In: `table` (name, one of .SNAPSHOT_COLUMNS), `ids` (row ids; NA and
#' repeated ids are ignored).
#' Out: a data frame, sorted by id; no rows (but all columns) if `ids` is empty.
#' @noRd
.snapshot_rows <- function(table, ids) {
  columns <- .SNAPSHOT_COLUMNS[[table]]
  ids <- unique(as.integer(ids[!is.na(ids)]))
  if (length(ids) == 0) {
    return(DBI::dbGetQuery(qda_con(), sprintf(
      "SELECT %s FROM %s WHERE 0", paste0("\"", columns, "\"", collapse = ", "), table)))
  }
  DBI::dbGetQuery(qda_con(), sprintf(
    "SELECT %s FROM %s WHERE id IN (%s) ORDER BY id",
    paste0("\"", columns, "\"", collapse = ", "), table, paste(ids, collapse = ",")))
}

#' One change record for log_event(changes = ...).
#' In: `table` (name), `before` and `after` (rows from .snapshot_rows()).
#' Out: list(table, before, after).
#' @noRd
.change_record <- function(table, before, after) {
  list(table = table, before = before, after = after)
}

# Restore ----------------------------------------------------------------------

#' Rows of a snapshot as data frame. Handles the JSON round trip: an empty
#' snapshot comes back as list(), missing values as missing fields.
#' In: `x` (rows: data frame, list, NULL), `table` (name).
#' Out: a data frame with exactly the snapshot columns of `table`, in their
#' order; missing columns are NA.
#' @noRd
.snapshot_as_table <- function(x, table) {
  columns <- .SNAPSHOT_COLUMNS[[table]]
  if (is.null(x) || length(x) == 0) {
    table_rows <- as.data.frame(stats::setNames(replicate(length(columns), logical(), simplify = FALSE), columns))
    return(table_rows)
  }
  table_rows <- as.data.frame(x, stringsAsFactors = FALSE)
  for (column in setdiff(columns, names(table_rows))) table_rows[[column]] <- NA
  table_rows[, columns, drop = FALSE]
}

#' Bring the given tables into state `which` ("before" or "after") of a
#' change list. Rows present in the other state but not in the target state
#' are deleted; all target rows are inserted or updated (upsert, so existing
#' rows are never deleted+reinserted, which would trigger ON DELETE CASCADE).
#' In: `changes` (list of .change_record() entries), `which` ("before" for
#' undo, "after" for redo).
#' Out: invisible NULL; the database is changed in one step (R/steps.R).
#' @noRd
.apply_changes <- function(changes, which = c("before", "after")) {
  which <- match.arg(which)
  other_state <- if (which == "before") "after" else "before"
  con <- qda_con()
  tables <- vapply(changes, function(change) change$table, character(1))
  write_order <- order(match(tables, .SNAPSHOT_TABLE_ORDER))
  delete_order <- rev(write_order)
  .in_one_step({
    # foreign keys are checked at COMMIT, so e.g. a code and its sub-codes
    # can be restored in any order
    DBI::dbExecute(con, "PRAGMA defer_foreign_keys = ON")
    for (change_index in write_order) {
      change <- changes[[change_index]]; table <- change$table
      target_rows <- .snapshot_as_table(change[[which]], table)
      if (nrow(target_rows) == 0) next
      columns <- names(target_rows)
      quoted_columns <- paste0("\"", columns, "\"")
      update_columns <- setdiff(columns, "id")
      sql <- sprintf(
        "INSERT INTO %s (%s) VALUES (%s) ON CONFLICT(id) DO UPDATE SET %s",
        table, paste(quoted_columns, collapse = ", "), paste(rep("?", length(columns)), collapse = ", "),
        paste(sprintf("\"%s\" = excluded.\"%s\"", update_columns, update_columns), collapse = ", "))
      if (table == "sources") {
        # sources are never created or deleted by undo; only update variables
        sql <- "UPDATE sources SET meta_json = ? WHERE id = ?"
        for (row in seq_len(nrow(target_rows))) {
          meta_json <- .keep_original_name(target_rows$meta_json[row], target_rows$id[row])
          DBI::dbExecute(con, sql, params = list(meta_json, target_rows$id[row]))
        }
        next
      }
      for (row in seq_len(nrow(target_rows))) {
        DBI::dbExecute(con, sql, params = unname(as.list(target_rows[row, , drop = FALSE])))
      }
    }
    for (change_index in delete_order) {
      change <- changes[[change_index]]; table <- change$table
      if (table == "sources") next
      removed_ids <- setdiff(.snapshot_as_table(change[[other_state]], table)$id,
                             .snapshot_as_table(change[[which]], table)$id)
      if (length(removed_ids) > 0) {
        DBI::dbExecute(con, sprintf("DELETE FROM %s WHERE id IN (%s)", table,
                                    paste(as.integer(removed_ids), collapse = ",")))
      }
    }
  })
  invisible(NULL)
}

#' The details of a document from a snapshot, with the file name of its original
#' as it is now. No step changes that name, but a backup does ("a\\b.txt" is
#' "a_b.txt" in it, EN-38): undo would bring back a name that is not there (EN-39).
#' In: `meta_json` (from the snapshot), `source_id`. Out: `meta_json` to write.
#' @noRd
.keep_original_name <- function(meta_json, source_id) {
  now <- DBI::dbGetQuery(qda_con(), "SELECT meta_json FROM sources WHERE id = ?", params = list(source_id))$meta_json
  original <- as.list(if (length(now)) .read_details(now))$original
  details <- .read_details(meta_json)
  if (length(original) != 1 || is.null(details) || identical(details$original, original)) return(meta_json)
  details$original <- original
  as.character(.to_json(details))
}

# History state -----------------------------------------------------------------

# Actions that can be undone (if they carry a snapshot or the legacy logic
# in undo.R knows them).
.UNDOABLE <- c("coding_add", "coding_delete", "coding_memo", "coding_update",
               "memo_add", "memo_delete", "memo_update",
               "code_add", "code_rename", "code_delete", "code_move", "code_update", "code_merge",
               "source_var_set", "source_var_del", "summary_set",
               "segments_set", "segment_split", "segment_merge", "segment_adjust",
               "case_add", "case_update", "case_delete", "case_assign", "case_unassign",
               "case_var_set", "case_var_del", "cases_build")

# Actions nothing before them can be undone: the one-time memo migration (old
# events may reference the removed reserved 'Memo' code) and a merge (undoing
# an older code_add would delete the merged codings of that code as well)
.UNDO_BARRIERS <- c("memo_migrate", "merge")

# Legacy events (no snapshot) that the old logic can undo.
.LEGACY_UNDOABLE <- c("coding_add", "coding_delete", "coding_memo", "memo_add",
                      "memo_delete", "memo_update", "code_add", "code_rename", "code_move")

#' Recompute the undo and redo stacks from the audit trail.
#'
#' Walks the events in order (only those added since the last call, see
#' below): an undoable action is pushed on the undo stack
#' (and clears the redo stack, as in every editor); 'undo' moves the event
#' to the redo stack; 'redo' moves it back.
#' @return list(undo = data.frame, redo = data.frame), each with columns
#'   id, action, details (JSON) -- last element = next to undo / redo; only
#'   the last element carries its details (the others may be NA).
#' @noRd
.history_state <- function() {
  # Incremental: events are only ever appended, so the stacks of the last
  # call are kept (per open project, .jellyqda_env$hist; reset by
  # qda_open/qda_close) and only the new events are walked. In a project with
  # thousands of actions, re-walking everything cost time on every action.
  cache <- .jellyqda_env$hist
  # cache: max_id (last event walked), undo / redo (event ids), action (event id -> action name)
  if (is.null(cache)) cache <- list(max_id = 0L, undo = integer(), redo = integer(), action = character())
  # details (with before/after snapshots) can be large: read them only for
  # undo/redo events (to know which event they refer to) and, at the end,
  # for the last entry of each stack; has_snap is computed in SQL
  events <- DBI::dbGetQuery(qda_con(), sprintf(
    "SELECT id, action,
            CASE WHEN action IN ('undo', 'redo') THEN details ELSE NULL END AS details,
            instr(details, '\"changes\"') > 0 AS has_snap
     FROM events
     WHERE id > %d AND action IN ('undo', 'redo', %s) ORDER BY id",
    as.integer(cache$max_id), paste0("'", c(.UNDO_BARRIERS, .UNDOABLE), "'", collapse = ",")))
  undo <- cache$undo; redo <- cache$redo
  for (i in seq_len(nrow(events))) {
    event_action <- events$action[i]
    if (event_action %in% .UNDO_BARRIERS) { undo <- integer(); redo <- integer(); next }
    if (event_action == "undo" || event_action == "redo") {
      details <- .from_json(events$details[i])
      event_id <- if (event_action == "undo") details$undid_event_id else details$redid_event_id
      if (is.null(event_id)) next
      if (event_action == "undo") { undo <- setdiff(undo, event_id); redo <- c(redo, event_id) }
      else { redo <- setdiff(redo, event_id); undo <- c(undo, event_id) }
    } else {
      has_snap <- isTRUE(as.logical(events$has_snap[i]))
      # legacy events without snapshot that the old logic cannot undo are
      # skipped, so they never block the undo stack
      if (has_snap || event_action %in% .LEGACY_UNDOABLE) {
        undo <- c(undo, events$id[i]); redo <- integer()
      }
    }
  }
  action <- cache$action
  keep <- !events$action %in% c("undo", "redo", .UNDO_BARRIERS)
  if (any(keep)) action[as.character(events$id[keep])] <- events$action[keep]
  .jellyqda_env$hist <- list(max_id = max(c(cache$max_id, events$id)), undo = undo, redo = redo,
                             action = action)
  # stack_table(): event ids of one stack -> data frame id, action, details
  stack_table <- function(event_ids) {
    if (length(event_ids) == 0) return(data.frame(id = integer(), action = character(), details = character()))
    out <- data.frame(id = as.integer(event_ids), action = unname(action[as.character(event_ids)]),
                      details = NA_character_, stringsAsFactors = FALSE)
    # full details only for the last entry (the next one to undo / redo)
    last <- nrow(out)
    out$details[last] <- DBI::dbGetQuery(qda_con(), "SELECT details FROM events WHERE id = ?",
                                         params = list(out$id[last]))$details
    out
  }
  list(undo = stack_table(undo), redo = stack_table(redo))
}

# German, human-readable labels for the undo/redo tooltips: one per action in .UNDOABLE (test F-10) ---

.ACTION_DE <- c(
  coding_add = "Coding hinzugef\u00fcgt", coding_delete = "Coding gel\u00f6scht",
  coding_memo = "Kommentar zum Coding ge\u00e4ndert", coding_update = "Coding ge\u00e4ndert",
  memo_add = "Memo angelegt", memo_delete = "Memo gel\u00f6scht", memo_update = "Memo ge\u00e4ndert",
  code_add = "Code angelegt", code_rename = "Code umbenannt", code_delete = "Code gel\u00f6scht",
  code_move = "Code verschoben", code_update = "Code ge\u00e4ndert", code_merge = "Codes zusammengef\u00fchrt",
  source_var_set = "Variable gesetzt", source_var_del = "Variable gel\u00f6scht",
  summary_set = "Summary-Grid ge\u00e4ndert", segments_set = "Segmente neu eingeteilt",
  segment_split = "Segment geteilt", segment_merge = "Segmente zusammengef\u00fchrt",
  segment_adjust = "Segmentgrenze verschoben",
  case_add = "Fall angelegt", case_update = "Fall bearbeitet", case_delete = "Fall gel\u00f6scht",
  case_assign = "Dem Fall zugeordnet", case_unassign = "Aus dem Fall genommen",
  case_var_set = "Fallvariable gesetzt", case_var_del = "Fallvariable gel\u00f6scht",
  cases_build = "F\u00e4lle angelegt")

#' Short description of an event, e.g. "Coding hinzugefuegt: 'Thema A' in
#' interview_01.txt (Zeichen 120-340)". New events carry details$desc.
#' In: `action` (action name), `details_json` (the event's details as JSON).
#' Out: one string in the app language; without details$desc the label of
#' the action (or the action name itself) and, if known, the label or key.
#' @noRd
.describe_event <- function(action, details_json) {
  details <- tryCatch(.from_json(details_json), error = function(error) list())
  if (!is.null(details$desc) && nzchar(details$desc)) return(details$desc)
  # [action], not [[action]]: an action without label gives NA instead of an error (ST-24)
  label <- if (is.na(.ACTION_DE[action])) action else .t(.ACTION_DE[[action]])
  extra <- details$label %||% details$new_label %||% details$key %||% NULL
  if (!is.null(extra)) paste0(label, ": '", extra, "'") else label
}

# Public API ---------------------------------------------------------------------

#' What would undo / redo do next?
#'
#' @return A list with `undo` and `redo`: each either `NULL` (nothing to
#'   undo/redo) or a description string such as
#'   `"Coding hinzugefuegt: 'Thema A' in interview_01.txt (Zeichen 120-340)"`;
#'   and `n_undo`, `n_redo`: how many actions can be undone / redone.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_history()$undo   # what the next qda_undo() would revert
#' qda_close()
qda_history <- function() {
  state <- .history_state()
  # describe_last(): the description of the last entry of a stack, NULL if it is empty
  describe_last <- function(stack) {
    if (nrow(stack) == 0) return(NULL)
    last <- nrow(stack)
    .describe_event(stack$action[last], stack$details[last])
  }
  list(undo = describe_last(state$undo), redo = describe_last(state$redo),
       n_undo = nrow(state$undo), n_redo = nrow(state$redo))
}

#' Redo the last undone action
#'
#' Re-applies the action that the last [qda_undo()] reverted. Like in every
#' editor, the redo list is cleared as soon as a new action is done.
#'
#' @return Invisibly, a one-row tibble `redone` (action) and `detail`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_undo()  # oops
#' qda_redo()  # back again
#' qda_close()
qda_redo <- function() {
  state <- .history_state()
  if (nrow(state$redo) == 0) {
    return(invisible(tibble::tibble(redone = "nothing", detail = "nothing to redo")))
  }
  last <- nrow(state$redo)
  event <- state$redo[last, , drop = FALSE]
  if (!grepl("\"changes\"", event$details, fixed = TRUE)) {
    stop(.t("Diese Aktion stammt aus einer \u00e4lteren jellyqda-Version und kann nicht wiederholt werden."),
         call. = FALSE)
  }
  description <- .describe_event(event$action, event$details)
  .in_one_step({
    .apply_changes(.changes_from_json(event$details), "after")
    log_event("redo", list(redid_event_id = event$id, action = event$action, detail = description))
  })
  invisible(tibble::tibble(redone = event$action, detail = description))
}

#' Parse details$changes from an event's JSON into a list of change records
#' list(table, before = data.frame, after = data.frame). Parsed without
#' jsonlite's automatic simplification, so the result is always predictable.
#' In: `json` (an event's details). Out: the list of change records.
#' @noRd
.changes_from_json <- function(json) {
  parsed <- .from_json(json, simplifyVector = FALSE)
  lapply(parsed$changes, function(change) {
    list(table = change$table, before = .json_rows_to_table(change$before, change$table),
         after = .json_rows_to_table(change$after, change$table))
  })
}

#' Rows of one table in an event's JSON as a snapshot data frame.
#' In: `rows` (a list of lists, as parsed without simplification; null =
#' missing value), `table` (table name). Out: the rows as data frame with the
#' columns of the table's snapshot (.snapshot_as_table()).
#' @noRd
.json_rows_to_table <- function(rows, table) {
  if (length(rows) == 0) return(.snapshot_as_table(NULL, table))
  .snapshot_as_table(do.call(rbind, lapply(rows, .json_row_to_frame)), table)
}

#' One JSON row (a list; NULL = missing value) as a one-row data frame.
#' @noRd
.json_row_to_frame <- function(row) {
  as.data.frame(lapply(row, function(value) if (is.null(value)) NA else value), stringsAsFactors = FALSE)
}
