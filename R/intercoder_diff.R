# jellyqda :: intercoder_diff.R -- qda_intercoder_diff(): the units on which
# the two coders disagree (material for the consensus discussion).

#' Units on which the two coders disagree
#'
#' Lists every unit (segment or document) and code where exactly one of the
#' two coders coded -- the material for the consensus discussion after an
#' intercoder check. Takes the same arguments as [qda_intercoder()].
#'
#' @inheritParams qda_intercoder
#' @param code Optional code path (or a label that only one code has) to show
#'   only its disagreements. An unknown code is an error.
#' @return A tibble: `source_id`, `source`, `segment`, `start`, `end` (the
#'   unit in the active project), `code` (path), `coded_by` (`"A"` or
#'   `"B"`), `coder` (name), `text` (text of the unit), `b_codings` (number
#'   of B's codings that can be taken over with [qda_intercoder_adopt()]).
#' @export
#' @examples
#' dir <- tempfile()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Team")
#' b <- qda_intercoder_copy(file.path(dir, "coder_b.jellyqda"))
#' qda_code(1, "Team", segment = 3)
#' qda_close()
#' qda_open(b); qda_code(1, "Team", segment = 4); qda_close()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' qda_intercoder_diff(b)[, c("segment", "code", "coded_by")]
#' qda_close()
qda_intercoder_diff <- function(other, unit = c("segment", "document"), level = c("code", "top"),
                                source = NULL, min_overlap = 1L, coders = NULL, code = NULL) {
  unit <- match.arg(unit); level <- match.arg(level)
  comparison <- .ic_build(other, unit, level, source, min_overlap, coders)
  if (!is.null(code)) code <- .diff_codes(code, comparison)
  differing <- which(comparison$MA != comparison$MB, arr.ind = TRUE)
  empty <- tibble::tibble(source_id = integer(), source = character(), segment = integer(),
                          start = integer(), end = integer(), code = character(),
                          coded_by = character(), coder = character(), text = character(),
                          b_codings = integer())
  if (nrow(differing) == 0) return(empty)
  differing <- differing[order(differing[, 1], differing[, 2]), , drop = FALSE]
  diff_units <- comparison$units[differing[, 1], , drop = FALSE]
  categories <- comparison$cats[differing[, 2]]
  coded_by_a <- comparison$MA[differing]
  texts <- comparison$matched$frozen_text[match(diff_units$source_id, comparison$matched$id)]
  n_codings_b <- vapply(seq_len(nrow(diff_units)), function(row) {
    codings_b <- comparison$cb
    sum(codings_b$sid == diff_units$source_id[row] & codings_b$cat == categories[row] &
          (pmin(diff_units$end[row], codings_b$end) - pmax(diff_units$start[row],
                                                           codings_b$start) + 1L) >= comparison$min_overlap)
  }, integer(1))
  result <- tibble::tibble(source_id = as.integer(diff_units$source_id), source = diff_units$source,
                           segment = as.integer(diff_units$segment), start = as.integer(diff_units$start),
                           end = as.integer(diff_units$end), code = categories,
                           coded_by = ifelse(coded_by_a, "A", "B"),
                           coder = ifelse(coded_by_a, comparison$coders[1], comparison$coders[2]),
                           text = .substring_or_empty(texts, diff_units$start, diff_units$end), b_codings = n_codings_b)
  if (!is.null(code)) result <- result[result$code %in% code, , drop = FALSE]
  result
}

#' The categories meant by the argument `code`. A typing error must not look
#' like "no disagreements" (A-14).
#' In: `code` (paths or labels), `comparison` (.ic_build()).
#' Out: the paths as they stand in the result; stops if a code is unknown or a
#' label belongs to several codes.
#' @noRd
.diff_codes <- function(code, comparison) {
  key_column <- if (comparison$level == "top") "root_path" else "path"
  columns <- c("path", "label", key_column)
  codes <- rbind(as.data.frame(comparison$A$codes)[columns], as.data.frame(comparison$B$codes)[columns])
  vapply(as.character(code), function(term) {
    .check_one(term, "code")   # NA: a clear message (A-18)
    paths <- unique(codes[[key_column]][.is_label(codes$path, term)])
    if (length(paths) == 0) paths <- unique(codes[[key_column]][.is_label(codes$label, term)])
    if (length(paths) == 0) stop(sprintf("No code found for '%s'.", term), call. = FALSE)
    if (length(paths) > 1) stop(sprintf("'%s' matches several codes; use the path.", term), call. = FALSE)
    paths
  }, character(1), USE.NAMES = FALSE)
}
