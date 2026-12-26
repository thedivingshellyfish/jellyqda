# jellyqda :: intercoder_adopt.R -- qda_intercoder_adopt(): take over the
# other coder's codings of one unit into the active project (consensus
# coding). One audit-trail event with a snapshot = one undo step.

#' Take over the other coder's codings of one unit (consensus coding)
#'
#' After discussing a disagreement, the coding of coder B can be copied into
#' the active project: all of B's codings of `code` that overlap the unit
#' `start`--`end` of document `source` are added with B's exact character
#' range (the documents are identical). Codings A already has (same code,
#' same range) are skipped. The codes must exist in the active project
#' (same path). All new codings form one action: Ctrl+Z / [qda_undo()]
#' removes them again. B's comments on these codings stay in the other file, they are
#' B's own; a message says how many there are. The other file is not changed.
#'
#' @inheritParams qda_intercoder
#' @param source Document of the active project (id or name).
#' @param start,end The unit, as in [qda_intercoder_diff()].
#' @param code Code path (with `level = "top"`: path of the top-level code;
#'   then B's codings of the whole family are taken over).
#' @return Invisibly, a tibble of the new codings.
#' @export
#' @examples
#' dir <- tempfile()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Team")
#' b <- qda_intercoder_copy(file.path(dir, "coder_b.jellyqda"))
#' qda_close()
#' qda_open(b); qda_code(1, "Team", segment = 4); qda_close()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' d <- qda_intercoder_diff(b)
#' qda_intercoder_adopt(b, d$source_id[1], d$start[1], d$end[1], d$code[1])
#' qda_codings()[, c("code", "start", "end")]
#' qda_close()
qda_intercoder_adopt <- function(other, source, start, end, code, level = c("code", "top"),
                                 min_overlap = 1L) {
  level <- match.arg(level)
  con <- qda_con()
  source_row <- .resolve_source(source)
  comparison <- .ic_build(other, "document", level, source_row$id, min_overlap)
  if (nrow(comparison$matched) == 0) {
    stop(sprintf("Document '%s' is not part of the other project (text differs).", source_row$name), call. = FALSE)
  }
  start <- as.integer(start); end <- as.integer(end)
  codings_b <- comparison$cb
  their_codings <- codings_b[codings_b$sid == source_row$id & codings_b$cat == .clean_code_label(code) &
              (pmin(end, codings_b$end) - pmax(start, codings_b$start) + 1L) >= comparison$min_overlap, , drop = FALSE]
  if (nrow(their_codings) == 0) stop("The other coder has no coding of this code here.", call. = FALSE)
  code_paths <- comparison$B$codes$path[match(their_codings$code_id, comparison$B$codes$id)]
  our_code_ids <- comparison$A$codes$id[match(code_paths, comparison$A$codes$path)]
  if (anyNA(our_code_ids)) {
    stop(sprintf("Code '%s' does not exist in this project; create it first.",
                 code_paths[is.na(our_code_ids)][1]), call. = FALSE)
  }
  our_codings <- comparison$A$codings[comparison$A$codings$source_id == source_row$id, , drop = FALSE]
  is_duplicate <- paste(our_code_ids, their_codings$start, their_codings$end) %in% paste(our_codings$code_id,
                                                                                         our_codings$start,
                                                                                         our_codings$end)
  their_codings <- their_codings[!is_duplicate, , drop = FALSE]; our_code_ids <- our_code_ids[!is_duplicate]
  if (nrow(their_codings) == 0) return(invisible(tibble::tibble(id = integer(), source_id = integer(),
                                                                code_id = integer(), start = integer(),
                                                                end = integer())))
  coding_ids <- integer(nrow(their_codings))
  .in_one_step({
    for (row in seq_len(nrow(their_codings))) {
      DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, ?)",
                     params = list(source_row$id, as.integer(our_code_ids[row]), as.integer(their_codings$start[row]),
                                   as.integer(their_codings$end[row]), ""))
      coding_ids[row] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
    }
    log_event("coding_add", list(intercoder_adopt = basename(comparison$path_b), source_id = source_row$id,
                                 code = as.character(code), n = length(coding_ids)),
              changes = list(.change_record("codings", .snapshot_rows("codings", integer()),
                                            .snapshot_rows("codings", coding_ids))),
              desc = sprintf(.t("Von %s \u00fcbernommen: %d Coding(s) '%s' in %s"),
                             comparison$coders[2], length(coding_ids), as.character(code), source_row$name))
  })
  # not copied: a memo may hold B's reasons or a dispute; not silently, though (EN-7)
  # (which() leaves out missing memos)
  with_memo <- length(which(nzchar(trimws(.mark_utf8(their_codings$memo)))))
  if (with_memo > 0) message(.memos_not_adopted_text(with_memo, comparison$coders[2]))
  result <- tibble::tibble(id = coding_ids, source_id = source_row$id, code_id = as.integer(our_code_ids),
                           start = as.integer(their_codings$start), end = as.integer(their_codings$end))
  attr(result, "memos_note") <- if (with_memo > 0) .memos_not_adopted_text(with_memo, comparison$coders[2])
  invisible(result)
}

#' The message that the other coder's comments were not copied (EN-7), for console
#' and app. In: `n` (codings with a comment), `coder` (name of the other coder).
#' @noRd
.memos_not_adopted_text <- function(n, coder) {
  sprintf(.t("%d der \u00fcbernommenen Codings haben bei %s einen Kommentar. Kommentare werden nicht mit \u00fcbernommen; sie stehen weiter in der anderen Datei."),
          n, coder)
}
