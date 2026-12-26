# jellyqda :: app_server_merge.R -- part of the Shiny server of qda_app()
#
# Server part merging projects: "Projekt zusammenf\u00fchren \u2026" in the export
# menu opens a dialog. After choosing the .jellyqda file of a team member the
# dialog shows what would be added (qda_merge(dry_run = TRUE), R/merge.R);
# "Zusammenf\u00fchren" merges -- after an automatic backup, because merging is
# not undone with Ctrl+Z.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

# merge dialog
#' @noRd
.srv_merge <- function(input, output, session, rv, shared) {
  bump <- shared$bump
  rv$merge <- NULL      # list(path, name) of the chosen file

  shiny::observeEvent(input$merge_btn, {
    rv$merge <- NULL
    shiny::showModal(shiny::modalDialog(
      title = .t("Projekt zusammenf\u00fchren"), size = "l", easyClose = FALSE,
      shiny::p(class = "jq-sub", .t("Holt die Arbeit aus einer anderen Projektdatei \u2013 z. B. der Kopie, die eine Kollegin kodiert hat \u2013 in dieses Projekt: Codings, neue Codes, Memos, Variablen, F\u00e4lle und auf Wunsch Dokumente, die hier fehlen. Dokumente werden am Text erkannt (bei gleichem Text am Namen), Codes am Pfad; nichts wird doppelt \u00fcbernommen. Die andere Datei wird nur gelesen.")),
      shiny::fileInput("merge_file", NULL, accept = ".jellyqda", buttonLabel = .t("Datei w\u00e4hlen\u2026"),
                       placeholder = .t("keine Datei gew\u00e4hlt")),
      shiny::checkboxInput("merge_add_docs", .t("Dokumente, die hier fehlen, hinzuf\u00fcgen"), TRUE),
      shiny::uiOutput("merge_preview"),
      footer = shiny::tagList(shiny::modalButton(.t("Abbrechen")),
                              shiny::actionButton("merge_go", .t("Zusammenf\u00fchren"), class = "btn-primary"))))
  })
  shiny::observeEvent(input$merge_file, {
    upload <- input$merge_file
    rv$merge <- list(path = upload$datapath[1], name = upload$name[1])
  })
  # in: the dry-run result of qda_merge(); out: HTML table new / already there /
  # conflicts per kind of data
  table_html <- function(preview) {
    # a document that cannot be matched is no conflict of values: it is named
    # below the table instead
    preview$conflicts[preview$what == "documents"] <- 0L
    row_labels <- c(documents = .t("Dokumente"), codes = .t("Codes"), codings = .t("Codings"), memos = .t("Memos"),
                    variables = .t("Variablen"), summaries = .t("Summary-Grid"), cases = .t("F\u00e4lle"))
    paste0('<table class="antable"><thead><tr><th></th><th>', .t("neu"), "</th><th>", .t("schon da"), "</th><th>", .t("Konflikte"),
           "</th></tr></thead><tbody>", paste(sprintf("<tr><td>%s</td><td><b>%d</b></td><td>%d</td><td>%s</td></tr>",
             row_labels[preview$what], preview$added, preview$already,
             ifelse(preview$conflicts > 0, sprintf("<b>%d</b>", preview$conflicts), "0")), collapse = ""),
           "</tbody></table>")
  }
  output$merge_preview <- shiny::renderUI({
    chosen <- rv$merge
    if (is.null(chosen)) return(NULL)
    result <- tryCatch(qda_merge(chosen$path, add_documents = isTRUE(input$merge_add_docs), dry_run = TRUE),
                       error = function(e) structure(list(), error = conditionMessage(e)))
    if (!is.null(attr(result, "error"))) return(shiny::div(class = "jq-hint ic-error", attr(result, "error")))
    shiny::tagList(
      shiny::p(shiny::strong(sprintf(.t("Vorschau f\u00fcr %s:"), chosen$name))),
      shiny::HTML(table_html(result)),
      if (sum(result$conflicts[result$what != "documents"])) shiny::p(class = "jq-sub", .t("Konflikte: Wo beide Projekte einen anderen Wert haben (Variable, Summary-Grid, Kommentar zu einem Coding, Kodierleitfaden, Fallbeschreibung), beh\u00e4lt dieses Projekt seinen Wert.")),
      if (length(attr(result, "different_codes"))) shiny::p(
        class = "jq-note warn",
        sprintf(.t("Anderer Kodierleitfaden (Definition, Ankerbeispiel oder Kodierregel) bei: %s. Die Codings werden trotzdem \u00fcbernommen; kl\u00e4rt, ob ihr dasselbe meint."),
                paste(attr(result, "different_codes"), collapse = ", "))),
      if (isTRUE(attr(result, "skipped_documents") > 0)) shiny::p(class = "jq-sub", sprintf(.t("%d Dokument(e) fehlen hier und werden mit ihren Codings ausgelassen."), attr(result, "skipped_documents"))),
      if (length(attr(result, "unclear_documents"))) shiny::p(
        class = "jq-note warn",
        sprintf(.t("%d Dokument(e) nicht eindeutig zuzuordnen (gleicher Text, anderer Name). Sie werden mit ihren Codings ausgelassen: %s"),
                length(attr(result, "unclear_documents")), paste(attr(result, "unclear_documents"), collapse = ", "))),
      shiny::p(class = "jq-sub", .t("Vor dem Zusammenf\u00fchren legt jellyqda automatisch ein Backup an \u2013 r\u00fcckg\u00e4ngig machst du es, indem du dieses Backup wiederherstellst. Schritte von vor dem Zusammenf\u00fchren lassen sich danach nicht mehr mit Strg+Z zur\u00fccknehmen.")))
  })
  shiny::observeEvent(input$merge_go, {
    chosen <- rv$merge
    if (is.null(chosen)) { shiny::showNotification(.t("Bitte zuerst eine Datei w\u00e4hlen."), type = "warning"); return() }
    result <- tryCatch(shiny::withProgress(message = .t("Projekte werden zusammengef\u00fchrt"), value = 0.4,
                                           qda_merge(chosen$path, add_documents = isTRUE(input$merge_add_docs),
                                                     backup_dir = .app_backup_dir())),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    if (is.null(result)) return()
    shiny::removeModal(); rv$merge <- NULL; bump()
    # in: kind of data; out: how many were added
    added_count <- function(what) result$added[result$what == what]
    shiny::showNotification(sprintf(.t("Zusammengef\u00fchrt: %d Codings, %d Codes, %d Memos, %d Dokumente neu (Backup angelegt)."),
                                    added_count("codings"), added_count("codes"), added_count("memos"),
                                    added_count("documents")), type = "message", duration = 8)
  })
}
