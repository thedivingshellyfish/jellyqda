# jellyqda :: match_sources.R -- which document of another project is which?
#
# Used by the intercoder comparison (R/intercoder_data.R) and by qda_merge()
# (R/merge.R). Documents are recognised by their frozen text, because names
# may differ. Several documents can have the same text, though, e.g. two
# respondents of a survey who both answered "Fine.". Then the name decides:
# names are unique within a project, cannot be changed, and copies keep them.

#' Find the document of the open project for each document of another one.
#' In: `ours`, `theirs` (data frames with name, hash of the text, meta_json).
#' Out: list(row = row number in `ours` for each row of `theirs`, NA = none;
#' unclear = TRUE where several documents could be meant, so none is chosen).
#' @noRd
.match_sources <- function(ours, theirs) {
  row <- rep(NA_integer_, nrow(theirs)); unclear <- rep(FALSE, nrow(theirs))
  our_respondents <- .source_respondents(ours$meta_json)
  their_respondents <- .source_respondents(theirs$meta_json)
  our_groups <- split(seq_len(nrow(ours)), ours$hash)
  their_groups <- split(seq_len(nrow(theirs)), theirs$hash)
  for (hash in intersect(names(our_groups), names(their_groups))) {
    our_rows <- our_groups[[hash]]; their_rows <- their_groups[[hash]]
    only_one <- length(our_rows) == 1 && length(their_rows) == 1
    # 1. same name
    row[their_rows] <- our_rows[match(theirs$name[their_rows], ours$name[our_rows])]
    #    or the same letters: older versions kept the name of a Mac file as it was (EN-37)
    for (their_row in their_rows[is.na(row[their_rows])]) {
      free <- setdiff(our_rows, row)
      same <- free[.clean_code_label(ours$name[free]) == .clean_code_label(theirs$name[their_row])]
      if (length(same) == 1) row[their_row] <- same
    }
    # 2. what is left: a respondent is never another respondent
    for (their_row in their_rows[is.na(row[their_rows])]) {
      candidates <- setdiff(our_rows, row)
      same <- our_respondents[candidates] == their_respondents[their_row]   # NA: not from a survey
      candidates <- candidates[is.na(same) | same]
      certain <- length(candidates) == 1 && (only_one || isTRUE(same[!is.na(same) & same]))
      if (certain) row[their_row] <- candidates
      else unclear[their_row] <- length(candidates) > 0
    }
  }
  list(row = row, unclear = unclear)
}

#' The respondent of each survey document (R/import_survey.R), else NA.
#' @noRd
.source_respondents <- function(meta_json) {
  vapply(meta_json, function(json) {
    meta <- .read_details(json)
    if (is.null(meta$respondent)) NA_character_ else as.character(meta$respondent)
  }, character(1), USE.NAMES = FALSE)
}
