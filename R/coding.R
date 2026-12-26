# jellyqda :: coding.R -- codings: qda_code(), qda_codings(), qda_coding_delete(),
# qda_coding_set_memo(), qda_coding_recode(), qda_segments()
# Offsets are 1-based character positions into sources.frozen_text and are
# validated against the frozen text length. Memos on passages are separate
# (memos.R); every coding can carry a short comment (column memo).

# Codings --------------------------------------------------------------------

#' Assign a code to a passage of a source
#'
#' Address a passage either by **segment number** (as shown in
#' [qda_view()]) or by explicit 1-based character offsets `start`/`end` into
#' the frozen text. Offsets are validated against the frozen text, so a
#' coding can never point outside the source.
#'
#' A code is stored only once for exactly the same passage: if the source
#' already has this code from `start` to `end`, nothing is added and a
#' message names the existing coding (other codes on the same passage, or
#' the same code on an overlapping passage, are fine).
#'
#' @param source Source id or unique name.
#' @param code Code id or unique label.
#' @param segment Segment number (see [qda_view()]). Mutually exclusive with
#'   `start`/`end`.
#' @param start,end 1-based inclusive character offsets into the frozen text.
#' @param memo Optional comment on this coding. If the passage already
#'   has this code, nothing is added and the comment is not saved (the message
#'   says so); use [qda_coding_set_memo()] for that coding.
#' @return Invisibly, a one-row tibble describing the new coding (or the
#'   existing one, with attribute `existing = TRUE`).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(source = 1, segment = 2, code = "Career path")
#' qda_code(source = "interview_01.txt", start = 120, end = 200,
#'          code = "SME", memo = "5 years in an SME")
#' qda_codings()
#' qda_close()
qda_code <- function(source, code, segment = NULL, start = NULL, end = NULL, memo = "") {
  con <- qda_con()
  .check_string(memo, "memo")   # stress test ST-14
  source_row <- .resolve_source(source)
  code_row <- .resolve_code(code)
  if (!is.null(segment)) {
    .check_number(segment, "segment")
    if (!is.null(start) || !is.null(end)) {
      stop("Use either `segment` or `start`/`end`, not both.", call. = FALSE)
    }
    segments <- .segments_for(source_row)   # stored segments or automatic (segments.R)
    segment_row <- segments[segments$segment == as.integer(segment), , drop = FALSE]
    if (nrow(segment_row) == 0) {
      stop(sprintf("Source '%s' has no segment %s (it has %d).",
                   source_row$name, segment, nrow(segments)), call. = FALSE)
    }
    start <- segment_row$start; end <- segment_row$end
  }
  if (is.null(start) || is.null(end)) {
    stop("Provide either `segment` or both `start` and `end`.", call. = FALSE)
  }
  .check_number(start, "start"); .check_number(end, "end")
  start <- as.integer(start); end <- as.integer(end)
  text_length <- nchar(source_row$frozen_text, type = "chars")
  if (is.na(start) || is.na(end) || start < 1L || end > text_length || start > end) {
    stop(sprintf("Invalid offsets start=%s, end=%s for source '%s' (%d chars).",
                 start, end, source_row$name, text_length), call. = FALSE)
  }
  # the same code on exactly the same passage once only (as query, auto-code,
  # intercoder adopt and merge do): it would only count the passage twice
  existing <- DBI::dbGetQuery(con, "
    SELECT id, memo FROM codings
    WHERE source_id = ? AND code_id = ? AND start = ? AND end = ?
    ORDER BY id LIMIT 1", params = list(source_row$id, code_row$id, start, end))
  if (nrow(existing) > 0) {
    # the existing coding stays as it is; a memo given here is not saved,
    # and the message says so instead of dropping it silently (audit A-9)
    old_memo <- if (is.na(existing$memo)) "" else existing$memo
    memo_lost <- nzchar(trimws(as.character(memo))) &&
      !identical(.join_texts(old_memo, as.character(memo)), old_memo)
    message(sprintf("'%s' already has code '%s' at %d-%d (coding %d); nothing added.%s",
                    source_row$name, code_row$label, start, end, existing$id,
                    if (memo_lost) {
                      sprintf(" The memo was not saved; to add it: qda_coding_set_memo(%d, ...).", existing$id)
                    } else ""))
    out <- tibble::tibble(id = existing$id, source_id = source_row$id, code_id = code_row$id,
                          start = start, end = end, memo = existing$memo)
    attr(out, "existing") <- TRUE
    return(invisible(out))
  }
  .in_one_step({
    DBI::dbExecute(
      con,
      "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, ?)",
      params = list(source_row$id, code_row$id, start, end, as.character(memo))
    )
    coding_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
    log_event("coding_add", list(coding_id = coding_id, source_id = source_row$id, code_id = code_row$id,
                                 start = start, end = end, memo = as.character(memo)),
              changes = list(.change_record("codings", .snapshot_rows("codings", integer()),
                                            .snapshot_rows("codings", coding_id))),
              desc = sprintf(.t("Coding hinzugef\u00fcgt: '%s' in %s (Zeichen %d-%d)"),
                             code_row$label, source_row$name, start, end))
  })
  invisible(tibble::tibble(id = coding_id, source_id = source_row$id, code_id = code_row$id,
                           start = start, end = end, memo = as.character(memo)))
}

#' List all codings (optionally filtered)
#'
#' @param source Optional source id or name to filter by.
#' @param code Optional code id or label to filter by.
#' @return A tibble: `id`, `source_id`, `source`, `code_id`, `code`, `start`,
#'   `end`, `memo` (the comment), `text` (the coded passage extracted from the frozen
#'   text), `paraphrase`, `generalization` (Mayring summary, see
#'   [qda_coding_set_summary()]).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2, memo = "first job")
#' qda_codings()
#' qda_codings(code = "SME")
#' qda_close()
qda_codings <- function(source = NULL, code = NULL) {
  con <- qda_con()
  rows <- DBI::dbGetQuery(con, "
    SELECT c.id, c.source_id, s.name AS source, c.code_id, k.label AS code,
           c.start, c.end, c.memo, c.paraphrase, c.generalization
    FROM codings c
    JOIN sources s ON s.id = c.source_id
    JOIN codes k ON k.id = c.code_id
    ORDER BY c.source_id, c.start, c.id")
  if (!is.null(source)) rows <- rows[rows$source_id == .resolve_source(source)$id, , drop = FALSE]
  if (!is.null(code)) rows <- rows[rows$code_id == .resolve_code(code)$id, , drop = FALSE]
  tibble::tibble(
    id = rows$id, source_id = rows$source_id, source = rows$source,
    code_id = rows$code_id, code = rows$code,
    start = rows$start, end = rows$end, memo = rows$memo,
    text = .passages(rows$source_id, rows$start, rows$end),   # each text loaded once (utils.R)
    paraphrase = ifelse(is.na(rows$paraphrase), "", rows$paraphrase),
    generalization = ifelse(is.na(rows$generalization), "", rows$generalization)
  )
}

#' Set / change the comment on an existing coding
#'
#' The app calls this text a comment; its column in [qda_codings()] is `memo`.
#' Memos of their own are made with [qda_memo_add()].
#'
#' @param coding Coding id.
#' @param memo New text of the comment.
#' @return Invisibly, a one-row tibble with the updated coding.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_coding_set_memo(1, "Turning point in the career")
#' qda_codings()$memo
#' qda_close()
qda_coding_set_memo <- function(coding, memo) {
  con <- qda_con()
  coding_row <- .resolve_coding(coding)
  .check_string(memo, "memo")
  before <- .snapshot_rows("codings", coding_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codings SET memo = ? WHERE id = ?",
                   params = list(as.character(memo), coding_row$id))
    log_event("coding_memo", list(coding_id = coding_row$id, memo = as.character(memo),
                                  old_memo = as.character(coding_row$memo)),
              changes = list(.change_record("codings", before, .snapshot_rows("codings", coding_row$id))),
              desc = sprintf(.t("Kommentar von Coding #%d ge\u00e4ndert"), coding_row$id))
  })
  invisible(tibble::tibble(id = coding_row$id, source_id = coding_row$source_id, code_id = coding_row$code_id,
                           start = coding_row$start, end = coding_row$end, memo = as.character(memo)))
}

#' Delete a coding
#'
#' @param coding Coding id.
#' @return Invisibly `NULL`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_coding_delete(1)
#' nrow(qda_codings())
#' qda_close()
qda_coding_delete <- function(coding) {
  con <- qda_con()
  coding_row <- .resolve_coding(coding)
  before <- .snapshot_rows("codings", coding_row$id)
  .in_one_step({
    DBI::dbExecute(con, "DELETE FROM codings WHERE id = ?", params = list(coding_row$id))
    log_event("coding_delete", list(coding_id = coding_row$id, source_id = coding_row$source_id,
                                    code_id = coding_row$code_id, start = coding_row$start, end = coding_row$end,
                                    memo = as.character(coding_row$memo)),
              changes = list(.change_record("codings", before, .snapshot_rows("codings", integer()))),
              desc = sprintf(.t("Coding #%d gel\u00f6scht (Zeichen %d-%d)"), coding_row$id, coding_row$start,
                             coding_row$end))
  })
  invisible(NULL)
}

#' Change the code of an existing coding (re-code)
#'
#' Keeps the passage, its offsets and its comment; only the code changes.
#' Typical use: a passage coded with a top-level code is refined to one of
#' its subcodes (or the other way round). Undoable like every action.
#'
#' @param coding Coding id.
#' @param code New code (id or unique label).
#' @return Invisibly, a one-row tibble with the updated coding.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "Career path", segment = 2)
#' qda_coding_recode(1, "SME")
#' qda_codings()$code
#' qda_close()
qda_coding_recode <- function(coding, code) {
  con <- qda_con()
  coding_row <- .resolve_coding(coding)
  new_code <- .resolve_code(code)
  if (identical(as.integer(new_code$id), as.integer(coding_row$code_id))) {
    return(invisible(tibble::tibble(id = coding_row$id, code_id = coding_row$code_id)))
  }
  # the new code already has exactly this passage: recoding would count it
  # twice (stress test ST-2)
  twin_coding <- DBI::dbGetQuery(con,
    "SELECT id FROM codings WHERE source_id = ? AND code_id = ? AND start = ? AND end = ?",
    params = list(coding_row$source_id, new_code$id, coding_row$start, coding_row$end))
  if (nrow(twin_coding)) {
    stop(sprintf(.t("Diese Stelle hat den Code '%s' schon (Coding #%d); Coding #%d l\u00f6schen statt umkodieren."),
                 new_code$label, twin_coding$id[1], coding_row$id), call. = FALSE)
  }
  before <- .snapshot_rows("codings", coding_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codings SET code_id = ? WHERE id = ?",
                   params = list(new_code$id, coding_row$id))
    log_event("coding_update", list(coding_id = coding_row$id, old_code_id = coding_row$code_id,
                                    new_code_id = new_code$id),
              changes = list(.change_record("codings", before, .snapshot_rows("codings", coding_row$id))),
              desc = sprintf(.t("Coding #%d umkodiert -> '%s'"), coding_row$id, new_code$label))
  })
  invisible(tibble::tibble(id = coding_row$id, source_id = coding_row$source_id, code_id = new_code$id,
                           start = coding_row$start, end = coding_row$end))
}

#' Retrieve all coded passages of a code
#'
#' Every passage that received this code (its codings), with source,
#' offsets, extracted text and comment -- in the app: click a code, the panel
#' "Coded passages" below the text.
#'
#' Despite its name the function returns **codings**, not segments: in
#' jellyqda a segment is a unit of a document (paragraph, speaker turn; see
#' [qda_source_segments()] and [qda_segments_set()]). The name stays for
#' compatibility.
#'
#' @param code Code id or unique label.
#' @return A tibble: `id`, `source_id`, `source`, `code_id`, `code`, `start`,
#'   `end`, `text`, `memo`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_code(1, "SME", segment = 3)
#' qda_segments("SME")
#' qda_close()
qda_segments <- function(code) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  rows <- DBI::dbGetQuery(con, "
    SELECT c.id, c.source_id, s.name AS source, c.code_id, k.label AS code,
           c.start, c.end, c.memo
    FROM codings c
    JOIN sources s ON s.id = c.source_id
    JOIN codes k ON k.id = c.code_id
    WHERE c.code_id = ?
    ORDER BY c.source_id, c.start", params = list(code_row$id))
  tibble::tibble(
    id = rows$id, source_id = rows$source_id, source = rows$source,
    code_id = rows$code_id, code = rows$code,
    start = rows$start, end = rows$end, memo = rows$memo,
    text = .passages(rows$source_id, rows$start, rows$end)
  )
}
