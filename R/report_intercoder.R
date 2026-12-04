# jellyqda :: report_intercoder.R -- section "Intercoder agreement" of the
# HTML report (.report_html() in R/export.R): the values of the last
# comparison recorded in the audit trail (.ic_last(), R/intercoder_data.R).

#' Report section for the last recorded intercoder comparison ("" if none).
#' @noRd
.ic_report_html <- function(esc, path_lab) {
  d <- tryCatch(.ic_last(), error = function(e) NULL)
  if (is.null(d) || is.null(d$overall)) return("")
  d <- .ic_from_counts(d)   # exact values from the counts, also for old comparisons
  o <- d$overall
  v <- function(x) if (is.null(x) || length(x) == 0 || is.na(x)) NA_real_ else as.numeric(x)
  when <- tryCatch(format(as.POSIXct(d$created_at, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
                          if (.lang() == "de") "%d.%m.%Y" else "%Y-%m-%d"), error = function(e) "")
  unit_lab <- if (identical(d$unit, "document")) .t("Dokumente") else .t("Segmente")
  if (.lang() == "en") unit_lab <- tolower(unit_lab)
  lvl_lab <- if (identical(d$level, "top")) .t("Code-Familien (Code mit Subcodes)") else .t("jeder Code und Subcode")
  cd <- d$codes
  rows <- if (is.null(cd) || length(cd) == 0 || nrow(as.data.frame(cd)) == 0) "" else {
    cd <- as.data.frame(cd)
    paste(vapply(seq_len(nrow(cd)), function(i) sprintf(
      "<tr><td>%s</td><td>%d</td><td>%d</td><td>%d</td><td>%s %%</td><td><b>%s</b></td><td>%s</td></tr>",
      esc(path_lab(cd$code[i])), as.integer(cd$both[i]), as.integer(cd$only_a[i]), as.integer(cd$only_b[i]),
      .ic_num(100 * v(cd$agreement[i]), 1), .ic_num(v(cd$kappa[i])), .ic_num(v(cd$alpha[i]))), character(1)),
      collapse = "")
  }
  paste0(
    sprintf(.t('<p class="meta">Zwei Personen haben unabh\u00e4ngig kodiert: %s (A) und %s (B), %s. Analyseeinheit: %d %s; Kategorien: %s.</p>'),
            esc(d$coder_a %||% "A"), esc(d$coder_b %||% "B"), when, as.integer(v(o$units)), unit_lab, lvl_lab),
    sprintf(.t('<div class="kpis"><span><b>%s</b>Cohens Kappa (%s)</span><span><b>%s %%</b>\u00dcbereinstimmung</span><span><b>%s</b>Krippendorffs Alpha</span><span><b>%s</b>Brennan &amp; Prediger</span></div>'),
            .ic_num(v(o$kappa)), esc(.ic_na(.ic_rating(v(o$kappa)))), .ic_num(100 * v(o$agreement), 1),
            .ic_num(v(o$alpha)), .ic_num(v(o$kappa_bp))),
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
#' @noRd
.ic_from_counts <- function(d) {
  cd <- d$codes
  if (is.null(cd) || length(cd) == 0) return(d)
  cd <- as.data.frame(cd)
  need <- c("units", "both", "only_a", "only_b")
  if (nrow(cd) == 0 || !all(need %in% names(cd))) return(d)
  a <- as.numeric(cd$both); b <- as.numeric(cd$only_a); c <- as.numeric(cd$only_b)
  n <- as.numeric(cd$units); dd <- n - a - b - c
  if (anyNA(c(a, b, c, dd)) || any(dd < 0)) return(d)
  sx <- .ic_exact(a, b, c, dd)
  cd$agreement <- sx$agreement; cd$kappa <- sx$kappa; cd$alpha <- sx$alpha
  d$codes <- cd
  so <- .ic_exact(sum(a), sum(b), sum(c), sum(dd))
  o <- d$overall
  if (is.null(o)) o <- list()
  o$agreement <- so$agreement; o$kappa <- so$kappa; o$kappa_bp <- so$kappa_bp; o$alpha <- so$alpha
  d$overall <- o
  d
}
