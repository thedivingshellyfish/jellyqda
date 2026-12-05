# jellyqda :: app_server_survey.R -- part of the Shiny server of qda_app()
#
# Server part survey import: the button "Fragebogen importieren" in the
# documents panel opens a dialog. After choosing a CSV or Excel file the
# dialog suggests the column roles (id, open answers, variables; see
# .survey_roles() in R/import_survey.R), shows how the first document will
# look and imports on "Importieren". An Excel file with several sheets gets
# a sheet chooser.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

# survey import dialog
#' @noRd
.srv_survey <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc
  rv$survey <- NULL      # list(path, name, df, roles) of the chosen file

  shiny::observeEvent(input$survey_btn, {
    rv$survey <- NULL
    shiny::showModal(shiny::modalDialog(
      title = .t("Fragebogen importieren"), size = "l", easyClose = FALSE,
      shiny::p(class = "jq-sub", .t("Offene Antworten aus einer Online-Umfrage (SoSci Survey, LimeSurvey, Qualtrics, Google Forms \u2026), gespeichert als CSV oder Excel: Jede befragte Person wird ein Dokument, jede offene Antwort ein Segment, ausgew\u00e4hlte Spalten werden Variablen.")),
      shiny::fileInput("survey_file", NULL, accept = c(".csv", ".tsv", ".xlsx", ".xls"),
                       buttonLabel = .t("Datei w\u00e4hlen\u2026"), placeholder = .t("keine Datei gew\u00e4hlt")),
      shiny::uiOutput("survey_setup"),
      footer = shiny::tagList(shiny::modalButton(.t("Abbrechen")),
                              shiny::actionButton("survey_go", .t("Importieren"), class = "btn-primary"))))
  })

  # read the file (again, when another Excel sheet is chosen)
  read_file <- function(path, name, sheet = 1) {
    tryCatch({
      sheets <- if (tolower(tools::file_ext(name)) %in% c("xlsx", "xls") && requireNamespace("readxl", quietly = TRUE))
        readxl::excel_sheets(path) else character()
      df <- .read_survey(path, sheet = sheet, name = name)
      list(path = path, name = name, df = df, roles = .survey_roles(df), sheets = sheets, sheet = sheet)
    }, error = function(e) list(error = conditionMessage(e), path = path, name = name, sheet = sheet,
                                sheets = rv$survey$sheets %||% character()))
  }
  shiny::observeEvent(input$survey_file, {
    f <- input$survey_file
    rv$survey <- read_file(f$datapath[1], f$name[1])
  })
  shiny::observeEvent(input$survey_sheet, {
    s <- rv$survey
    if (is.null(s) || identical(input$survey_sheet, s$sheets[s$sheet] %||% s$sheet)) return()
    rv$survey <- read_file(s$path, s$name, match(input$survey_sheet, s$sheets))
  }, ignoreInit = TRUE)

  output$survey_setup <- shiny::renderUI({
    s <- rv$survey
    if (is.null(s)) return(NULL)
    sheet_ui <- if (length(s$sheets) > 1)
      shiny::selectInput("survey_sheet", .t("Tabellenblatt"), s$sheets, selected = s$sheets[s$sheet], selectize = FALSE)
    if (!is.null(s$error)) return(shiny::tagList(sheet_ui, shiny::div(class = "jq-hint ic-error", s$error)))
    r <- s$roles; cols <- r$column
    lab <- function(cl) { x <- gsub("\\s+", " ", cl); ifelse(nchar(x) > 70, paste0(substr(x, 1, 69), "\u2026"), x) }
    choices <- stats::setNames(cols, lab(cols))
    shiny::tagList(
      sheet_ui,
      shiny::p(shiny::strong(sprintf(.t("%d Personen, %d Spalten."), nrow(s$df), length(cols))), " ",
               .t("Die Rollen der Spalten sind vorgeschlagen \u2013 bitte pr\u00fcfen.")),
      shiny::selectInput("survey_id", .t("ID der Person"), selectize = FALSE,
                         c(stats::setNames("", .t("(Zeilennummer)")), choices),
                         selected = cols[r$role == "id"][1] %||% ""),
      shiny::selectizeInput("survey_text", .t("Offene Fragen (werden Text)"), choices, multiple = TRUE,
                            selected = cols[r$role == "text"], width = "100%"),
      shiny::selectizeInput("survey_vars", .t("Variablen (z. B. Alter, Studiengang)"), choices, multiple = TRUE,
                            selected = cols[r$role == "variable"], width = "100%"),
      shiny::checkboxInput("survey_code", .t("Antworten nach Frage vorcodieren (ein Code je Frage)"), TRUE),
      shiny::textInput("survey_prefix", .t("Dokumentnamen beginnen mit"), sub("\\.[A-Za-z0-9]+$", "", s$name)),
      shiny::uiOutput("survey_preview"))
  })

  output$survey_preview <- shiny::renderUI({
    s <- rv$survey
    if (is.null(s) || !is.null(s$error)) return(NULL)
    text <- input$survey_text
    if (!length(text)) return(shiny::div(class = "jq-hint", .t("Mindestens eine offene Frage w\u00e4hlen.")))
    df <- s$df
    for (i in seq_len(nrow(df))) {                       # first respondent with an answer
      ans <- .survey_answers(df, text, i)               # "no answer" values (-9, k. A.) left out
      if (any(nzchar(ans))) break
    }
    d <- .survey_doc(text[nzchar(ans)], ans[nzchar(ans)])
    idv <- if (nzchar(input$survey_id %||% "")) df[[input$survey_id]][i] else sprintf("%03d", i)
    vars <- input$survey_vars
    vtxt <- if (length(vars)) paste(sprintf("%s = %s", vars, .survey_blank(vapply(vars, function(cl) df[[cl]][i], character(1)), .survey_missing_default)), collapse = " \u00b7 ") else ""
    shiny::div(class = "svprev",
      shiny::p(class = "jq-sub", sprintf(.t("Vorschau: Dokument \u201e%s\u201c"), paste0(input$survey_prefix %||% "", "_", idv))),
      shiny::tags$pre(substr(d$body, 1, 1200)),
      if (nzchar(vtxt)) shiny::p(class = "jq-sub", shiny::strong(.t("Variablen: ")), vtxt))
  })

  shiny::observeEvent(input$survey_go, {
    s <- rv$survey
    if (is.null(s) || !is.null(s$error)) { shiny::showNotification(.t("Bitte zuerst eine Datei w\u00e4hlen."), type = "warning"); return() }
    res <- tryCatch(
      shiny::withProgress(message = .t("Fragebogen wird importiert"), value = 0.3,
        qda_import_survey(s$path, sheet = s$sheet %||% 1, text = input$survey_text, vars = input$survey_vars %||% character(),
                          id = if (nzchar(input$survey_id %||% "")) input$survey_id else NA,
                          code_questions = isTRUE(input$survey_code),
                          prefix = { p <- trimws(input$survey_prefix %||% ""); if (nzchar(p)) p else NULL },
                          name = s$name, pseudonyms = rv$pseudo)),   # R/app_server_pseudonyms.R
      error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    if (is.null(res)) return()
    shiny::removeModal(); rv$survey <- NULL; bump()
    shiny::showNotification(sprintf(.t("%d Dokument(e) aus dem Fragebogen importiert, %d \u00fcbersprungen (ohne Antwort oder schon vorhanden)."),
                                    nrow(res), attr(res, "skipped") %||% 0L), type = "message")
  })
}
