# jellyqda :: intercoder.R -- qda_intercoder(): intercoder agreement between
# the active project (coder A) and a second coder's project file (coder B).
# Workflow and the other intercoder files: see the overview in
# R/intercoder_stats.R. Every comparison is written to the audit trail
# (action "intercoder", not undoable); the report shows the last one.

#' Intercoder agreement between this project and a second coder's project
#'
#' Compares the codings of the **active project** (coder A) with those of
#' a second project file (coder B, usually made with
#' [qda_intercoder_copy()]) and computes, per code and overall:
#'
#' * **percent agreement** -- share of units both coders treated alike,
#' * **Cohen's kappa** -- agreement corrected for chance (Cohen 1960),
#'   with the verbal rating after Landis & Koch (1977),
#' * **Brennan & Prediger's kappa** -- chance agreement fixed at 1/2; stable
#'   for rare codes, where Cohen's kappa is low despite high agreement,
#' * **Krippendorff's alpha** (nominal, computed as in Hayes & Krippendorff
#'   2007) -- common in content analysis; values from .800 are usually
#'   considered reliable, .667 to .800 allow tentative conclusions
#'   (Krippendorff 2004, p. 241).
#'
#' **Units of analysis** are the segments of the active project (e.g.
#' speaker turns) or whole documents. A unit counts as coded with a code when
#' a coding of that code overlaps it by at least `min_overlap` characters, so
#' the two coders do not have to mark exactly the same characters.
#' Documents are matched by their text (names may differ), codes by their
#' path. Codes nobody used in the compared documents are left out.
#'
#' The other file is only read, never changed. Each comparison is recorded
#' in the audit trail (for the methods section) and shown in the report.
#'
#' @param other Path to the second coder's `.jellyqda` file.
#' @param unit `"segment"` (default) or `"document"`.
#' @param level `"code"` (every code and subcode on its own) or `"top"`
#'   (a code together with all its subcodes, i.e. code families).
#' @param source Optional documents (ids or names of the active project) to
#'   compare; default all documents both projects contain.
#' @param min_overlap Minimum number of characters a coding must overlap a
#'   unit to count.
#' @param coders Two names for the coders; default the two file names.
#' @param log Logical; record the result in the audit trail.
#' @return A tibble with one row per code plus a first row `scope =
#'   "overall"` (all codes pooled): `scope`, `code` (path), `units`,
#'   `both`, `only_a`, `only_b`, `neither`, `agreement`, `kappa`,
#'   `kappa_bp`, `alpha`, `rating`, `in_a`, `in_b` (the code exists in the
#'   project of A / B). The overall row also has `mean_kappa` (mean over the
#'   codes). Attribute `"info"`: coders, files, compared and missing
#'   documents, unit and level.
#' @references
#' Cohen, J. (1960). A coefficient of agreement for nominal scales.
#' *Educational and Psychological Measurement*, 20(1), 37--46.
#'
#' Brennan, R. L., & Prediger, D. J. (1981). Coefficient kappa: Some uses,
#' misuses, and alternatives. *Educational and Psychological Measurement*,
#' 41(3), 687--699.
#'
#' Landis, J. R., & Koch, G. G. (1977). The measurement of observer agreement
#' for categorical data. *Biometrics*, 33(1), 159--174.
#'
#' Hayes, A. F., & Krippendorff, K. (2007). Answering the call for a
#' standard reliability measure for coding data. *Communication Methods and
#' Measures*, 1(1), 77--89.
#'
#' Krippendorff, K. (2004). *Content Analysis: An Introduction to Its
#' Methodology* (2nd ed.). Sage.
#' @seealso [qda_intercoder_copy()], [qda_intercoder_diff()],
#'   [qda_intercoder_adopt()]
#' @export
#' @examples
#' dir <- tempfile()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path"); qda_code_add("Team")
#' b <- qda_intercoder_copy(file.path(dir, "coder_b.jellyqda"))
#' qda_code(1, "Career path", segment = 2); qda_code(1, "Team", segment = 3)
#' qda_close()
#' qda_open(b)                       # coder B codes independently
#' qda_code(1, "Career path", segment = 2); qda_code(1, "Team", segment = 4)
#' qda_close()
#' qda_open(file.path(dir, "coder_a.jellyqda"))
#' qda_intercoder(b)
#' qda_intercoder(b, level = "top", unit = "document")
#' qda_close()
qda_intercoder <- function(other, unit = c("segment", "document"), level = c("code", "top"),
                           source = NULL, min_overlap = 1L, coders = NULL, log = TRUE) {
  unit <- match.arg(unit); level <- match.arg(level)
  comparison <- .ic_build(other, unit, level, source, min_overlap, coders)
  marks_a <- comparison$MA; marks_b <- comparison$MB
  both <- colSums(marks_a & marks_b)
  only_a <- colSums(marks_a & !marks_b); only_b <- colSums(!marks_a & marks_b); neither <- colSums(!marks_a & !marks_b)
  code_stats <- .ic_stats(both, only_a, only_b, neither)
  code_shown <- .ic_exact(both, only_a, only_b, neither)                              # shown values, exact
  per_code <- tibble::tibble(scope = rep("code", length(comparison$cats)), code = comparison$cats,
                             units = as.integer(both + only_a + only_b + neither), both = as.integer(both),
                             only_a = as.integer(only_a), only_b = as.integer(only_b), neither = as.integer(neither),
                             agreement = code_stats$agreement, kappa = code_stats$kappa, kappa_bp = code_stats$kappa_bp,
                             alpha = code_stats$alpha, rating = .ic_rating(code_shown$kappa),
                             in_a = comparison$in_a, in_b = comparison$in_b, mean_kappa = NA_real_)
  total_both <- sum(both); total_only_a <- sum(only_a); total_only_b <- sum(only_b); total_neither <- sum(neither)
  overall_stats <- .ic_stats(total_both, total_only_a, total_only_b, total_neither)
  # the overall row pools units x codes: exact rounding matters most here
  overall_shown <- .ic_exact(total_both, total_only_a, total_only_b, total_neither)
  mean_kappa <- if (any(!is.na(code_stats$kappa))) mean(code_stats$kappa, na.rm = TRUE) else NA_real_
  overall <- tibble::tibble(scope = "overall", code = .t("(alle Codes)"), units = nrow(comparison$units),
                            both = as.integer(total_both), only_a = as.integer(total_only_a),
                            only_b = as.integer(total_only_b),
                            neither = as.integer(total_neither), agreement = overall_stats$agreement,
                            kappa = overall_stats$kappa,
                            kappa_bp = overall_stats$kappa_bp, alpha = overall_stats$alpha,
                            rating = .ic_rating(overall_shown$kappa),
                            in_a = NA, in_b = NA, mean_kappa = mean_kappa)
  result <- rbind(overall, per_code)
  info <- list(coder_a = comparison$coders[1], coder_b = comparison$coders[2],
               file_a = basename(project_path()), file_b = basename(comparison$path_b),
               documents = comparison$matched$name, missing_documents = comparison$missing_docs,
               unit = unit, level = level, min_overlap = comparison$min_overlap,
               created_at = .now())
  attr(result, "info") <- info
  if (isTRUE(log)) {
    # the audit trail keeps the values exactly as shown in the app (two
    # decimals; agreement: one decimal in percent), so the report, which reads
    # them from here, shows the same numbers and ratings (no double rounding).
    # Rounded exactly from the counts (.ic_exact); the mean kappa has no counts
    # and uses .ic_shown() (see there: no guarantee within 1e-9 of a "...5").
    log_event("intercoder", c(info, list(
      overall = list(units = nrow(comparison$units), agreement = overall_shown$agreement, kappa = overall_shown$kappa,
                     kappa_bp = overall_shown$kappa_bp, alpha = overall_shown$alpha,
                     mean_kappa = .ic_shown(mean_kappa)),
      codes = data.frame(code = per_code$code, units = per_code$units, both = per_code$both,
                         only_a = per_code$only_a, only_b = per_code$only_b,
                         agreement = code_shown$agreement, kappa = code_shown$kappa,
                         alpha = code_shown$alpha, stringsAsFactors = FALSE),
      desc = sprintf(.t("Intercoder-\u00dcbereinstimmung mit %s: Kappa = %s, %s %% \u00fcbereinstimmend (%d Einheiten)"),
                     basename(comparison$path_b),
                     .ic_num(overall_shown$kappa, 2),        # decimal comma in German (audit A-8)
                     .ic_num(100 * overall_shown$agreement, 1),
                     nrow(comparison$units)))))
  }
  result
}
