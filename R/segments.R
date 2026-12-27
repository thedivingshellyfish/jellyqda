# jellyqda :: segments.R -- segments (units of the document, "Seg N")
#
# A segment is a range [start, end] of the frozen text (1-based, inclusive).
# Two sources of segments:
#
#   1. automatic (default, as in all earlier versions): paragraphs separated
#      by blank lines -- computed on the fly, nothing stored;
#   2. stored in the table `segments` -- as soon as a document is segmented
#      by another rule (speaker turns, lines) or edited by hand (split,
#      merge, define from a selection). Then ONLY the stored rows count.
#
# Codings are stored by character offsets, never by segment number, so
# changing segments never changes any coding. Every change is undoable
# (snapshot in the audit trail, see history.R).
#
# Exported API: qda_source_segments(), qda_segments_set(),
# qda_segments_reset(), qda_segment_split(), qda_segment_merge(),
# qda_segment_define().

# Rules ------------------------------------------------------------------------

#' Default pattern for speaker turns: a line that starts with an optional
#' time stamp and a short speaker label followed by a colon, e.g.
#' "[00:01:12] P: ...", "I: ...", "B1: ...", "Befragte: ...",
#' "Interviewerin: ...". Lines that do not match continue the previous turn.
#' The label must be ONE word (letters incl. umlauts, digits, _ or -), so a
#' sentence such as "Er sagte: ..." does not count as a new speaker.
#' @noRd
.SPEAKER_PATTERN <- paste0(
  "^[ \t]*(\\[?[0-9]{1,2}:[0-9]{2}(:[0-9]{2})?([.,][0-9]+)?\\]?[ \t]*)?",
  "\\p{L}[\\p{L}\\p{N}_-]{0,24}:([ \t]|$)")

#' Speaker line WITH a time stamp, e.g. "[00:01:12] P: ...". If a document
#' has such lines, only they start a new turn (so header lines like
#' "Projekt: ..." or "Pseudonym: ..." are not mistaken for speakers).
#' @noRd
.SPEAKER_TIMESTAMP_PATTERN <- paste0(
  "^[ \t]*\\[?[0-9]{1,2}:[0-9]{2}(:[0-9]{2})?([.,][0-9]+)?\\]?[ \t]*",
  "\\p{L}[\\p{L}\\p{N}_-]{0,24}:([ \t]|$)")

# the rules for automatic segments and their German names (translated with .t())
.SEGMENT_RULES <- c(blankline = "Leerzeilen (Abs\u00e4tze)",
                    speaker   = "Sprecherwechsel",
                    line      = "jede Zeile")

#' Choices for the segment-rule select inputs in the app (label -> rule).
#' @noRd
.segment_rule_choices <- function() {
  # setNames instead of c("Abs\u00e4tze" = ...): names with umlauts in c() are
  # converted to the native encoding at installation and appear as "<U+00E4>"
  # in non-UTF-8 locales; values (strings) stay UTF-8.
  stats::setNames(c("blankline", "speaker", "line"),
                  .t(c("Leerzeilen (Abs\u00e4tze)", "Sprecherwechsel ([00:01:12] P: ...)", "Jede Zeile")))
}

#' Start/end of every line of `text` (character positions, without "\n").
#' Out: a data frame start, end, text (one row per line, empty lines too).
#' @noRd
.line_ranges <- function(text) {
  text_length <- nchar(text, type = "chars")
  newlines <- gregexpr("\n", text, fixed = TRUE)[[1]]
  newlines <- if (newlines[1] == -1) integer() else as.integer(newlines)
  starts <- c(1L, newlines + 1L)
  ends <- c(newlines - 1L, text_length)
  data.frame(start = starts, end = ends,
             text = .substring_or_empty(text, starts, ends), stringsAsFactors = FALSE)
}

#' Compute segments of `text` by a rule.
#' In: `text`, `rule` ("blankline", "speaker" or "line"), `pattern` (regular
#' expression for the first line of a speaker turn).
#' Out: tibble(segment, start, end); no rows for an empty text.
#' @noRd
.auto_segments <- function(text, rule = c("blankline", "speaker", "line"),
                           pattern = .SPEAKER_PATTERN) {
  rule <- match.arg(rule)
  text_length <- nchar(text, type = "chars")
  empty <- tibble::tibble(segment = integer(), start = integer(), end = integer())
  if (is.na(text_length) || text_length == 0) return(empty)
  if (rule == "blankline") return(.segments_of(text))

  lines <- .line_ranges(text)
  is_blank <- trimws(lines$text) == ""
  if (rule == "line") {
    keep <- which(!is_blank)
    starts <- lines$start[keep]; ends <- lines$end[keep]
  } else {
    # speaker: a new segment starts at every speaker line and after every
    # blank line; other lines continue the current segment
    is_turn <- grepl(pattern, lines$text, perl = TRUE)
    # default pattern + transcript with time stamps: only time-stamped lines
    # start a turn (header lines such as "Projekt: ..." stay together)
    if (identical(pattern, .SPEAKER_PATTERN)) {
      has_timestamp <- grepl(.SPEAKER_TIMESTAMP_PATTERN, lines$text, perl = TRUE)
      if (sum(has_timestamp) >= 2) is_turn <- has_timestamp
    }
    # in_segment: TRUE while lines are added to the segment that is open
    starts <- integer(); ends <- integer(); in_segment <- FALSE
    for (i in seq_len(nrow(lines))) {
      if (is_blank[i]) { in_segment <- FALSE; next }
      if (!in_segment || is_turn[i]) {
        starts <- c(starts, lines$start[i]); ends <- c(ends, lines$end[i]); in_segment <- TRUE
      } else {
        ends[length(ends)] <- lines$end[i]
      }
    }
  }
  if (length(starts) == 0) return(empty)
  # no trailing spaces / CR in a segment
  trimmed <- mapply(.trim_range, starts, ends, MoreArgs = list(text = text), SIMPLIFY = FALSE)
  trimmed <- trimmed[!vapply(trimmed, is.null, logical(1))]
  starts <- vapply(trimmed, `[`, integer(1), 1); ends <- vapply(trimmed, `[`, integer(1), 2)
  tibble::tibble(segment = seq_along(starts), start = starts, end = ends)
}

#' Shrink [start, end] so it neither starts nor ends with whitespace.
#' In: `start`, `end` (positions in `text`), `text`.
#' Out: c(start, end), or NULL if the range contains only whitespace.
#' @noRd
.trim_range <- function(start, end, text) {
  start <- as.integer(start); end <- as.integer(end)
  if (end < start) return(NULL)
  part <- substring(text, start, end)
  if (trimws(part) == "") return(NULL)
  leading <- attr(regexpr("^\\s*", part, perl = TRUE), "match.length")
  trailing <- attr(regexpr("\\s*$", part, perl = TRUE), "match.length")
  c(start + max(leading, 0L), end - max(trailing, 0L))
}

# Reading ------------------------------------------------------------------------

#' Which segment contains each position?
#' In: `segments` (from .segments_for()), `positions` (character positions).
#' Out: integer, per position the row number of the first segment with
#' start <= position <= end, NA if none.
#' @noRd
.segment_at <- function(segments, positions) {
  vapply(positions, function(position) {
    hits <- which(segments$start <= position & segments$end >= position)
    if (length(hits)) hits[1] else NA_integer_
  }, integer(1))
}

#' The segments that are in effect for a source: stored ones if any,
#' otherwise automatic (blank lines). tibble(segment, start, end).
#' In: `source` (a row from .resolve_source(), or an id or name).
#' @noRd
.segments_for <- function(source) {
  if (!is.list(source)) source <- .resolve_source(source)
  rows <- DBI::dbGetQuery(qda_con(),
    "SELECT start, end FROM segments WHERE source_id = ? ORDER BY start",
    params = list(source$id))
  if (nrow(rows) == 0) return(.segments_of(source$frozen_text))
  tibble::tibble(segment = seq_len(nrow(rows)), start = as.integer(rows$start),
                 end = as.integer(rows$end))
}

#' Segments plus the text before, between and after them, so that
#' paste0(prefix, seg1, sep1, seg2, ..., segN, suffix) == text.
#' The document browser relies on this (offsets 1:1).
#' In: `text`, `segments` (tibble start, end).
#' Out: list(prefix, segs = the segments, seps = the texts between them,
#' suffix).
#' @noRd
.segment_layout <- function(text, segments) {
  text_length <- nchar(text, type = "chars")
  n_segments <- nrow(segments)
  if (n_segments == 0) return(list(prefix = text, segs = segments, seps = character(), suffix = ""))
  list(
    prefix = if (segments$start[1] > 1) substring(text, 1, segments$start[1] - 1L) else "",
    segs = segments,
    seps = if (n_segments > 1) {
      substring(text, segments$end[-n_segments] + 1L, segments$start[-1] - 1L)
    } else character(),
    suffix = if (segments$end[n_segments] < text_length) {
      substring(text, segments$end[n_segments] + 1L, text_length)
    } else ""
  )
}

#' Segments of a source and where they come from
#'
#' @param source Source id or unique name.
#' @return A tibble: `segment` (number as shown in the app, "Seg N"),
#'   `start`, `end` (1-based character offsets), `text`. Attribute
#'   `"origin"`: `"automatisch"` (blank lines, nothing stored) or
#'   `"gespeichert"`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_source_segments(1)
#' qda_close()
qda_source_segments <- function(source) {
  source_row <- .resolve_source(source)
  segments <- .segments_for(source_row)
  is_stored <- DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM segments WHERE source_id = ?",
                            params = list(source_row$id))$n > 0
  out <- tibble::tibble(segment = segments$segment, start = segments$start, end = segments$end,
                        text = .substring_or_empty(source_row$frozen_text, segments$start, segments$end))
  attr(out, "origin") <- if (is_stored) "gespeichert" else "automatisch"
  out
}

# Writing ------------------------------------------------------------------------

#' Replace all stored segments of a source by `segments` (data frame start/end),
#' after validating them; logs an undoable event.
#' In: `source_row` (from .resolve_source()), `segments` (start, end), the
#' event's `action`, `desc` and `details`.
#' Out: invisibly, the segments now in effect. Stops for invalid or
#' overlapping segments.
#' @noRd
.store_segments <- function(source_row, segments, action, desc, details = list()) {
  con <- qda_con()
  text_length <- nchar(source_row$frozen_text, type = "chars")
  segments <- segments[order(segments$start), c("start", "end"), drop = FALSE]
  starts <- as.integer(segments$start); ends <- as.integer(segments$end)
  if (any(is.na(starts) | is.na(ends)) || any(starts < 1L | ends > text_length | ends < starts)) {
    stop(.t("Ung\u00fcltige Segmentgrenzen."), call. = FALSE)
  }
  if (length(starts) > 1 && any(starts[-1] <= ends[-length(ends)])) {
    stop(.t("Segmente d\u00fcrfen sich nicht \u00fcberlappen."), call. = FALSE)
  }
  old_segments <- DBI::dbGetQuery(con, "SELECT id, start, end FROM segments WHERE source_id = ? ORDER BY start",
                         params = list(source_row$id))
  # the same segments again (e.g. the same rule twice): keep the rows and
  # their ids, no undo step (ST-17). Rewriting them would give new ids.
  if (nrow(old_segments) == length(starts) && identical(as.integer(old_segments$start), starts) &&
      identical(as.integer(old_segments$end), ends)) {
    return(invisible(.segments_for(source_row)))
  }
  old_ids <- old_segments$id
  before <- .snapshot_rows("segments", old_ids)
  .in_one_step({
    DBI::dbExecute(con, "DELETE FROM segments WHERE source_id = ?", params = list(source_row$id))
    if (length(starts) > 0) {
      DBI::dbAppendTable(con, "segments", data.frame(source_id = source_row$id, start = starts, end = ends))
    }
    new_ids <- DBI::dbGetQuery(con, "SELECT id FROM segments WHERE source_id = ?",
                               params = list(source_row$id))$id
    log_event(action, c(list(source_id = source_row$id, n_segments = length(starts)), details),
              changes = list(.change_record("segments", before, .snapshot_rows("segments", new_ids))),
              desc = desc)
  })
  invisible(.segments_for(source_row))
}

#' Segment a document by a rule
#'
#' Replaces the segments of a document. Codings are not affected (they are
#' stored by character offsets), only the segment numbers change.
#' Undoable with [qda_undo()].
#'
#' @param source Source id or unique name.
#' @param rule `"blankline"` (paragraphs separated by blank lines, the
#'   default of jellyqda), `"speaker"` (a new segment at every speaker turn,
#'   e.g. `"[00:01:12] P: ..."` or `"Befragte: ..."`; lines without speaker
#'   label belong to the previous turn; blank lines also separate) or
#'   `"line"` (every non-empty line).
#' @param pattern For `rule = "speaker"`: regular expression (Perl) that
#'   recognises the first line of a speaker turn. The default matches an
#'   optional time stamp followed by a one-word label (up to 25 characters)
#'   and a colon; if the document contains time-stamped turns, only those
#'   count (so header lines like `"Projekt: ..."` are not split off).
#' @return Invisibly, the new segments (tibble `segment`, `start`, `end`).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_segments_set(1, "line")      # one segment per line
#' qda_segments_set(1, "speaker")   # speaker turns like "[00:01:12] P: ..."
#' qda_source_segments(1)
#' qda_close()
qda_segments_set <- function(source, rule = c("blankline", "speaker", "line"),
                             pattern = NULL) {
  rule <- match.arg(rule)
  source_row <- .resolve_source(source)
  segments <- .auto_segments(source_row$frozen_text, rule, pattern %||% .SPEAKER_PATTERN)
  .store_segments(source_row, segments, "segments_set",
                  desc = sprintf(.t("Segmente neu eingeteilt (%s): %s, %d Segmente"),
                                 .t(.SEGMENT_RULES[[rule]]), source_row$name, nrow(segments)),
                  details = list(rule = rule))
}

#' Back to automatic segments (blank lines)
#'
#' Deletes the stored segments of a document; afterwards the automatic
#' paragraph segmentation of earlier jellyqda versions applies again.
#' Undoable with [qda_undo()].
#'
#' @param source Source id or unique name.
#' @return Invisibly, the segments now in effect.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_segments_set(1, "line")
#' qda_segments_reset(1)   # back to blank-line segments
#' qda_source_segments(1)
#' qda_close()
qda_segments_reset <- function(source) {
  source_row <- .resolve_source(source)
  n_stored <- DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM segments WHERE source_id = ?",
                            params = list(source_row$id))$n
  if (n_stored == 0) return(invisible(.segments_for(source_row)))   # already automatic: no undo step (ST-6)
  .store_segments(source_row, data.frame(start = integer(), end = integer()), "segments_set",
                  desc = sprintf(.t("Segmente zur\u00fcckgesetzt (automatisch): %s"), source_row$name),
                  details = list(rule = "reset"))
}

#' Split a segment at a character position
#'
#' The segment containing `at` is split so that a new segment starts at
#' `at` (whitespace at the cut is trimmed away). Undoable.
#'
#' @param source Source id or unique name.
#' @param at 1-based character position where the new segment starts.
#' @return Invisibly, the new segments.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_segment_split(1, at = 100)
#' qda_source_segments(1)
#' qda_close()
qda_segment_split <- function(source, at) {
  source_row <- .resolve_source(source)
  segments <- .segments_for(source_row)
  .check_number(at, "at")   # several positions or text stopped with an R error (ST-14)
  at <- as.integer(at)
  index <- which(segments$start <= at & segments$end >= at)
  if (length(index) == 0) stop(.t("An dieser Stelle liegt kein Segment."), call. = FALSE)
  left <- .trim_range(segments$start[index], at - 1L, source_row$frozen_text)
  right <- .trim_range(at, segments$end[index], source_row$frozen_text)
  if (is.null(left) || is.null(right)) {
    stop(.t("Am Anfang oder Ende eines Segments kann nicht geteilt werden."), call. = FALSE)
  }
  new_segments <- rbind(segments[-index, c("start", "end")],
               data.frame(start = c(left[1], right[1]), end = c(left[2], right[2])))
  .store_segments(source_row, new_segments, "segment_split",
                  desc = sprintf(.t("Segment %d geteilt bei Zeichen %d (%s)"), index, at, source_row$name))
}

#' Merge a segment with the following one
#'
#' @param source Source id or unique name.
#' @param segment Segment number; it is merged with segment `segment + 1`.
#' @return Invisibly, the new segments.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_segment_merge(1, 1)   # segments 1 + 2 -> 1
#' qda_source_segments(1)
#' qda_close()
qda_segment_merge <- function(source, segment) {
  source_row <- .resolve_source(source)
  .check_number(segment, "segment")
  segments <- .segments_for(source_row)
  index <- as.integer(segment)
  if (is.na(index) || index < 1 || index >= nrow(segments)) {
    stop(sprintf(.t("Segment %s hat kein nachfolgendes Segment."), segment), call. = FALSE)
  }
  new_segments <- rbind(segments[-c(index, index + 1L), c("start", "end")],
                        data.frame(start = segments$start[index], end = segments$end[index + 1L]))
  .store_segments(source_row, new_segments, "segment_merge",
                  desc = sprintf(.t("Segmente %d und %d zusammengef\u00fchrt (%s)"), index, index + 1L,
                                 source_row$name))
}

#' Define a passage as its own segment
#'
#' Makes `start`..`end` one segment (e.g. a passage marked in the app).
#' Segments it overlaps are shortened; a segment that contains it entirely
#' is split into up to three parts. Whitespace at the edges is trimmed.
#'
#' @param source Source id or unique name.
#' @param start,end 1-based inclusive character offsets.
#' @return Invisibly, the new segments.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_segment_define(1, start = 120, end = 200)
#' qda_source_segments(1)
#' qda_close()
qda_segment_define <- function(source, start, end) {
  source_row <- .resolve_source(source)
  .check_number(start, "start"); .check_number(end, "end")
  text <- source_row$frozen_text
  if (as.numeric(start) < 1 || max(as.numeric(start), as.numeric(end)) > nchar(text, type = "chars")) stop(sprintf(
    "Invalid offsets start=%s, end=%s for source '%s' (%d chars).", format(start), format(end), source_row$name,
    nchar(text, type = "chars")), call. = FALSE)
  trimmed <- .trim_range(start, end, text)
  if (is.null(trimmed)) stop(.t("Die Auswahl enth\u00e4lt keinen Text."), call. = FALSE)
  selection_start <- trimmed[1]; selection_end <- trimmed[2]
  segments <- .segments_for(source_row)
  # kept_ranges: c(start, end) of every segment that stays, in parts
  kept_ranges <- list()
  for (j in seq_len(nrow(segments))) {
    segment_start <- segments$start[j]; segment_end <- segments$end[j]
    if (segment_end < selection_start || segment_start > selection_end) {   # untouched
      kept_ranges[[length(kept_ranges) + 1]] <- c(segment_start, segment_end); next
    }
    if (segment_start < selection_start) {                                  # part before
      part <- .trim_range(segment_start, selection_start - 1L, text)
      if (!is.null(part)) kept_ranges[[length(kept_ranges) + 1]] <- part
    }
    if (segment_end > selection_end) {                                      # part after
      part <- .trim_range(selection_end + 1L, segment_end, text)
      if (!is.null(part)) kept_ranges[[length(kept_ranges) + 1]] <- part
    }
  }
  kept_ranges[[length(kept_ranges) + 1]] <- c(selection_start, selection_end)
  new_segments <- data.frame(start = vapply(kept_ranges, `[`, numeric(1), 1),
                             end = vapply(kept_ranges, `[`, numeric(1), 2))
  .store_segments(source_row, new_segments, "segment_adjust",
                  desc = sprintf(.t("Segment festgelegt: Zeichen %d-%d (%s)"), selection_start, selection_end,
                                 source_row$name))
}
