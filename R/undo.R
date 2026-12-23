# jellyqda :: undo.R -- qda_undo(): revert the last action. Uses the
# snapshot-based history from history.R; events from older versions are
# reverted by .legacy_undo(). Redo: qda_redo() in history.R.

# Undo -----------------------------------------------------------------------
# The undo/redo stacks are computed from the audit trail in history.R
# (.history_state). New events carry a before/after snapshot and are reverted
# generically (.apply_changes). Events from older jellyqda versions have no
# snapshot; they are reverted by .legacy_undo() below (the original logic).

#' Undo the last action
#'
#' Reverts the most recent action. Every content change can be undone:
#' codings (add, delete, memo), memos, codes (add, rename, move and
#' **delete** -- including all sub-codes, codings and summaries that were
#' removed with it), document variables, summaries and segment changes.
#' System actions (`import`, `export`, `backup`, `auto_snapshot`, project
#' open/close) are not undoable. Repeated calls walk backwards through the
#' history; [qda_redo()] re-applies undone actions. In the app: button
#' "Undo" or Ctrl+Z, redo with Ctrl+Y.
#'
#' Actions recorded by older jellyqda versions (without snapshot) are
#' reverted with the previous per-action logic where possible.
#'
#' @return Invisibly, a one-row tibble: `undone` (action that was reverted) and
#'   `detail` (human-readable description).
#' @seealso [qda_redo()], [qda_history()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Theme A")
#' qda_code(1, "Theme A", segment = 1)
#' qda_undo()  # removes the coding again
#' qda_undo()  # removes the code again
#' qda_redo()  # the code is back
#' qda_codes()$label
#' qda_close()
qda_undo <- function() {
  state <- .history_state()
  if (nrow(state$undo) == 0) {
    return(invisible(tibble::tibble(undone = "nothing", detail = "no undoable action")))
  }
  event <- state$undo[nrow(state$undo), , drop = FALSE]
  action <- event$action
  .in_one_step({
    if (grepl("\"changes\"", event$details, fixed = TRUE)) {
      .apply_changes(.changes_from_json(event$details), "before")
      description <- .describe_event(action, event$details)
    } else {
      description <- .legacy_undo(action, event$details)
    }
    log_event("undo", list(undid_event_id = event$id, action = action, detail = description))
  })
  invisible(tibble::tibble(undone = action, detail = description))
}

#' Original per-action undo for events without snapshot (older versions).
#' In: `action` (the event's action), `details_json` (its details).
#' Out: a short description of what was reverted; stops for an action it
#' cannot undo.
#' @noRd
.legacy_undo <- function(action, details_json) {
  con <- qda_con()
  details <- jsonlite::fromJSON(details_json, simplifyVector = FALSE)
  description <- switch(action,
    coding_add = {
      DBI::dbExecute(con, "DELETE FROM codings WHERE id = ?", params = list(details$coding_id))
      sprintf("coding #%s deleted", details$coding_id)
    },
    coding_delete = {
      DBI::dbExecute(con, "
        INSERT INTO codings (id, source_id, code_id, start, end, memo)
        VALUES (?, ?, ?, ?, ?, ?)",
        params = list(details$coding_id, details$source_id, details$code_id, details$start, details$end,
                      if (is.null(details$memo)) "" else details$memo))
      sprintf("coding #%s restored", details$coding_id)
    },
    coding_memo = {
      DBI::dbExecute(con, "UPDATE codings SET memo = ? WHERE id = ?",
                     params = list(if (is.null(details$old_memo)) "" else details$old_memo, details$coding_id))
      sprintf("memo of coding #%s reverted", details$coding_id)
    },
    memo_add = {
      DBI::dbExecute(con, "DELETE FROM memos WHERE id = ?", params = list(details$memo_id))
      sprintf("memo #%s deleted", details$memo_id)
    },
    memo_delete = {
      DBI::dbExecute(con, "INSERT INTO memos (id, text_, created_at) VALUES (?, ?, ?)",
                     params = list(details$memo_id, details$text, details$created_at))
      sprintf("memo #%s restored", details$memo_id)
    },
    memo_update = {
      DBI::dbExecute(con, "UPDATE memos SET text_ = ? WHERE id = ?",
                     params = list(if (is.null(details$old_text)) "" else details$old_text, details$memo_id))
      sprintf("memo #%s text reverted", details$memo_id)
    },
    code_add = {
      n_subcodes <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM codes WHERE parent_id = ?",
                                 params = list(details$code_id))$n
      n_codings <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM codings WHERE code_id = ?",
                               params = list(details$code_id))$n
      if (n_subcodes > 0 || n_codings > 0) {
        stop("Cannot undo code_add: the code now has sub-codes or codings. Delete those first.",
             call. = FALSE)
      }
      DBI::dbExecute(con, "DELETE FROM codes WHERE id = ?", params = list(details$code_id))
      sprintf("code '%s' (#%s) deleted", details$label, details$code_id)
    },
    code_rename = {
      DBI::dbExecute(con, "UPDATE codes SET label = ? WHERE id = ?",
                     params = list(details$old_label, details$code_id))
      sprintf("code #%s renamed back to '%s'", details$code_id, details$old_label)
    },
    code_move = {
      DBI::dbExecute(con, "UPDATE codes SET parent_id = ? WHERE id = ?",
                     params = list(if (is.null(details$old_parent_id)) NA_integer_ else details$old_parent_id,
                                   details$code_id))
      sprintf("code #%s moved back", details$code_id)
    },
    {
      stop(sprintf("Action '%s' is not undoable.", action), call. = FALSE)
    }
  )
  description
}
