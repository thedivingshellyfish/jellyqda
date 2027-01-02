# jellyqda :: memos.R -- memos of four kinds
#
#   kind        reference               typical content
#   ----------  ----------------------  ------------------------------------
#   "passage"   source + start/end      idea about exactly this text passage
#   "document"  source                  postscript, context, case summary
#   "code"      code                    definition, anchor example, rule
#   "project"   --                      research diary, theoretical notes
#
# In addition every coding can carry a short comment (codings.memo, see
# coding.R); the app lists those as "Kommentare zu Codings".
#
# Older jellyqda versions stored passage memos as codings with a reserved
# code "Memo". .migrate_memo_codings() converts them once, when a project is
# opened (see open.R), and removes the reserved code.

# the four kinds of memo and their German names (translated with .t() for display)
.MEMO_KINDS <- c(passage = "Textstelle", document = "Dokument", code = "Code",
                 project = "Projekt")

# Create ------------------------------------------------------------------------

#' Add a memo
#'
#' Creates a memo of one of four kinds. The kind follows from the arguments
#' unless given explicitly: `start`/`end` (with `source`) -> passage memo,
#' only `source` -> document memo, `code` -> code memo, nothing -> project
#' memo (as in earlier versions: `qda_memo_add("text")`).
#'
#' @param text_ Memo text.
#' @param source Source id or name (passage and document memos).
#' @param start,end 1-based character offsets of the passage (passage memos).
#' @param code Code id or label (code memos).
#' @param title Optional short title.
#' @param kind Optional, one of `"passage"`, `"document"`, `"code"`,
#'   `"project"`.
#' @return Invisibly, a one-row tibble with the new memo.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_memo_add("Sharpen question 3 of the guide")                  # project
#' qda_memo_add("Calm atmosphere, interviewee nervous", source = 1)  # document
#' qda_memo_add("Only code explicit statements", code = "SME",
#'              title = "Coding rule")                                # code
#' qda_memo_add("Turning point?", source = 1, start = 120, end = 200)  # passage
#' qda_memos()
#' qda_close()
qda_memo_add <- function(text_, source = NULL, start = NULL, end = NULL, code = NULL,
                         title = "", kind = NULL) {
  con <- qda_con()
  .check_string(text_, "text_"); .check_string(title, "title")   # stress test ST-14
  if (is.null(kind)) {
    kind <- if (!is.null(start) || !is.null(end)) "passage"
            else if (!is.null(source)) "document"
            else if (!is.null(code)) "code"
            else "project"
  }
  kind <- match.arg(kind, names(.MEMO_KINDS))
  # what the memo refers to; reference: its place in words, for the description of the undo step
  source_id <- NA_integer_; code_id <- NA_integer_; memo_start <- NA_integer_; memo_end <- NA_integer_
  reference <- ""
  if (kind %in% c("passage", "document")) {
    if (is.null(source)) stop(sprintf("A %s memo needs `source`.", kind), call. = FALSE)
    source_row <- .resolve_source(source); source_id <- source_row$id; reference <- source_row$name
  }
  if (kind == "passage") {
    memo_start <- as.integer(start); memo_end <- as.integer(end)
    text_length <- nchar(source_row$frozen_text, type = "chars")
    if (length(memo_start) != 1 || length(memo_end) != 1 || is.na(memo_start) || is.na(memo_end) ||
        memo_start < 1L || memo_end > text_length || memo_start > memo_end) {
      stop(sprintf("Invalid offsets start=%s, end=%s for source '%s' (%d chars).",
                   format(start), format(end), source_row$name, text_length), call. = FALSE)
    }
    reference <- sprintf(.t("%s, Zeichen %d-%d"), source_row$name, memo_start, memo_end)
  }
  if (kind == "code") {
    if (is.null(code)) stop("A code memo needs `code`.", call. = FALSE)
    code_row <- .resolve_code(code); code_id <- code_row$id; reference <- code_row$label
  }
  now <- .now()
  .in_one_step({
    DBI::dbExecute(con, "
      INSERT INTO memos (kind, title, text_, source_id, code_id, start, end, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
      params = list(kind, as.character(title), as.character(text_), source_id, code_id, memo_start, memo_end, now, now))
    memo_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
    log_event("memo_add", list(memo_id = memo_id, kind = kind, text = as.character(text_)),
              changes = list(.change_record("memos", .snapshot_rows("memos", integer()),
                                            .snapshot_rows("memos", memo_id))),
              desc = sprintf(.t("%s-Memo angelegt%s"), .t(.MEMO_KINDS[[kind]]),
                             if (nzchar(reference)) paste0(" (", reference, ")") else ""))
  })
  invisible(.memo_row(memo_id))
}

# Read --------------------------------------------------------------------------

#' List memos
#'
#' @param kind Optional filter: one or more of `"passage"`, `"document"`,
#'   `"code"`, `"project"`.
#' @param source Optional source id/name: only memos referring to it
#'   (passage and document memos).
#' @param code Optional code id/label: only memos of this code.
#' @return A tibble: `id`, `kind`, `title`, `text_`, `source_id`, `source`,
#'   `code_id`, `code`, `start`, `end`, `passage` (the memo'd text for
#'   passage memos), `created_at`, `updated_at`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_memo_add("Research diary entry")
#' qda_memo_add("Definition of SME", code = "SME")
#' qda_memos()
#' qda_memos(kind = "code")
#' qda_close()
qda_memos <- function(kind = NULL, source = NULL, code = NULL) {
  con <- qda_con()
  rows <- DBI::dbGetQuery(con, "
    SELECT m.id, m.kind, m.title, m.text_, m.source_id, s.name AS source,
           m.code_id, k.label AS code, m.start, m.end,
           m.created_at, IFNULL(m.updated_at, m.created_at) AS updated_at
    FROM memos m
    LEFT JOIN sources s ON s.id = m.source_id
    LEFT JOIN codes k ON k.id = m.code_id
    ORDER BY m.id")
  if (!is.null(kind)) rows <- rows[rows$kind %in% kind, , drop = FALSE]
  if (!is.null(source)) {
    rows <- rows[!is.na(rows$source_id) & rows$source_id == .resolve_source(source)$id, , drop = FALSE]
  }
  if (!is.null(code)) rows <- rows[!is.na(rows$code_id) & rows$code_id == .resolve_code(code)$id, , drop = FALSE]
  # the quoted text passage, only for passage memos
  is_passage <- rows$kind == "passage" & !is.na(rows$start)
  passage <- .passages(ifelse(is_passage, rows$source_id, NA), rows$start, rows$end)
  tibble::tibble(
    id = rows$id, kind = rows$kind, title = rows$title, text_ = rows$text_,
    source_id = rows$source_id, source = rows$source, code_id = rows$code_id, code = rows$code,
    start = rows$start, end = rows$end, passage = passage,
    created_at = rows$created_at, updated_at = rows$updated_at
  )
}

# Update / delete -------------------------------------------------------------------

#' Delete a memo
#'
#' @param memo Memo id.
#' @return Invisibly `NULL`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' m <- qda_memo_add("A thought")
#' qda_memo_delete(m$id)
#' nrow(qda_memos())
#' qda_close()
qda_memo_delete <- function(memo) {
  con <- qda_con()
  memo_id <- .memo_id(memo)
  memo_row <- DBI::dbGetQuery(con, "SELECT id, kind, text_, created_at FROM memos WHERE id = ?",
                         params = list(memo_id))
  if (nrow(memo_row) == 0) stop(sprintf("No memo found with id '%s'.", memo), call. = FALSE)
  before <- .snapshot_rows("memos", memo_id)
  .in_one_step({
    DBI::dbExecute(con, "DELETE FROM memos WHERE id = ?", params = list(memo_id))
    log_event("memo_delete", list(memo_id = memo_id, text = memo_row$text_[1], created_at = memo_row$created_at[1]),
              changes = list(.change_record("memos", before, .snapshot_rows("memos", integer()))),
              desc = sprintf(.t("%s-Memo #%d gel\u00f6scht"), .t(.MEMO_KINDS[[memo_row$kind[1]]]), memo_id))
  })
  invisible(NULL)
}

#' Edit an existing memo
#'
#' @param memo Memo id.
#' @param text_ New memo text (`NULL` = keep).
#' @param title New title (`NULL` = keep).
#' @return Invisibly, a one-row tibble with the updated memo.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' m <- qda_memo_add("A first thought")
#' qda_memo_update(m$id, text_ = "A better thought", title = "Idea")
#' qda_memos()[, c("title", "text_")]
#' qda_close()
qda_memo_update <- function(memo, text_ = NULL, title = NULL) {
  con <- qda_con()
  memo_id <- .memo_id(memo)
  .check_string(text_, "text_", null_ok = TRUE); .check_string(title, "title", null_ok = TRUE)
  memo_row <- DBI::dbGetQuery(con, "SELECT id, kind, title, text_ FROM memos WHERE id = ?",
                         params = list(memo_id))
  if (nrow(memo_row) == 0) stop(sprintf("No memo found with id '%s'.", memo), call. = FALSE)
  if (identical(as.character(text_ %||% memo_row$text_), memo_row$text_[1]) &&
      identical(as.character(title %||% memo_row$title), memo_row$title[1])) {   # unchanged: no undo step (ST-6)
    return(invisible(.memo_row(memo_id)))
  }
  before <- .snapshot_rows("memos", memo_id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE memos SET text_ = ?, title = ?, updated_at = ? WHERE id = ?",
                   params = list(as.character(text_ %||% memo_row$text_), as.character(title %||% memo_row$title),
                                 .now(), memo_id))
    log_event("memo_update", list(memo_id = memo_id, text = as.character(text_ %||% memo_row$text_),
                                  old_text = memo_row$text_[1]),
              changes = list(.change_record("memos", before, .snapshot_rows("memos", memo_id))),
              desc = sprintf(.t("%s-Memo #%d ge\u00e4ndert"), .t(.MEMO_KINDS[[memo_row$kind[1]]]), memo_id))
  })
  invisible(.memo_row(memo_id))
}

#' A memo is given by its numeric id; anything else gets a clear message
#' instead of the warning "NAs introduced by coercion" (ST-8).
#' In: `memo` (the id as number or text). Out: the id as whole number.
#' @noRd
.memo_id <- function(memo) {
  .check_one(memo, "memo")
  memo_id <- suppressWarnings(as.numeric(as.character(memo)))
  if (is.na(memo_id)) {
    stop(sprintf("No memo found with id '%s' (memos are given by their number).", memo), call. = FALSE)
  }
  .whole_id(memo_id, "memo")   # R/utils.R
}

#' One memo as qda_memos() shows it. Read once: with two reads, another program could
#' add a memo in between, and the row was not found (ST-98).
#' In: `memo_id`. Out: tibble, one row.
#' @noRd
.memo_row <- function(memo_id) {
  memos <- qda_memos()
  memos[memos$id == memo_id, , drop = FALSE]
}

# Migration from older versions ----------------------------------------------------------

#' Older versions stored passage memos as codings with the reserved code
#' "Memo" (top level). Convert each of them into a passage memo (same
#' passage, memo text, creation time from the audit trail if available) and
#' remove the reserved code if nothing else uses it. Runs once per project;
#' logged as "memo_migrate" (a barrier for undo, see history.R).
#' @noRd
.migrate_memo_codings <- function() {
  con <- qda_con()
  # same rule as the old app (memo_code_id): a top-level code named "Memo"
  memo_code <- DBI::dbGetQuery(con, "SELECT id FROM codes WHERE label = 'Memo' AND IFNULL(parent_id, 0) = 0")
  if (nrow(memo_code) == 0) return(invisible(0L))
  memo_code_id <- memo_code$id[1]
  rows <- DBI::dbGetQuery(con, "SELECT id, source_id, start, end, memo FROM codings WHERE code_id = ?",
                          params = list(memo_code_id))
  n_subcodes <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM codes WHERE parent_id = ?",
                             params = list(memo_code_id))$n
  # a "Memo" code with sub-codes was clearly built by hand -> leave it alone
  if (n_subcodes > 0) return(invisible(0L))
  # created_at_of(): when the coding was added (from the audit trail), else now
  created_at_of <- function(coding_id) {
    events <- DBI::dbGetQuery(con, "SELECT created_at FROM events WHERE action = 'coding_add'
                                AND details LIKE ? ORDER BY id LIMIT 1",
                          params = list(sprintf('%%"coding_id":%d,%%', coding_id)))
    if (nrow(events) == 0) .now() else events$created_at[1]
  }
  .in_one_step({
    for (i in seq_len(nrow(rows))) {
      created_at <- created_at_of(rows$id[i])
      DBI::dbExecute(con, "
        INSERT INTO memos (kind, title, text_, source_id, start, end, created_at, updated_at)
        VALUES ('passage', '', ?, ?, ?, ?, ?, ?)",
        params = list(rows$memo[i], rows$source_id[i], rows$start[i], rows$end[i], created_at, created_at))
    }
    DBI::dbExecute(con, "DELETE FROM codings WHERE code_id = ?", params = list(memo_code_id))
    DBI::dbExecute(con, "DELETE FROM summaries WHERE code_id = ?", params = list(memo_code_id))
    DBI::dbExecute(con, "DELETE FROM codes WHERE id = ?", params = list(memo_code_id))
    log_event("memo_migrate", list(converted = nrow(rows), removed_code_id = memo_code_id),
              desc = sprintf(.t("%d Memo-Markierungen in Textstellen-Memos umgewandelt"), nrow(rows)))
  })
  invisible(nrow(rows))
}
