# jellyqda :: app_server_pseudonyms.R -- part of the Shiny server of qda_app()
#
# Server part pseudonymisation at import: the link "Pseudonymisieren \u2026"
# under the import button opens a dialog for the key list (one line
# "Name = Ersatz" each, or a CSV / Excel file). The list is kept only for
# this app session (rv$pseudo) -- never in the project. While it is active,
# "Importieren" and the survey import replace the names before the text is
# frozen (R/pseudonymise.R). If the app loads the page again itself ("Rescue
# project", "Reset layout", other language), the list stays active; it is kept in
# memory until then, never in a file or the browser. With files chosen, the dialog shows how often
# each name would be replaced.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

# pseudonymisation dialog
#' @noRd
.srv_pseudonyms <- function(input, output, session, rv, shared) {
  esc <- shared$esc
  # list(key_list, lines) from .keep_for_reload(), for one page only (ST-69)
  kept <- shared$kept$kept_pseudonyms
  rv$pseudo <- kept$key_list              # active key list (qda_pseudonyms()) or NULL
  rv$pseudo_lines <- kept$lines %||% ""   # its text, to show it again in the dialog
  rv$pseudo_note <- NULL     # message about the loaded list: list(kind = "warn" / "error", text)
  rv$pseudo_tried <- FALSE   # TRUE after "Apply" with a line that cannot be read

  output$pseudo_state <- shiny::renderUI({
    key_list <- rv$pseudo
    if (is.null(key_list)) return(NULL)
    shiny::div(class = "jq-hint pseudo-on", sprintf(.t("Pseudonymisierung aktiv: %d Name(n) werden beim Import ersetzt."), length(key_list)))
  })

  shiny::observeEvent(input$pseudo_btn, {
    rv$pseudo_note <- NULL; rv$pseudo_tried <- FALSE
    # the ticks of the active list, like its lines: with the default ones, "Apply"
    # would leave names in the next import that were replaced before (EN-47)
    active <- rv$pseudo
    shiny::showModal(shiny::modalDialog(
      title = .t("Pseudonymisieren beim Import"), size = "l", easyClose = FALSE,
      shiny::p(class = "jq-sub", .t("Namen von Personen, Orten, Firmen \u2026 werden ersetzt, bevor der Text eingefroren wird \u2013 im Text und im Dokumentnamen. Die Liste bleibt nur in dieser Sitzung und wird nicht im Projekt gespeichert; die Originaldateien werden nicht nach originals/ kopiert. Bewahre deine Zuordnungsliste getrennt und sicher auf.")),
      shiny::textAreaInput("pseudo_text", .t("Eine Zeile je Name: Original = Ersatz"), value = rv$pseudo_lines, rows = 7, width = "100%",
                           placeholder = "Anna Schmidt = [Person A]\nAnna = [Person A]\nHamburg = [Stadt 1]"),
      shiny::fileInput("pseudo_file", .t("\u2026 oder eine Liste laden (CSV / Excel: Original, Ersatz)"), accept = c(".csv", ".tsv", ".txt", ".xlsx"),
                       buttonLabel = .t("Datei w\u00e4hlen\u2026"), placeholder = .t("keine Datei gew\u00e4hlt")),
      shiny::uiOutput("pseudo_note"),
      shiny::div(class = "csrow",
        shiny::checkboxInput("pseudo_word", .t("nur ganze W\u00f6rter (\u201eIna\u201c trifft nicht \u201eMartina\u201c)"), !isFALSE(attr(active, "whole_word"))),
        shiny::checkboxInput("pseudo_case", .t("Gro\u00df-/Kleinschreibung ignorieren"), isTRUE(attr(active, "ignore_case")))),
      shiny::uiOutput("pseudo_preview"),
      footer = shiny::tagList(shiny::actionButton("pseudo_off", .t("Ausschalten"), class = "btn-outline-secondary"),
                              shiny::modalButton(.t("Abbrechen")),
                              shiny::actionButton("pseudo_ok", .t("\u00dcbernehmen"), class = "btn-primary"))))
  })
  shiny::observeEvent(input$pseudo_file, {
    upload <- input$pseudo_file
    rv$pseudo_note <- NULL; rv$pseudo_tried <- FALSE
    # messages stand in the dialog: a notification would cover its buttons in
    # a narrow window. After a warning (other encoding) the list is still loaded.
    show_warning <- function(w) {
      rv$pseudo_note <- list(kind = "warn", text = conditionMessage(w))
      invokeRestart("muffleWarning")
    }
    key_list <- tryCatch(withCallingHandlers(qda_pseudonyms(stats::setNames(upload$datapath[1], NULL)),
                                             warning = show_warning),
                         error = function(e) { rv$pseudo_note <- list(kind = "error", text = conditionMessage(e)); NULL })
    if (is.null(key_list)) return()
    shiny::updateTextAreaInput(session, "pseudo_text", value = paste(names(key_list), "=", key_list, collapse = "\n"))
  })
  output$pseudo_note <- shiny::renderUI({
    note <- rv$pseudo_note
    if (is.null(note)) return(NULL)
    shiny::div(class = paste("jq-note", note$kind), role = "alert", note$text)
  })
  # number of the first typed line that cannot be read, NULL if all can
  unreadable_line <- shiny::reactive({
    lines <- strsplit(input$pseudo_text %||% "", "\n", fixed = TRUE)[[1]]
    numbers <- which(nzchar(trimws(lines)) & !.is_key_line(lines))   # R/pseudonymise.R
    if (length(numbers)) numbers[1] else NULL
  })
  # the key list typed in the dialog: named character (original -> replacement),
  # NULL when empty or while a line is unreadable
  typed_key_list <- shiny::reactive({
    key_text <- input$pseudo_text %||% ""
    if (!nzchar(trimws(key_text)) || !is.null(unreadable_line())) return(NULL)
    # the empty second element: typed text is never the path of a key file
    qda_pseudonyms(c(key_text, ""), whole_word = isTRUE(input$pseudo_word %||% TRUE),
                   ignore_case = isTRUE(input$pseudo_case))
  })
  output$pseudo_preview <- shiny::renderUI({
    if (!is.null(unreadable_line())) {
      # a quiet hint while typing, red only after "Apply"
      return(shiny::div(class = if (rv$pseudo_tried) "jq-note error" else "jq-sub",
                        role = if (rv$pseudo_tried) "alert",
                        sprintf(.t("Zeile %d: Bitte als \u201eOriginal = Ersatz\u201c schreiben."), unreadable_line())))
    }
    key_list <- typed_key_list()
    if (is.null(key_list) || !length(key_list)) return(shiny::div(class = "jq-sub", .t("Noch keine Namen eingetragen.")))
    files <- input$import_files
    if (is.null(files)) return(shiny::div(class = "jq-sub", sprintf(.t("%d Name(n) in der Liste. W\u00e4hle unter \u201eDateien\u2026\u201c Transkripte, dann siehst du hier, wie oft jeder Name ersetzt wird."), length(key_list))))
    preview <- tryCatch(.pseudo_preview(files$datapath, files$name, key_list), error = function(e) NULL)
    if (is.null(preview)) return(NULL)
    totals <- stats::aggregate(n ~ original + replacement, preview, sum)
    totals <- totals[match(names(key_list), totals$original), ]
    shiny::HTML(paste0('<table class="antable"><thead><tr><th>', .t("Original"), "</th><th>", .t("Ersatz"), "</th><th>",
      sprintf(.t("Treffer in %d Datei(en)"), nrow(files)), "</th></tr></thead><tbody>",
      paste(sprintf('<tr%s><td>%s</td><td>%s</td><td>%s</td></tr>', ifelse(totals$n == 0, ' class="zero"', ""), esc(totals$original), esc(totals$replacement),
                    ifelse(totals$n == 0, .t("0 \u2013 anders geschrieben oder schon Teil eines l\u00e4ngeren Namens?"), as.character(totals$n))), collapse = ""), "</tbody></table>"))
  })
  shiny::observeEvent(input$pseudo_ok, {
    key_list <- typed_key_list()
    if (!is.null(unreadable_line())) {   # the dialog stays open, no real name gets in
      rv$pseudo_tried <- TRUE; return()
    }
    rv$pseudo <- if (length(key_list)) key_list else NULL
    rv$pseudo_lines <- input$pseudo_text %||% ""
    shiny::removeModal()
    if (length(key_list)) shiny::showNotification(sprintf(.t("Pseudonymisierung aktiv: %d Name(n)."), length(key_list)), type = "message")
  })
  shiny::observeEvent(input$pseudo_off, {
    rv$pseudo <- NULL; rv$pseudo_lines <- ""
    shiny::removeModal()
    shiny::showNotification(.t("Pseudonymisierung ausgeschaltet."), type = "message")
  })
}
