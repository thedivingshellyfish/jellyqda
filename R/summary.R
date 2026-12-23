# jellyqda :: summary.R -- summary grid cells: qda_summary_set()/qda_summaries()
# One summary text per (code, source); UNIQUE constraint in schema.R.

# Summary grid (V2) ------------------------------------------------------------
# One editable summary text per (code, source) cell -- the "Summary-Grid" of
# the concept (section 6, V2). Stored in the `summaries` table, audited.

#' Set the summary text for a code x source cell (summary grid)
#'
#' Creates or overwrites the summary of one cell. Empty text clears the cell.
#'
#' The summary grid holds one **thematic summary per code and document**
#' (Kuckartz): what this person says about this topic, in your words. It is
#' not the summary after Mayring, which belongs to a single coding
#' (paraphrase and generalisation, see [qda_coding_set_summary()]). In the app a
#' cell shows a pencil once its summary is written and, small and grey, the
#' number of the code's own codings in the document (without its subcodes,
#' as `qda_matrix()`); the code matrix is the place for counting.
#'
#' @param code Code id or unique label.
#' @param source Source id or unique name.
#' @param text_ Summary text.
#' @return Invisibly, a one-row tibble with the stored summary.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_summary_set("SME", 1, "Strongly shaped by the first employer.")
#' qda_summaries()
#' qda_close()
qda_summary_set <- function(code, source, text_) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  source_row <- .resolve_source(source)
  .check_string(text_, "text_")
  # summary_id(): the id of this cell's summary now (none if there is none yet)
  summary_id <- function() DBI::dbGetQuery(con,
    "SELECT id FROM summaries WHERE code_id = ? AND source_id = ?",
    params = list(code_row$id, source_row$id))$id
  # unchanged text (or an empty text for a cell without summary): no undo
  # step (ST-16; in the app: "Save summary" without a change)
  current <- DBI::dbGetQuery(con, "SELECT text_, updated_at FROM summaries WHERE code_id = ? AND source_id = ?",
                         params = list(code_row$id, source_row$id))
  if ((nrow(current) && identical(current$text_[1], as.character(text_))) ||
      (!nrow(current) && !nzchar(as.character(text_)))) {
    return(invisible(tibble::tibble(code_id = code_row$id, source_id = source_row$id, text_ = as.character(text_),
                                    updated_at = if (nrow(current)) current$updated_at[1] else NA_character_)))
  }
  before <- .snapshot_rows("summaries", summary_id())
  .in_one_step({
    DBI::dbExecute(con, "
      INSERT INTO summaries (code_id, source_id, text_, updated_at)
      VALUES (?, ?, ?, ?)
      ON CONFLICT(code_id, source_id) DO UPDATE SET
        text_ = excluded.text_, updated_at = excluded.updated_at",
      params = list(code_row$id, source_row$id, as.character(text_), .now()))
    log_event("summary_set", list(code_id = code_row$id, source_id = source_row$id,
                                  text = as.character(text_)),
              changes = list(.change_record("summaries", before, .snapshot_rows("summaries", summary_id()))),
              desc = sprintf(.t("Zusammenfassung ge\u00e4ndert (Summary-Grid): '%s' \u00d7 %s"), code_row$label,
                             source_row$name))
  })
  invisible(tibble::tibble(code_id = code_row$id, source_id = source_row$id,
                           text_ = as.character(text_), updated_at = .now()))
}

#' Get one summary cell (or all summaries)
#'
#' @param code Optional code id/label; with `source` returns that single cell.
#' @param source Optional source id/name.
#' @return A tibble: `code_id`, `code`, `source_id`, `source`, `text_`,
#'   `updated_at`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_summary_set("SME", 1, "Strongly shaped by the first employer.")
#' qda_summaries()
#' qda_close()
qda_summaries <- function(code = NULL, source = NULL) {
  con <- qda_con()
  rows <- DBI::dbGetQuery(con, "
    SELECT s.code_id, k.label AS code, s.source_id, src.name AS source,
           s.text_, s.updated_at
    FROM summaries s
    JOIN codes k ON k.id = s.code_id
    JOIN sources src ON src.id = s.source_id
    ORDER BY k.id, src.id")
  if (!is.null(code)) rows <- rows[rows$code_id == .resolve_code(code)$id, , drop = FALSE]
  if (!is.null(source)) rows <- rows[rows$source_id == .resolve_source(source)$id, , drop = FALSE]
  tibble::tibble(code_id = rows$code_id, code = rows$code, source_id = rows$source_id,
                 source = rows$source, text_ = rows$text_, updated_at = rows$updated_at)
}
