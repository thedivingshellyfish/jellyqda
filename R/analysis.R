# jellyqda :: analysis.R -- tools for deductive and inductive analysis
#
#   qda_code_guide()          coding guideline per code: definition, anchor
#                             example, coding rule (deductive, Mayring / Kuckartz)
#   qda_code_merge()          merge two codes (inductive: condensing categories)
#   qda_autocode()            code every occurrence of a search term
#   qda_coding_set_summary()  paraphrase + generalisation per coding
#                             (Mayring's summarising content analysis)
#   qda_words()               word frequencies (without stop words)
#   qda_kwic()                keyword in context
#   qda_case_matrix()         case comparison: codes x values of a variable
#
# Every changing function writes one audit-trail event with a before/after
# snapshot, so each of them is undone in one step (Ctrl+Z / qda_undo()).

# Coding guideline -------------------------------------------------------------

#' Set the coding guideline of a code (definition, anchor example, rule)
#'
#' The three columns of a coding guideline ("Kodierleitfaden") as used in
#' qualitative content analysis (Mayring, Kuckartz): a **definition** of the
#' category, one or more **anchor examples** (typical passages) and a
#' **coding rule** (how to decide borderline cases). Arguments left `NULL`
#' are not changed. The definition is stored in the column `description`.
#'
#' @param code Code id or unique label.
#' @param definition,anchor,rule New text, or `NULL` to keep the current one.
#' @param append_anchor Logical; add `anchor` as a further example instead of
#'   replacing the existing anchor examples.
#' @return Invisibly, a one-row tibble with the columns `id`, `label`,
#'   `definition`, `anchor` and `coding_rule` (the same columns whether the
#'   guideline changed or not).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code_guide("SME",
#'   definition = "Statements about working in a small or medium-sized enterprise",
#'   rule = "Only explicit statements; comparisons with corporations -> other code")
#' qda_code_guide("SME", anchor = "'I have worked in a small company for 5 years'",
#'                append_anchor = TRUE)
#' qda_codes()[, c("label", "description", "anchor", "coding_rule")]
#' qda_close()
qda_code_guide <- function(code, definition = NULL, anchor = NULL, rule = NULL,
                           append_anchor = FALSE) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  # NA or several values: clear message instead of a SQLite error (ST-15)
  .check_string(definition, "definition", null_ok = TRUE); .check_string(anchor, "anchor", null_ok = TRUE)
  .check_string(rule, "rule", null_ok = TRUE)
  old_anchor <- if (is.na(code_row$anchor %||% NA)) "" else code_row$anchor
  new_definition <- if (is.null(definition)) code_row$description else as.character(definition)
  new_anchor <- if (is.null(anchor)) old_anchor else if (isTRUE(append_anchor) && nzchar(old_anchor)) {
    paste(old_anchor, as.character(anchor), sep = "\n")
  } else as.character(anchor)
  new_rule <- if (is.null(rule)) (if (is.na(code_row$coding_rule %||% NA)) "" else code_row$coding_rule) else
    as.character(rule)
  # nothing changes: no undo step (ST-16)
  if (identical(.text_or_empty(new_definition), .text_or_empty(code_row$description)) &&
      identical(.text_or_empty(new_anchor), old_anchor) &&
      identical(.text_or_empty(new_rule), .text_or_empty(code_row$coding_rule))) {
    return(invisible(tibble::tibble(id = code_row$id, label = code_row$label,
                                    definition = .text_or_empty(code_row$description),
                                    anchor = old_anchor, coding_rule = .text_or_empty(code_row$coding_rule))))
  }
  before <- .snapshot_rows("codes", code_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codes SET description = ?, anchor = ?, coding_rule = ? WHERE id = ?",
                   params = list(new_definition, new_anchor, new_rule, code_row$id))
    log_event("code_update", list(code_id = code_row$id, guide = TRUE),
              changes = list(.change_record("codes", before, .snapshot_rows("codes", code_row$id))),
              desc = sprintf(.t("Kodierleitfaden von '%s' ge\u00e4ndert"), code_row$label))
  })
  invisible(tibble::tibble(id = code_row$id, label = code_row$label, definition = new_definition,
                           anchor = new_anchor, coding_rule = new_rule))
}

# Merging codes ----------------------------------------------------------------

#' Merge a code into another code
#'
#' All codings, code memos and summaries of `from` move to `into`; subcodes
#' of `from` become subcodes of `into` (a subcode with the same label as an
#' existing subcode of `into` is merged into it as well). The guideline texts
#' are kept (appended where both codes have one). Finally `from` is deleted.
#' Where both codes coded exactly the same passage, the two codings become
#' one (comment, paraphrase and generalisation are appended), so that the
#' passage is not counted twice.
#' Typical step of inductive category building: two categories turn out to
#' mean the same. Undo restores everything in one step.
#'
#' @param from Code that disappears (id or unique label).
#' @param into Code that remains (id or unique label).
#' @return Invisibly, a one-row tibble: `into`, number of `codings_moved`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Interest")
#' qda_code_add("Intrinsic")
#' qda_code(1, "Interest", segment = 2)
#' qda_code_merge("Interest", into = "Intrinsic")
#' qda_codings()$code
#' qda_undo()   # both codes are back
#' qda_close()
qda_code_merge <- function(from, into) {
  con <- qda_con()
  from_code <- .resolve_code(from)
  into_code <- .resolve_code(into)
  if (from_code$id == into_code$id) stop("A code cannot be merged into itself.", call. = FALSE)
  all_codes <- DBI::dbGetQuery(con, "SELECT id, label, parent_id FROM codes")
  if (into_code$id %in% .code_descendants(all_codes, from_code$id)) {
    stop("Cannot merge a code into one of its own subcodes.", call. = FALSE)
  }
  # "family": a code together with all its subcodes, at any depth
  family_code_ids <- unique(c(.code_descendants(all_codes, from_code$id),
                              .code_descendants(all_codes, into_code$id)))
  from_family_ids <- .code_descendants(all_codes, from_code$id)
  # the ids as a comma-separated list for SQL's "IN (...)"
  from_family_list <- paste(from_family_ids, collapse = ",")
  family_list <- paste(family_code_ids, collapse = ",")
  moved_coding_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM codings WHERE code_id IN (%s)",
                                                   from_family_list))$id
  # snapshot also the codings of `into` (a coding of `into` on the same
  # passage takes over the memo of its twin, see merge_code_into())
  snapshot_coding_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM codings WHERE code_id IN (%s)",
                                                      family_list))$id
  memo_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM memos WHERE code_id IN (%s)", from_family_list))$id
  summary_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM summaries WHERE code_id IN (%s)", family_list))$id
  before <- list(codes = .snapshot_rows("codes", family_code_ids),
                 codings = .snapshot_rows("codings", snapshot_coding_ids),
                 memos = .snapshot_rows("memos", memo_ids), summaries = .snapshot_rows("summaries", summary_ids))
  # merge_code_into(): moves everything of code `from_id` to code `into_id`,
  # then deletes `from_id`. Subcodes with the same label as a subcode of
  # `into_id` are merged by calling itself (recursion). Returns nothing.
  merge_code_into <- function(from_id, into_id) {
    from_row <- DBI::dbGetQuery(con, "SELECT * FROM codes WHERE id = ?", params = list(from_id))
    into_row <- DBI::dbGetQuery(con, "SELECT * FROM codes WHERE id = ?", params = list(into_id))
    # same passage coded with both codes: keep the coding of `into_id`, append
    # the texts of the twin and delete it -- otherwise the passage would be
    # counted twice (stress test ST-2). Columns of `twins`: fid / tid = id of
    # the coding of `from_id` / `into_id`; fm, fp, fg = its memo, paraphrase
    # and generalisation
    twins <- DBI::dbGetQuery(con, "
      SELECT f.id AS fid, t.id AS tid, f.memo AS fm, f.paraphrase AS fp, f.generalization AS fg
      FROM codings f JOIN codings t
        ON t.source_id = f.source_id AND t.start = f.start AND t.end = f.end AND t.code_id = ?
      WHERE f.code_id = ?", params = list(into_id, from_id))
    twins <- twins[!duplicated(twins$fid), , drop = FALSE]
    for (i in seq_len(nrow(twins))) {
      # read the twin's texts fresh: in projects from before 0.11.0.9003 two
      # codings of `from_id` can share one twin, and the second must append to
      # what the first wrote (audit A-7)
      twin_texts <- DBI::dbGetQuery(con, "SELECT memo, paraphrase, generalization FROM codings WHERE id = ?",
                                    params = list(twins$tid[i]))
      DBI::dbExecute(con, "UPDATE codings SET memo = ?, paraphrase = ?, generalization = ? WHERE id = ?",
                     params = list(.join_texts(twin_texts$memo, twins$fm[i]),
                                   .join_texts(twin_texts$paraphrase, twins$fp[i]),
                                   .join_texts(twin_texts$generalization, twins$fg[i]), twins$tid[i]))
      DBI::dbExecute(con, "DELETE FROM codings WHERE id = ?", params = list(twins$fid[i]))
    }
    DBI::dbExecute(con, "UPDATE codings SET code_id = ? WHERE code_id = ?", params = list(into_id, from_id))
    DBI::dbExecute(con, "UPDATE memos SET code_id = ? WHERE code_id = ?", params = list(into_id, from_id))
    # summaries: one per code and document; where both codes have one, the texts are joined
    from_summaries <- DBI::dbGetQuery(con, "SELECT id, source_id, text_ FROM summaries WHERE code_id = ?",
                                      params = list(from_id))
    for (i in seq_len(nrow(from_summaries))) {
      into_summary <- DBI::dbGetQuery(con, "SELECT id, text_ FROM summaries WHERE code_id = ? AND source_id = ?",
                                      params = list(into_id, from_summaries$source_id[i]))
      if (nrow(into_summary)) {
        DBI::dbExecute(con, "UPDATE summaries SET text_ = ? WHERE id = ?",
                       params = list(.join_texts(into_summary$text_[1], from_summaries$text_[i]), into_summary$id[1]))
        DBI::dbExecute(con, "DELETE FROM summaries WHERE id = ?", params = list(from_summaries$id[i]))
      } else {
        DBI::dbExecute(con, "UPDATE summaries SET code_id = ? WHERE id = ?",
                       params = list(into_id, from_summaries$id[i]))
      }
    }
    DBI::dbExecute(con, "UPDATE codes SET description = ?, anchor = ?, coding_rule = ? WHERE id = ?",
                   params = list(.join_texts(into_row$description, from_row$description),
                                 .join_texts(into_row$anchor, from_row$anchor),
                                 .join_texts(into_row$coding_rule, from_row$coding_rule), into_id))
    subcodes <- DBI::dbGetQuery(con, "SELECT id, label FROM codes WHERE parent_id = ?", params = list(from_id))
    for (k in seq_len(nrow(subcodes))) {
      siblings <- DBI::dbGetQuery(con, "SELECT id, label FROM codes WHERE parent_id = ?", params = list(into_id))
      same_label <- siblings$id[.is_label(siblings$label, subcodes$label[k])]
      if (length(same_label)) merge_code_into(subcodes$id[k], same_label[1])
      else DBI::dbExecute(con, "UPDATE codes SET parent_id = ? WHERE id = ?", params = list(into_id, subcodes$id[k]))
    }
    DBI::dbExecute(con, "DELETE FROM codes WHERE id = ?", params = list(from_id))
  }
  .in_one_step({
    merge_code_into(from_code$id, into_code$id)
    log_event("code_merge", list(from = from_code$id, into = into_code$id,
                                 from_label = from_code$label, into_label = into_code$label,
                                 codings = length(moved_coding_ids)),
              changes = list(.change_record("codes", before$codes, .snapshot_rows("codes", family_code_ids)),
                             .change_record("codings", before$codings, .snapshot_rows("codings", snapshot_coding_ids)),
                             .change_record("memos", before$memos, .snapshot_rows("memos", memo_ids)),
                             .change_record("summaries", before$summaries, .snapshot_rows("summaries", summary_ids))),
              desc = sprintf(.t("Codes zusammengef\u00fchrt: '%s' -> '%s' (%d Codings)"),
                             from_code$label, into_code$label, length(moved_coding_ids)))
  })
  invisible(tibble::tibble(into = into_code$id, codings_moved = length(moved_coding_ids)))
}

# Coding automatically ---------------------------------------------------------

#' Word writes "don\u2019t" with a curved apostrophe. Out: `texts` with straight ones,
#' as long as before.
#' @noRd
.straight_apostrophes <- function(texts) gsub("\u2019", "'", texts, fixed = TRUE)

#' PDFs can write "fi" or "ffl" as one sign (a ligature). Out: `texts` with the single letters.
#' @noRd
.without_ligatures <- function(texts) {
  stringi::stri_replace_all_fixed(texts, c("\ufb00", "\ufb01", "\ufb02", "\ufb03", "\ufb04", "\ufb05", "\ufb06"),
                                  c("ff", "fi", "fl", "ffi", "ffl", "st", "st"), vectorize_all = FALSE)
}

#' The regular expression that finds a search term in the ways a text can write it. The text
#' stays as it is, so the positions are right. Between two letters there can be
#'   * characters nobody sees, e.g. soft hyphens from a PDF or a website (A-30),
#'   * a hyphen at the end of a line: "Arbeits-<line break>belastung" (A-31).
#' A space is also a no-break space or the end of a line. Empty lines may follow, as a PDF with
#' wide spacing gets them after every line (EN-84), but no label: "Team", empty line, "Leitung: ..."
#' is somebody else. The same idea for names: .name_pattern().
#' @param pattern the term, with straight apostrophes
#' @return one pattern for stringi, "" if nothing visible is left
#' @noRd
.term_pattern <- function(pattern) {
  invisible <- .INVISIBLE_CHARACTERS   # R/pseudonymise_apply.R
  visible <- stringi::stri_replace_all_regex(pattern, sprintf("[%s]", invisible), "")
  if (!nzchar(visible)) return("")
  visible <- stringi::stri_replace_all_regex(visible, "[ \\t\\p{Zs}]+", " ")
  characters <- stringi::stri_sub(visible, seq_len(nchar(visible)), length = 1)
  pieces <- stringi::stri_replace_all_regex(characters, "([^\\p{L}\\p{N}\\p{M}\\s])", "\\\\$1")
  blank <- sprintf("[ \\t\\p{Zs}%s]", invisible)
  line_end <- sprintf("\\n%s*(?:(?:\\n%s*)+(?!\\p{L}[\\p{L}\\p{N}_-]{0,24}:))?", blank, blank)
  pieces[characters == " "] <- sprintf("(?:%s+(?:%s)?|%s)", blank, line_end, line_end)
  pieces[characters == "-"] <- sprintf("[\\-\u2010\u2011](?:[ \\t]*\\n(?:%s|\\n)*)?", blank)   # \u2011: Word
  pieces[characters %in% c("\u00df", "\u1e9e")] <- "(?-i:[\u00df\u1e9e])"   # "Ma\u00dfe" is not "Masse"
  is_letter <- stringi::stri_detect_regex(characters, "[\\p{L}\\p{M}]")
  before_letter <- is_letter & c(is_letter[-1], FALSE)
  # no soft hyphen in the spaces after the line break: with two ways to match it, 30 lines that
  # hold nothing else took minutes
  between <- ifelse(before_letter, sprintf("(?:[\\-\u2010\\u00AD][ \\t]*\\n[ \\t\\n\\p{Zs}]*|[%s])*", invisible),
                    sprintf("[%s]*", invisible))
  between[length(between)] <- ""
  paste0(pieces, between, collapse = "")
}

#' All places of a search term in a text.
#' In: `text` and `pattern` (one string each, plain text, not a regular
#' expression); `ignore_case`, `whole_word` (TRUE / FALSE).
#' Out: a matrix with two columns, start and end of each place (character
#' positions, counted from 1, end included); no rows if nothing is found.
#' @noRd
.find_all <- function(text, pattern, ignore_case = TRUE, whole_word = FALSE) {
  if (!nzchar(pattern) || !nzchar(text)) return(matrix(integer(), ncol = 2))
  # texts are NFC since the import; a term copied from a Mac file name or a PDF
  # may hold "u" + two dots instead of one letter and then found nothing (EN-9)
  pattern <- stringi::stri_trans_nfc(pattern)
  # a curved and a straight apostrophe are the same one: qda_words() counts them
  # together, and a click on the word must find both (A-20). Positions stay.
  text <- .straight_apostrophes(text); pattern <- .straight_apostrophes(pattern)
  regex <- .term_pattern(.without_ligatures(pattern))
  if (!nzchar(regex)) return(matrix(integer(), ncol = 2))
  # search "finden" in place of the sign for "fi"; `origin`: the place of each letter in the frozen text
  origin <- NULL
  signs <- stringi::stri_locate_all_regex(text, "[\\uFB00-\\uFB06]", omit_no_match = TRUE)[[1]][, 1]
  if (length(signs)) {
    letters_at <- rep(1L, stringi::stri_length(text))
    letters_at[signs] <- stringi::stri_length(.without_ligatures(stringi::stri_sub(text, signs, length = 1)))
    origin <- rep(seq_along(letters_at), letters_at)
    text <- .without_ligatures(text)
  }
  if (isTRUE(whole_word)) {
    # a whole word: no letter, digit or _ directly before or after the term, also not behind
    # characters nobody sees
    invisible <- sprintf("[%s]", .INVISIBLE_CHARACTERS)
    regex <- paste0("(?<![\\p{L}\\p{N}_]", invisible, "{0,3})", regex, "(?!", invisible, "*[\\p{L}\\p{N}_])")
  }
  positions <- stringi::stri_locate_all_regex(text, regex,
    opts_regex = stringi::stri_opts_regex(case_insensitive = isTRUE(ignore_case)))[[1]]
  positions <- positions[!is.na(positions[, 1]), , drop = FALSE]
  if (is.null(origin)) return(positions)
  positions[] <- origin[positions]
  unique(positions)   # "f" is twice in the sign for "ff"
}

#' Code every occurrence of a search term
#'
#' Finds `pattern` (plain text, not a regular expression) in the documents
#' and codes either the **match** itself or the whole **segment** containing
#' it. Places already coded with this code (same range) are skipped. All new
#' codings form one action: one undo removes them all again. Useful for
#' deductive codes that are tied to clear terms -- and for a first pass that
#' is then checked by hand. Words with a soft hyphen or another invisible
#' character inside are found, too, and terms that run over the end of a line.
#'
#' @param pattern Search term (plain text).
#' @param code Code id or unique label.
#' @param scope `"match"` (only the found words) or `"segment"` (the whole
#'   segment, e.g. the speaker turn, around each match; the first one if a
#'   match runs over two).
#' @param source Optional source(s) (ids or names); default all.
#' @param ignore_case Logical.
#' @param whole_word Logical; only whole words (default: also inside words).
#' @param memo Optional comment for every new coding.
#' @return Invisibly, a tibble of the new codings.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Project")
#' qda_autocode("project", code = "Project")                      # the matches
#' qda_autocode("project", code = "Project", scope = "segment")   # whole segments
#' qda_codings()[, c("code", "start", "end")]
#' qda_close()
qda_autocode <- function(pattern, code, scope = c("match", "segment"), source = NULL,
                         ignore_case = TRUE, whole_word = FALSE, memo = "") {
  con <- qda_con()
  scope <- match.arg(scope)
  # NA as pattern found nothing without a word, NA as memo stopped in SQLite (ST-14)
  .check_string(pattern, "pattern"); .check_string(memo, "memo")
  .check_one(ignore_case, "ignore_case"); .check_one(whole_word, "whole_word")
  pattern <- as.character(pattern)
  if (!nzchar(trimws(pattern))) stop("pattern must not be empty.", call. = FALSE)
  code_row <- .resolve_code(code)
  source_ids <- if (is.null(source)) {
    qda_sources()$id
  } else {
    vapply(source, function(one_source) .resolve_source(one_source)$id, numeric(1))
  }
  # ranges: one data frame of places to code per document
  ranges <- list()
  for (source_id in source_ids) {
    source_row <- .resolve_source(source_id)
    positions <- .find_all(source_row$frozen_text, pattern, ignore_case, whole_word)
    if (nrow(positions) == 0) next
    if (scope == "segment") {
      # replace each match by the segment around it (each segment once)
      segments <- .segments_for(source_row)
      segment_of_match <- .segment_at(segments, positions[, 1])
      positions <- unique(cbind(segments$start[segment_of_match[!is.na(segment_of_match)]],
                                segments$end[segment_of_match[!is.na(segment_of_match)]]))
    }
    if (nrow(positions)) {
      ranges[[length(ranges) + 1]] <- data.frame(source_id = source_id, start = positions[, 1], end = positions[, 2])
    }
  }
  ranges <- if (length(ranges)) {
    do.call(rbind, ranges)
  } else {
    data.frame(source_id = integer(), start = integer(), end = integer())
  }
  # skip places already coded with this code (same document, start and end)
  existing <- DBI::dbGetQuery(con, "SELECT source_id, start, end FROM codings WHERE code_id = ?",
                              params = list(code_row$id))
  if (nrow(ranges) && nrow(existing)) {
    ranges <- ranges[!paste(ranges$source_id, ranges$start, ranges$end) %in%
                       paste(existing$source_id, existing$start, existing$end), , drop = FALSE]
  }
  if (nrow(ranges) == 0) {
    return(invisible(tibble::tibble(id = integer(), source_id = integer(), code_id = integer(),
                                    start = integer(), end = integer())))
  }
  ids <- integer(nrow(ranges))
  .in_one_step({
    for (row in seq_len(nrow(ranges))) {
      DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, ?)",
                     params = list(as.integer(ranges$source_id[row]), code_row$id, as.integer(ranges$start[row]),
                                   as.integer(ranges$end[row]), as.character(memo)))
      ids[row] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
    }
    log_event("coding_add", list(code_id = code_row$id, autocode = pattern, scope = scope, n = length(ids)),
              changes = list(.change_record("codings", .snapshot_rows("codings", integer()),
                                            .snapshot_rows("codings", ids))),
              desc = sprintf(.t("Automatisch codiert: %d Stellen mit '%s' (Suche '%s', %s)"),
                             length(ids), code_row$label, pattern,
                             if (scope == "match") .t("Treffer") else .t("Segmente")))
  })
  invisible(tibble::tibble(id = ids, source_id = as.integer(ranges$source_id), code_id = code_row$id,
                           start = as.integer(ranges$start), end = as.integer(ranges$end)))
}

# Mayring: paraphrase and generalisation ---------------------------------------

#' Set paraphrase and generalisation of a coding (Mayring)
#'
#' The steps of Mayring's summarising content analysis per coded passage:
#' **paraphrase** (the content in short, own words) and **generalisation**
#' (raised to the abstraction level of the analysis). The reduction step is
#' the code itself. Arguments left `NULL` are not changed.
#'
#' @param coding Coding id.
#' @param paraphrase,generalization New text or `NULL`.
#' @return Invisibly, a one-row tibble with the updated texts.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_coding_set_summary(1, paraphrase = "Works in a small company",
#'                        generalization = "Career in an SME")
#' qda_codings()[, c("code", "paraphrase", "generalization")]
#' qda_close()
qda_coding_set_summary <- function(coding, paraphrase = NULL, generalization = NULL) {
  con <- qda_con()
  coding_row <- .resolve_coding(coding)
  .check_string(paraphrase, "paraphrase", null_ok = TRUE)
  .check_string(generalization, "generalization", null_ok = TRUE)
  current <- DBI::dbGetQuery(con, "SELECT paraphrase, generalization FROM codings WHERE id = ?",
                             params = list(coding_row$id))
  new_paraphrase <- if (is.null(paraphrase)) .text_or_empty(current$paraphrase) else as.character(paraphrase)
  new_generalization <- if (is.null(generalization)) {
    .text_or_empty(current$generalization)
  } else {
    as.character(generalization)
  }
  before <- .snapshot_rows("codings", coding_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codings SET paraphrase = ?, generalization = ? WHERE id = ?",
                   params = list(new_paraphrase, new_generalization, coding_row$id))
    log_event("coding_update", list(coding_id = coding_row$id, summary = TRUE),
              changes = list(.change_record("codings", before, .snapshot_rows("codings", coding_row$id))),
              desc = sprintf(.t("Paraphrase/Generalisierung von Coding #%d ge\u00e4ndert"), coding_row$id))
  })
  invisible(tibble::tibble(id = coding_row$id, paraphrase = new_paraphrase, generalization = new_generalization))
}

# Word frequencies and keyword in context ----------------------------------------

#' Word frequencies
#'
#' Counts the words of all documents, one document, or only of the passages
#' coded with a code (incl. its subcodes) -- an entry point for inductive
#' work. Words are lower-cased; numbers, time stamps and stop words are left
#' out. A soft hyphen or another invisible character does not split a word, nor
#' does a hyphen at the end of a line, as in PDFs.
#'
#' @param source Optional source id or name.
#' @param code Optional code id or label: only words inside its codings
#'   (and those of its subcodes). Overlapping codings count once: the words
#'   of a passage coded twice are counted once, as in [qda_stats()].
#' @param n Number of words to return (most frequent first); `Inf` for all.
#' @param min_chars Minimum word length.
#' @param stopwords `TRUE` (built-in German and English lists), `FALSE`, or a character
#'   vector of further words to leave out (added to the built-in list).
#' @return A tibble: `word`, `n` (occurrences), `sources` (in how many
#'   documents). Equally frequent words are sorted by their characters
#'   (byte order, the same on every computer).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_words(n = 10)
#' qda_words(code = "Career path")   # only within these codings
#' qda_close()
qda_words <- function(source = NULL, code = NULL, n = 50, min_chars = 3, stopwords = TRUE) {
  .check_number(n, "n"); .check_number(min_chars, "min_chars")
  n <- as.numeric(n); min_chars <- as.numeric(min_chars)   # "10" as text: 9 letters counted as longer (EN-69)
  if (!is.null(code)) {
    codes <- qda_codes()
    code_ids <- .code_descendants(codes, .resolve_code(code)$id)
    codings <- qda_codings(source = source)
    codings <- codings[codings$code_id %in% code_ids, , drop = FALSE]
    # audit A-11: overlapping codings (a code and its subcodes, or the same
    # code twice) must not count the same words twice -- like qda_stats(),
    # count the union of the coded passages per document
    coded_ranges <- do.call(rbind, lapply(split(seq_len(nrow(codings)), codings$source_id), function(rows) {
      blocks <- .union_ranges(codings$start[rows], codings$end[rows])
      data.frame(source_id = rep(codings$source_id[rows[1]], nrow(blocks)), start = blocks$start, end = blocks$end)
    }))
    if (is.null(coded_ranges)) coded_ranges <- data.frame(source_id = integer(), start = integer(), end = integer())
    texts <- .passages(coded_ranges$source_id, coded_ranges$start, coded_ranges$end)
    source_of_text <- coded_ranges$source_id
  } else {
    sources <- qda_sources()
    if (!is.null(source)) sources <- sources[sources$id == .resolve_source(source)$id, , drop = FALSE]
    texts <- vapply(sources$id, function(source_id) .resolve_source(source_id)$frozen_text, character(1))
    source_of_text <- sources$id
  }
  empty <- tibble::tibble(word = character(), n = integer(), sources = integer())
  if (length(texts) == 0) return(empty)
  # Word writes "don\u2019t" with a curved apostrophe: the same word as "don't" (A-20)
  texts <- .without_ligatures(.straight_apostrophes(texts))
  # a soft hyphen or another character nobody sees does not end a word (A-30)
  # nor does a hyphen at the end of a line (A-31): "Arbeits-<line break>belastung" is one word,
  # "E-<line break>Mail" keeps its hyphen, "Vor-<line break>und Nachteile" are two words
  texts <- stringi::stri_replace_all_regex(texts, "(?<=\\p{L})\\u00AD[ \\t]*\\n[ \\t\\n\\p{Zs}]*(?=\\p{L})", "")
  texts <- stringi::stri_replace_all_regex(texts, sprintf("[%s]", .INVISIBLE_CHARACTERS), "")
  texts <- stringi::stri_replace_all_regex(texts,
    "(?<=\\p{L})[-\u2010][ \\t]*\\n[ \\t\\n\\p{Zs}]*(?=\\p{Ll})(?!(?:und|oder|bzw|and|or)\\b)", "")
  texts <- stringi::stri_replace_all_regex(texts, "(?<=\\p{L}-)[ \\t]*\\n[ \\t\\n\\p{Zs}]*(?=\\p{Lu})", "")
  # a word: letters, inside also - and ' (e.g. "e-mail", "don't"); digits are no words
  words_per_text <- stringi::stri_extract_all_regex(stringi::stri_trans_tolower(texts),
                                                    "\\p{L}[\\p{L}\\-']*\\p{L}|\\p{L}")
  # one row per word found: the word and the document it is in
  words <- data.frame(word = unlist(words_per_text), doc = rep(source_of_text, lengths(words_per_text)),
                      stringsAsFactors = FALSE)
  words <- words[!is.na(words$word) & nchar(words$word) >= min_chars, , drop = FALSE]
  # built-in lists: R/stopwords.R; a character vector adds own words
  stop_list <- if (isFALSE(stopwords)) {
    character()
  } else {
    c(.STOPWORDS_DE, .STOPWORDS_EN,
      if (is.character(stopwords)) .straight_apostrophes(tolower(stopwords)))
  }
  # compare via ASCII escapes: works without a UTF-8 locale as well
  is_stop <- stringi::stri_escape_unicode(words$word) %in%
    stringi::stri_escape_unicode(enc2utf8(stop_list))
  words <- words[!is_stop, , drop = FALSE]
  if (nrow(words) == 0) return(empty)
  word_counts <- table(words$word)
  sources_per_word <- tapply(words$doc, words$word, function(source_ids) length(unique(source_ids)))
  out <- tibble::tibble(word = names(word_counts), n = as.integer(word_counts),
                        sources = as.integer(sources_per_word[names(word_counts)]))
  # audit A-12: ties in byte order (method = "radix"), not in the locale's
  # collation: the same words at the cut-off on every computer
  out <- out[order(-out$n, out$word, method = "radix"), , drop = FALSE]
  if (is.finite(n)) out <- utils::head(out, n)
  out
}

#' Keyword in context (KWIC)
#'
#' Every occurrence of a word or phrase with the text to its left and right
#' -- to see how a term is used across all interviews. Words with a soft hyphen
#' or another invisible character inside are found, too, and terms that run over
#' the end of a line; `match` keeps both.
#'
#' @param pattern Word or phrase (plain text).
#' @param source Optional source id or name.
#' @param width Characters of context on each side.
#' @param ignore_case Logical.
#' @param whole_word Logical; only whole words.
#' @return A tibble: `source_id`, `source`, `segment`, `start`, `end`,
#'   `left`, `match`, `right`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_kwic("colleague", width = 30)
#' qda_kwic("inform", whole_word = FALSE)   # also inside words ("informatics")
#' qda_close()
qda_kwic <- function(pattern, source = NULL, width = 50, ignore_case = TRUE, whole_word = TRUE) {
  .check_string(pattern, "pattern"); .check_number(width, "width")
  width <- as.numeric(width)   # "30" as text (EN-69)
  sources <- qda_sources()
  if (!is.null(source)) sources <- sources[sources$id == .resolve_source(source)$id, , drop = FALSE]
  out <- list()
  for (source_id in sources$id) {
    source_row <- .resolve_source(source_id)
    text <- source_row$frozen_text
    positions <- .find_all(text, as.character(pattern), ignore_case, whole_word)
    if (nrow(positions) == 0) next
    segments <- .segments_for(source_row)
    # collapse_spaces(): line breaks and runs of spaces become one space, for a one-line context
    collapse_spaces <- function(string) gsub("\\s+", " ", string)
    out[[length(out) + 1]] <- tibble::tibble(
      source_id = source_id, source = source_row$name,
      # the number of the segment that contains the match (NA if none)
      segment = .segment_at(segments, positions[, 1]),
      start = as.integer(positions[, 1]), end = as.integer(positions[, 2]),
      left = collapse_spaces(.substring_or_empty(text, pmax(1L, positions[, 1] - width), positions[, 1] - 1L)),
      match = .substring_or_empty(text, positions[, 1], positions[, 2]),
      right = collapse_spaces(.substring_or_empty(text, positions[, 2] + 1L, positions[, 2] + width)))
  }
  if (length(out) == 0) {
    return(tibble::tibble(source_id = integer(), source = character(), segment = integer(),
                          start = integer(), end = integer(), left = character(),
                          match = character(), right = character()))
  }
  do.call(rbind, out)
}

# Case comparison -------------------------------------------------------------------

#' Case comparison: codes x values of a document variable
#'
#' Counts codings per code (rows, in code-tree order) and per value of a
#' document variable (columns), e.g. `by = "Rolle"`. Codes count the codings
#' of their subcodes as well. Documents without the variable,
#' or with an empty value (`""` or only spaces), are collected in the column
#' `(ohne)`.
#'
#' With `unit = "case"` the columns are cases instead of documents (see
#' [qda_case_add()]): one column per case, or -- with `by` -- one column per
#' value of a case variable. A coding counts for a case when it lies in one
#' of the case's documents or passages; a coding that belongs to two cases of
#' the same group counts once.
#'
#' @param by Name of a document variable (see [qda_source_set_var()]) or,
#'   with `unit = "case"`, of a case variable (see [qda_case_set_var()]).
#'   With `unit = "case"` it may be `NULL`: one column per case.
#' @param percent Logical; column percentages (share of all codings of the
#'   group) instead of counts.
#' @param unit `"document"` (default) or `"case"`.
#' @return A tibble: `code`, `path`, `depth`, then one column per value (or
#'   case). A value that is itself called `code`, `path` or `depth` gets a
#'   unique column name (`"code 1"`); the column without a value is `(ohne)`,
#'   or `(ohne) 1` if a document or case really has the value `(ohne)`.
#'   Attributes: `"groups"` (the names of the value columns), `"values"`
#'   (the value behind each column, `NA` for no value), `"n_units"` (number
#'   of documents or cases per column), `"no_value"` (the name of the
#'   column without a value, or `NULL`), `"unit"` (`"document"` or `"case"`)
#'   and, for documents only, `"n_documents"` (the same as `"n_units"`).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_source_set_var(1, "role", "project lead")
#' qda_source_set_var(2, "role", "developer")
#' qda_code_add("Motivation")
#' qda_code(1, "Motivation", segment = 2)
#' qda_code(2, "Motivation", segment = 1)
#' qda_case_matrix("role")
#' qda_case_matrix("role", percent = TRUE)
#' qda_case_add("Person A", sources = 1:2)              # one person, two interviews
#' qda_case_matrix(unit = "case")
#' qda_close()
qda_case_matrix <- function(by = NULL, percent = FALSE, unit = c("document", "case")) {
  unit <- match.arg(unit)
  code_tree <- .code_tree(qda_codes())
  codings <- qda_codings()
  .check_string(by, "by", null_ok = TRUE)
  if (unit == "document") {
    if (is.null(by)) stop("Give `by` (a document variable) or use unit = \"case\".", call. = FALSE)
    sources <- qda_sources()
    # stress test ST-18: "no value" is NA here, never the text "(ohne)", so a
    # real value "(ohne)" (or "(none)") stays a group of its own
    # unit_values: the value of `by` for each document (NA = no value)
    unit_values <- vapply(sources$id, function(source_id) {
      value <- qda_source_vars(source_id)
      value <- value[.variable_key(by, as.list(value))]   # EN-40, ST-66
      if (.no_value(value)) NA_character_ else unname(value)
    }, character(1))
    # coding_groups: one row per coding (i = row in `codings`) and the group it counts for
    coding_groups <- data.frame(i = seq_len(nrow(codings)), group = unit_values[match(codings$source_id, sources$id)],
                                stringsAsFactors = FALSE)
  } else {
    cases <- qda_cases()
    if (nrow(cases) == 0) {
      stop("No cases yet (qda_case_add(), qda_cases_from_speakers(), qda_cases_from_variable()).",
           call. = FALSE)
    }
    # unit_values: the name of each case, or its value of `by` (NA = no value)
    unit_values <- if (is.null(by)) cases$name else {
      # case by case, as for documents: if only some hold both spellings of the
      # name, the others must keep their value (EN-40, ST-66, ST-68, EN-45)
      # from the variables, not from the columns: a variable can be called "id" (A-19)
      case_vars <- .all_case_vars()
      column <- function(name) vapply(as.character(cases$id), function(case_id) {
        unname(case_vars[[case_id]][name]) %||% NA_character_
      }, character(1), USE.NAMES = FALSE)
      value <- ifelse(is.na(column(by)), column(.clean_code_label(by)), column(by))
      ifelse(.no_value(value), NA_character_, value)
    }
    # a coding can lie in several cases; unique(): it counts once per group
    coding_cases <- .coding_cases(codings)
    coding_groups <- unique(data.frame(i = coding_cases$i, group = unit_values[match(coding_cases$case_id, cases$id)],
                                       stringsAsFactors = FALSE))
  }
  # the values in order, then "no value" (NA) last
  values <- unique(unit_values[!is.na(unit_values)])
  if (!(unit == "case" && is.null(by))) values <- sort(values)
  has_none <- anyNA(unit_values)
  out <- tibble::tibble(code = code_tree$label, path = code_tree$path, depth = code_tree$depth)
  # audit A-10: a value called "code", "path" or "depth" must not overwrite
  # the label columns -- its column gets a unique name ("code 1"); the
  # column of "no value" is "(ohne)", or "(ohne) 1" if a value is "(ohne)"
  column_names <- .group_column_names(names(out), c(values, if (has_none) "(ohne)"))
  values <- c(values, if (has_none) NA_character_)
  group_of_pair <- match(coding_groups$group, values)   # match() also finds the NA group
  code_of_pair <- codings$code_id[coding_groups$i]
  for (k in seq_along(values)) {
    in_group <- !is.na(group_of_pair) & group_of_pair == k
    # per code: codings in this group with the code or one of its subcodes
    counts <- vapply(code_tree$id, function(code_id) {
      sum(code_of_pair[in_group] %in% .code_descendants(code_tree, code_id))
    }, integer(1))
    if (isTRUE(percent)) {
      total <- sum(in_group)
      counts <- if (total > 0) round(100 * counts / total, 1) else rep(0, length(counts))
    }
    out[[column_names[k]]] <- counts
  }
  units_per_group <- stats::setNames(tabulate(match(unit_values, values), nbins = length(values)), column_names)
  attr(out, "groups") <- column_names
  # the value behind each column (NA = no value): the column name can differ
  # from the value (A-10), so labels are taken from here (stress test ST-18)
  attr(out, "values") <- stats::setNames(values, column_names)
  # the column of documents/cases without a value, for display in the
  # user's language (audit F-5); NULL if there is none
  attr(out, "no_value") <- if (has_none) column_names[length(column_names)] else NULL
  attr(out, "n_units") <- units_per_group
  attr(out, "n_documents") <- if (unit == "document") units_per_group else NULL   # kept for older code
  attr(out, "unit") <- unit
  out
}
