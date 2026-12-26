# jellyqda :: report_cases.R -- section "Cases" of the HTML report
#
# Called from .report_html() (R/export.R) when the project has cases:
#   1. a table of the cases: name, what belongs to them, case variables
#   2. codes x cases (codings per case, codes count their subcodes) -- only
#      up to 12 cases, otherwise the table would not fit on A4
#   3. per case variable: codes x values (like the case comparison of
#      document variables)
# Uses the CSS of the report (tables, .rc/.sw colour marks).

#' @param codes code tree (.code_tree(), with root_color)
#' @param esc HTML escaping function
#' @return HTML string ("" if there are no cases)
#' @noRd
.report_cases_html <- function(codes, esc) {
  cases <- qda_cases()
  if (nrow(cases) == 0) return("")
  variables <- attr(cases, "variables")   # column name -> variable (A-19)
  var_names <- unname(variables)
  members_text <- ifelse(cases$passages > 0,
                         sprintf(.t("%d Stelle(n) in %s"), cases$passages, esc(cases$sources)),
                         esc(cases$sources))
  header <- paste0("<th>", c(.t("Fall"), .t("Bestandteile"), esc(var_names)), "</th>", collapse = "")
  body_rows <- vapply(seq_len(nrow(cases)), function(row) {
    paste0("<tr><td><b>", esc(cases$name[row]), "</b>",
           if (nzchar(cases$description[row] %||% ""))
             paste0("<br><span class=\"meta\">", esc(cases$description[row]), "</span>") else "",
           '</td><td style="text-align:left">', members_text[row], "</td>",
           paste0("<td>", vapply(names(variables), function(column) esc(cases[[column]][row] %||% "") %||% "",
                                 character(1)), "</td>", collapse = ""), "</tr>")
  }, character(1))
  html <- paste0("<table><thead><tr>", header, "</tr></thead><tbody>", paste(body_rows, collapse = ""),
                 "</tbody></table>")
  if (nrow(codes) == 0) return(html)
  matrix_table <- function(case_matrix, label, counts = TRUE) {
    value_columns <- .case_matrix_value_columns(case_matrix)                   # audit A-10 / F-5
    groups <- value_columns$cols
    n_cases <- if (counts) attr(case_matrix, "n_units") else NULL
    rows <- vapply(seq_len(nrow(codes)), function(row) {
      is_sub <- codes$depth[row] > 1L
      sprintf('<tr class="%s" style="--c:%s"><td><span class="rc" style="padding-left:%dpx"><span class="sw%s"></span>%s</span></td>%s</tr>',
              if (is_sub) "" else "top", esc(codes$root_color[row]), (codes$depth[row] - 1L) * 14L,
              if (is_sub) " sub" else "",
              esc(codes$label[row]),
              paste0("<td>", vapply(groups, function(group) {
                count <- case_matrix[[group]][row]
                if (count > 0) as.character(count) else "\u2013"
              }, character(1)),
                     "</td>", collapse = ""))
    }, character(1))
    paste0(if (nzchar(label)) paste0("<h3>", esc(label), "</h3>") else "", "<table><thead><tr><th>Code</th>",
           paste0("<th>", esc(value_columns$labels),
                  if (!is.null(n_cases)) paste0("<br>(", n_cases[groups], .t(" F\u00e4lle)")) else "", "</th>",
                  collapse = ""),
           "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table>")
  }
  if (nrow(cases) <= 12) html <- paste0(html, "<h3>", .t("Codes je Fall"), "</h3>",
                                        matrix_table(qda_case_matrix(unit = "case"), "", counts = FALSE))
  for (var_name in var_names) html <- paste0(html, matrix_table(qda_case_matrix(var_name, unit = "case"), var_name))
  html
}
