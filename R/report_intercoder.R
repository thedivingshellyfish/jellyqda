# jellyqda :: report_intercoder.R -- section "Intercoder agreement" of the
# HTML report (.report_html() in R/export.R): the values of the last
# comparison recorded in the audit trail (.ic_last(), R/intercoder_data.R).

#' Report section for the last recorded intercoder comparison ("" if none).
#' @param esc HTML escaping function
#' @param path_label function: code path -> label shown in the report
#' @return HTML string
#' @noRd
.ic_report_html <- function(esc, path_label) {
  comparison <- tryCatch(.ic_last(), error = function(e) NULL)
  if (is.null(comparison) || is.null(comparison$overall)) return("")
  comparison <- .ic_from_counts(comparison)   # exact values from the counts, also for old comparisons
  overall <- comparison$overall
  as_number <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) NA_real_ else as.numeric(x)
  date_shown <- tryCatch(format(as.POSIXct(comparison$created_at, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
                                if (.lang() == "de") "%d.%m.%Y" else "%Y-%m-%d"), error = function(e) "")
  unit_label <- if (identical(comparison$unit, "document")) .t("Dokumente") else .t("Segmente")
  if (.lang() == "en") unit_label <- tolower(unit_label)
  level_label <- if (identical(comparison$level, "top")) .t("Code-Familien (Code mit Subcodes)")
                 else .t("jeder Code und Subcode")
  codes <- comparison$codes
  rows <- if (is.null(codes) || length(codes) == 0 || nrow(as.data.frame(codes)) == 0) "" else {
    codes <- as.data.frame(codes)
    paste(vapply(seq_len(nrow(codes)), function(row) sprintf(
      "<tr><td>%s</td><td>%d</td><td>%d</td><td>%d</td><td>%s %%</td><td><b>%s</b></td><td>%s</td></tr>",
      esc(path_label(codes$code[row])), as.integer(codes$both[row]), as.integer(codes$only_a[row]),
      as.integer(codes$only_b[row]),
      .ic_num(100 * as_number(codes$agreement[row]), 1), .ic_num(as_number(codes$kappa[row])),
      .ic_num(as_number(codes$alpha[row]))), character(1)),
      collapse = "")
  }
  paste0(
    sprintf(.t('<p class="meta">Zwei Personen haben unabh\u00e4ngig kodiert: %s (A) und %s (B), %s. Analyseeinheit: %d %s; Kategorien: %s.</p>'),
            esc(comparison$coder_a %||% "A"), esc(comparison$coder_b %||% "B"), date_shown,
            as.integer(as_number(overall$units)), unit_label, level_label),
    sprintf(.t('<div class="kpis"><span><b>%s</b>Cohens Kappa (%s)</span><span><b>%s %%</b>\u00dcbereinstimmung</span><span><b>%s</b>Krippendorffs Alpha</span><span><b>%s</b>Brennan &amp; Prediger</span></div>'),
            .ic_num(as_number(overall$kappa)), esc(.ic_na(.ic_rating(as_number(overall$kappa)))),
            .ic_num(100 * as_number(overall$agreement), 1),
            .ic_num(as_number(overall$alpha)), .ic_num(as_number(overall$kappa_bp))),
    if (nzchar(rows)) paste0(.t("<table><thead><tr><th>Code</th><th>beide</th><th>nur A</th><th>nur B</th><th>\u00dcbereinst.</th><th>Kappa</th><th>Alpha</th></tr></thead><tbody>"),
                             rows, "</tbody></table>") else "",
    .t('<p class="meta">Kappa nach Cohen (1960), Bewertung nach Landis &amp; Koch (1977); Alpha nominal nach Hayes &amp; Krippendorff (2007), Grenzen nach Krippendorff (2004, S. 241). Werte vor einer Konsens-Kodierung.</p>'))
}

#' Values of a recorded comparison, rounded exactly from its counts.
#'
#' The audit trail keeps the 2x2 counts of every code (`both`, `only_a`,
#' `only_b`, `units`; "neither" is the rest), and the overall table is their
#' sum. Comparisons recorded before 0.11.0.9001 stored kappa, alpha and
#' agreement with three decimals; rounding those again to two could differ
#' from the app (8 / 1 / 0 / 1: app 0.62, old report 0.61). So the report
#' recomputes every value from the counts with .ic_exact(), as the app does.
#' Events without counts keep their stored values.
#' @param comparison details of an "intercoder" event (list, see .ic_last())
#' @return the same list with recomputed values in `codes` and `overall`
#' @noRd
.ic_from_counts <- function(comparison) {
  codes <- comparison$codes
  if (is.null(codes) || length(codes) == 0) return(comparison)
  codes <- as.data.frame(codes)
  needed <- c("units", "both", "only_a", "only_b")
  if (nrow(codes) == 0 || !all(needed %in% names(codes))) return(comparison)
  both <- as.numeric(codes$both); only_a <- as.numeric(codes$only_a); only_b <- as.numeric(codes$only_b)
  units <- as.numeric(codes$units); neither <- units - both - only_a - only_b
  if (anyNA(c(both, only_a, only_b, neither)) || any(neither < 0)) return(comparison)
  code_shown <- .ic_exact(both, only_a, only_b, neither)
  codes$agreement <- code_shown$agreement; codes$kappa <- code_shown$kappa; codes$alpha <- code_shown$alpha
  comparison$codes <- codes
  overall_shown <- .ic_exact(sum(both), sum(only_a), sum(only_b), sum(neither))
  overall <- comparison$overall
  if (is.null(overall)) overall <- list()
  overall$agreement <- overall_shown$agreement
  overall$kappa <- overall_shown$kappa; overall$kappa_bp <- overall_shown$kappa_bp; overall$alpha <- overall_shown$alpha
  comparison$overall <- overall
  comparison
}
