# jellyqda :: render.R -- the document text with codings as HTML
#
# Used by the app's document browser (.render_doc_html), the exported HTML
# report (export.R) and qda_view() (view.R) -- one implementation, so all
# three show overlaps the same way.
#
# THE invariant (tested in tests/testthat/test-render-offsets.R): the visible
# text of the HTML is identical to the frozen text, character by character.
# The app maps a mouse selection to character offsets by measuring this
# text; any extra or missing character would store codings at wrong places.
# Therefore everything that is only decoration (segment numbers, overlap
# numbers, popovers) is CSS ::before content or lives outside #doc.

#' Codings of a source, ordered by position.
#' `color` is the colour of the code family (top-level code); `sub` is TRUE
#' for codings with a subcode (shown as a light tint + underline + label tag).
#' @param source_id id of the document
#' @return data.frame id, start, end, memo, code_id, label, color, sub
#' @noRd
.codings_of <- function(source_id) {
  codings <- DBI::dbGetQuery(qda_con(), "
    SELECT c.id, c.start, c.end, c.memo, c.code_id, k.label, k.color
    FROM codings c JOIN codes k ON k.id = c.code_id
    WHERE c.source_id = ? ORDER BY c.start, c.id", params = list(source_id))
  code_tree <- .code_tree(DBI::dbGetQuery(qda_con(), "SELECT id, label, parent_id, color FROM codes"))
  tree_rows <- match(codings$code_id, code_tree$id)
  codings$color <- ifelse(is.na(tree_rows), .safe_color(codings$color), code_tree$root_color[tree_rows])
  codings$sub <- !is.na(tree_rows) & code_tree$depth[tree_rows] > 1L
  codings
}

#' Passage memos of a source (underlined in the text, see memos.R).
#' @param source_id id of the document
#' @return data.frame id, start, end, ordered by start
#' @noRd
.passage_memos_of <- function(source_id) {
  DBI::dbGetQuery(qda_con(), "
    SELECT id, start, end FROM memos
    WHERE kind = 'passage' AND source_id = ? AND start IS NOT NULL
    ORDER BY start, id", params = list(source_id))
}

#' Ids of codings whose range is coded more than once (identical start/end):
#' shown with a dashed outline.
#' @param codings data.frame with id, start, end
#' @return integer vector of coding ids
#' @noRd
.dup_ids <- function(codings) {
  if (nrow(codings) == 0) return(integer())
  range_keys <- paste(codings$start, codings$end)
  codings$id[duplicated(range_keys) | duplicated(range_keys, fromLast = TRUE)]
}

#' HTML for text[from..to] with all `codings` marked.
#'
#' The range is cut at every coding start/end into pieces. Each piece is
#' written exactly ONCE and wrapped according to the codings covering it:
#'   one coding   -> <mark data-cid> with the code colour as background
#'   2+ codings   -> <mark class="ovl" data-cids data-n> light grey, a stripe
#'                   in the colours of the involved codes, and a number
#'                   (CSS ::before) at the start of each overlap run
#'   passage memo -> <mark class="memomark" data-mid> underline (innermost);
#'                   `memos` = data.frame(id, start, end) from .passage_memos_of
#' (Regression: the old version wrote each coding with its full text, so
#' overlapping text appeared twice and later offsets were shifted.)
#'
#' `anchors` (report only): list(cod = c("<coding id>" = number),
#' memo = c("<memo id>" = number)). At the start of each coding / passage
#' memo a small number badge is written as real text -- fine for the
#' report, never used in the app (offsets!).
#' @param dup_ids ids from .dup_ids()
#' @param sel_mid id of the selected memo (highlighted)
#' @return one HTML string whose visible text is exactly text[from..to]
#' @noRd
.marked_html <- function(text, from, to, codings, dup_ids = integer(), sel_mid = NULL,
                         memos = NULL, anchors = NULL) {
  escape <- .html_escape
  # codings and passage memos in one table; `kind` tells them apart
  is_sub <- if (is.null(codings$sub)) rep(FALSE, nrow(codings)) else as.logical(codings$sub)
  marks <- data.frame(id = codings$id, start = codings$start, end = codings$end,
                      color = codings$color, label = codings$label, sub = is_sub,
                      kind = rep("coding", nrow(codings)), stringsAsFactors = FALSE)
  if (!is.null(memos) && nrow(memos) > 0) {
    marks <- rbind(marks, data.frame(id = memos$id, start = memos$start, end = memos$end,
                                     color = NA_character_, label = "Memo", sub = FALSE,
                                     kind = "memo", stringsAsFactors = FALSE))
  }
  codings <- marks
  visible <- which(codings$start <= to & codings$end >= from)
  if (length(visible) == 0) return(escape(substring(text, from, to)))
  visible_start <- pmax(codings$start[visible], from); visible_end <- pmin(codings$end[visible], to)
  is_memo <- codings$kind == "memo"

  memo_open <- function(row) {
    classes <- if (!is.null(sel_mid) && codings$id[row] == sel_mid) "memomark sel" else "memomark"
    sprintf('<mark class="%s" data-mid="%d" title="%s">',
            classes, codings$id[row], .t("Memo (Klick = im Memo-Panel zeigen)"))
  }
  # top-level code: full colour. Subcode: light tint of the family colour,
  # underline in that colour and (at the start of the coding) a small label
  # tag -- drawn by CSS ::before from data-tag, so it adds no DOM text.
  # --c carries the colour for the print view of the report.
  single_open <- function(row, piece_start) {
    classes <- c(if (codings$id[row] %in% dup_ids) "dup", if (codings$sub[row]) "sub",
                 if (codings$sub[row] && piece_start == codings$start[row]) "tagstart")
    style <- if (codings$sub[row]) {
      sprintf("background-color:%s;border-bottom-color:%s;--c:%s",
              .hex_to_rgba(codings$color[row], 0.30), codings$color[row], codings$color[row])
    } else sprintf("background-color:%s;--c:%s", codings$color[row], .code_colors(codings$color[row]))
    sprintf('<mark class="%s" data-cid="%d"%s style="%s" title="%s">',
            paste(classes, collapse = " "), codings$id[row],
            if (codings$sub[row]) sprintf(' data-tag="%s"', escape(codings$label[row], attribute = TRUE)) else "",
            escape(style), escape(codings$label[row]))
  }
  # data-cids: the codings of this place (space separated) -> popover in
  # js/12-overlap-popover.js; title: plain fallback where no JS runs (report, qda_view)
  overlap_open <- function(rows, first) {
    n_rows <- length(rows)
    stops <- paste(sprintf("%s %.2f%% %.2f%%", codings$color[rows], (seq_len(n_rows) - 1) * 100 / n_rows,
                           seq_len(n_rows) * 100 / n_rows), collapse = ", ")
    sprintf(paste0('<mark class="ovl%s%s" data-cids="%s" data-n="%d" ',
                   'style="background-image:linear-gradient(to right, %s)" title="%s">'),
            if (first) " ovl-start" else "", if (any(codings$id[rows] %in% dup_ids)) " dup" else "",
            paste(codings$id[rows], collapse = " "), n_rows, escape(stops),
            escape(paste0(n_rows, .t(" Codings: "), paste(codings$label[rows], collapse = ", "))))
  }
  # numbered anchor badge where a coding (number) or memo (M + number) starts;
  # "" for a row without number in `anchors` (report only)
  anchor_badge <- function(row) {
    if (is_memo[row]) {
      anchor_no <- anchors$memo[as.character(codings$id[row])]
      return(if (is.na(anchor_no)) "" else sprintf('<span class="anc memo">M%d</span>', anchor_no))
    }
    anchor_no <- anchors$cod[as.character(codings$id[row])]
    if (is.na(anchor_no)) "" else sprintf('<span class="anc" style="--c:%s">%d</span>',
                                          escape(codings$color[row]), anchor_no)
  }

  cut_points <- sort(unique(c(from, visible_start, visible_end + 1L, to + 1L)))
  cut_points <- cut_points[cut_points >= from & cut_points <= to + 1L]
  pieces <- character(length(cut_points) - 1L)
  previous_codings <- integer()
  for (piece_no in seq_len(length(cut_points) - 1L)) {
    piece_start <- cut_points[piece_no]; piece_end <- cut_points[piece_no + 1L] - 1L
    piece <- escape(substring(text, piece_start, piece_end))
    covering <- visible[visible_start <= piece_start & visible_end >= piece_end]
    memo_rows <- covering[is_memo[covering]]
    coding_rows <- covering[!is_memo[covering]]
    if (length(memo_rows) > 0) {
      piece <- paste0(paste(vapply(memo_rows, memo_open, character(1)), collapse = ""), piece,
                      strrep("</mark>", length(memo_rows)))
    }
    if (length(coding_rows) == 1) {
      piece <- paste0(single_open(coding_rows, piece_start), piece, "</mark>")
    } else if (length(coding_rows) >= 2) {
      # number badge only where a new overlap run (other set of codings) starts
      piece <- paste0(overlap_open(coding_rows, !identical(coding_rows, previous_codings)), piece, "</mark>")
    }
    previous_codings <- coding_rows
    if (!is.null(anchors)) {
      starting <- visible[codings$start[visible] == piece_start]
      if (length(starting)) {
        piece <- paste0(paste(vapply(starting, anchor_badge, character(1)), collapse = ""), piece)
      }
    }
    pieces[piece_no] <- piece
  }
  paste(pieces, collapse = "")
}

#' Document HTML for the app's document browser (and the HTML report).
#'
#' <div id="doc" data-codings="{json}"> with one <div class="segtext"
#' data-seg="N"> per segment (stored or automatic, see segments.R) and the
#' text between segments as plain text nodes. data-codings holds the details
#' of every coding for the overlap popover -- an attribute, not text.
#' @param source_id document id or name
#' @param sel_mid id of the selected memo
#' @return one HTML string
#' @noRd
.render_doc_html <- function(source_id, sel_mid = NULL) {
  source_row <- .resolve_source(source_id)
  text <- source_row$frozen_text
  escape <- .html_escape
  layout <- .segment_layout(text, .segments_for(source_row))
  codings <- .codings_of(source_row$id)
  memos <- .passage_memos_of(source_row$id)
  dup_ids <- .dup_ids(codings)
  segments <- layout$segs
  segment_divs <- vapply(seq_len(nrow(segments)), function(segment) {
    sprintf('<div class="segtext" data-seg="%d">%s</div>', segment,
            .marked_html(text, segments$start[segment], segments$end[segment], codings, dup_ids, sel_mid, memos))
  }, character(1))
  body <- paste0(escape(layout$prefix),
                 paste0(segment_divs, vapply(c(layout$seps, ""), escape, character(1)), collapse = ""),
                 escape(layout$suffix))

  coding_info <- list()
  if (nrow(codings) > 0) {
    codes <- qda_codes()
    path_by_id <- stats::setNames(codes$path, codes$id)
    for (row in seq_len(nrow(codings))) {
      coding_info[[as.character(codings$id[row])]] <- list(
        label = unname(path_by_id[as.character(codings$code_id[row])] %||% codings$label[row]),
        color = codings$color[row], start = codings$start[row], end = codings$end[row],
        memo = codings$memo[row],
        text = substring(text, codings$start[row], min(codings$end[row], codings$start[row] + 90L)))
    }
  }
  json <- if (length(coding_info) == 0) "{}" else as.character(jsonlite::toJSON(coding_info, auto_unbox = TRUE))
  sprintf('<div id="doc" data-codings="%s">%s</div>', escape(json, attribute = TRUE), body)
}

#' Automatic (blank-line) segments plus the exact separators between them.
#' Kept for compatibility; new code uses .segments_for() + .segment_layout().
#' @param text the frozen text
#' @return list(segs = data.frame start/end, seps = texts between the segments)
#' @noRd
.split_segments_full <- function(text) {
  layout <- .segment_layout(text, .segments_of(text))
  list(segs = layout$segs, seps = layout$seps)
}
