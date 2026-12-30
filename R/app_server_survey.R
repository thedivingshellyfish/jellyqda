# jellyqda :: app_server_survey.R -- part of the Shiny server of qda_app()
#
# Server part survey import: the button "Umfrage importieren" in the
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
  bump <- shared$bump
  rv$survey <- NULL      # list(path, name, df, roles) of the chosen file

  shiny::observeEvent(input$survey_btn, {
    rv$survey <- NULL
    shiny::showModal(shiny::modalDialog(
      title = .t("Umfrage importieren"), size = "l", easyClose = FALSE,
      shiny::p(class = "jq-sub", .t("Offene Antworten aus einer Online-Umfrage (SoSci Survey, LimeSurvey, Qualtrics, Google Forms \u2026), gespeichert als CSV oder Excel: Jede befragte Person wird ein Dokument, jede offene Antwort ein Segment, ausgew\u00e4hlte Spalten werden Variablen.")),
      shiny::fileInput("survey_file", NULL, accept = c(".csv", ".tsv", ".xlsx", ".xls"),
                       buttonLabel = .t("Datei w\u00e4hlen\u2026"), placeholder = .t("keine Datei gew\u00e4hlt")),
      shiny::uiOutput("survey_setup"),
      footer = shiny::tagList(shiny::modalButton(.t("Abbrechen")),
                              shiny::actionButton("survey_go", .t("Importieren"), class = "btn-primary"))))
  })

  # read the file (again, when another Excel sheet is chosen); in: path, upload
  # name, sheet number; out: list(path, name, df, roles, sheets, sheet), or
  # list(error, ...) when the file cannot be read
  read_file <- function(path, name, sheet = 1) {
    tryCatch({
      sheets <- if (tolower(tools::file_ext(name)) %in% c("xlsx", "xls") && requireNamespace("readxl", quietly = TRUE))
        readxl::excel_sheets(path) else character()
      survey_table <- .read_survey(path, sheet = sheet, name = name)
      list(path = path, name = name, df = survey_table, roles = .survey_roles(survey_table),
           sheets = sheets, sheet = sheet)
    }, error = function(e) list(error = conditionMessage(e), path = path, name = name, sheet = sheet,
                                sheets = rv$survey$sheets %||% character()))
  }
  shiny::observeEvent(input$survey_file, {
    upload <- input$survey_file
    rv$survey <- read_file(upload$datapath[1], upload$name[1])
  })
  shiny::observeEvent(input$survey_sheet, {
    survey <- rv$survey
    if (is.null(survey) || identical(input$survey_sheet, survey$sheets[survey$sheet] %||% survey$sheet)) return()
    rv$survey <- read_file(survey$path, survey$name, match(input$survey_sheet, survey$sheets))
  }, ignoreInit = TRUE)

  output$survey_setup <- shiny::renderUI({
    survey <- rv$survey
    if (is.null(survey)) return(NULL)
    sheet_ui <- if (length(survey$sheets) > 1)
      shiny::selectInput("survey_sheet", .t("Tabellenblatt"), survey$sheets, selected = survey$sheets[survey$sheet], selectize = FALSE)
    if (!is.null(survey$error)) return(shiny::tagList(sheet_ui, shiny::div(class = "jq-hint ic-error", survey$error)))
    roles <- survey$roles; columns <- roles$column
    # in: column names; out: one-line labels of at most 70 characters
    short_label <- function(column) {
      label <- gsub("\\s+", " ", column)
      ifelse(nchar(label) > 70, paste0(substr(label, 1, 69), "\u2026"), label)
    }
    choices <- stats::setNames(columns, short_label(columns))
    shiny::tagList(
      sheet_ui,
      shiny::p(shiny::strong(sprintf(.t("%d Personen, %d Spalten."), nrow(survey$df), length(columns))), " ",
               .t("Die Rollen der Spalten sind vorgeschlagen \u2013 bitte pr\u00fcfen.")),
      shiny::selectInput("survey_id", .t("ID der Person"), selectize = FALSE,
                         c(stats::setNames("", .t("(Zeilennummer)")), choices),
                         selected = columns[roles$role == "id"][1] %||% ""),
      shiny::selectizeInput("survey_text", .t("Offene Fragen (werden Text)"), choices, multiple = TRUE,
                            selected = columns[roles$role == "text"], width = "100%"),
      shiny::selectizeInput("survey_vars", .t("Variablen (z. B. Alter, Studiengang)"), choices, multiple = TRUE,
                            selected = columns[roles$role == "variable"], width = "100%"),
      shiny::checkboxInput("survey_code", .t("Antworten nach Frage vorcodieren (ein Code je Frage)"), TRUE),
      shiny::textInput("survey_prefix", .t("Dokumentnamen beginnen mit"), sub("\\.[A-Za-z0-9]+$", "", survey$name)),
      shiny::uiOutput("survey_known"),
      shiny::uiOutput("survey_preview"))
  })

  # before the import, because it cannot be undone: people who are in the project
  # already from another file, e.g. an older export of the same survey (F-18)
  output$survey_known <- shiny::renderUI({
    survey <- rv$survey
    if (is.null(survey) || !is.null(survey$error)) return(NULL)
    has_id_column <- nzchar(input$survey_id %||% "")
    ids <- if (has_id_column) survey$df[[input$survey_id]] else sprintf("%03d", seq_len(nrow(survey$df)))
    replace_names <- function(texts, in_file_name = FALSE) {
      if (length(rv$pseudo) && length(texts)) .pseudo_apply(texts, rv$pseudo, in_file_name)$text else texts
    }
    known <- .survey_known_people(ids, replace_names(ids, in_file_name = TRUE),
                                  digest::digest(survey$path, algo = "sha256", file = TRUE),
                                  if (!has_id_column) unique(c(input$survey_text, replace_names(input$survey_text))) else NULL)
    if (!any(known)) return(NULL)
    shiny::div(class = "jq-note warn", role = "status",
      shiny::p(sprintf(.t("%d von %d Personen haben eine ID, die es im Projekt schon aus einer anderen Umfrage-Datei gibt. Ist das ein neuerer Export derselben Umfrage, w\u00fcrden sie doppelt angelegt. Ein Import l\u00e4sst sich nicht r\u00fcckg\u00e4ngig machen."),
                       sum(known), length(known))),
      if (has_id_column) {
        shiny::checkboxInput("survey_skip_known", .t("Diese Personen \u00fcberspringen (nur neue importieren)"), FALSE,
                             width = "100%")
      } else {
        shiny::p(.t("Zum \u00dcberspringen bitte oben eine ID-Spalte w\u00e4hlen. Gez\u00e4hlt sind hier nur gleiche Zeilennummern."))
      })
  })

  output$survey_preview <- shiny::renderUI({
    survey <- rv$survey
    if (is.null(survey) || !is.null(survey$error)) return(NULL)
    text <- input$survey_text
    if (!length(text)) return(shiny::div(class = "jq-hint", .t("Mindestens eine offene Frage w\u00e4hlen.")))
    survey_table <- survey$df
    for (row in seq_len(nrow(survey_table))) {             # first respondent with an answer
      answers <- .survey_answers(survey_table, text, row)  # "no answer" values (-9, k. A.) left out
      if (any(nzchar(answers))) break
    }
    doc <- .survey_doc(text[nzchar(answers)], answers[nzchar(answers)])
    person_id <- if (nzchar(input$survey_id %||% "")) survey_table[[input$survey_id]][row] else sprintf("%03d", row)
    vars <- input$survey_vars
    vars_text <- if (length(vars))
      paste(sprintf("%s = %s", vars,
                    .survey_blank(vapply(vars, function(column) survey_table[[column]][row], character(1)),
                                  .survey_missing_default)),
            collapse = " \u00b7 ")
    else ""
    shiny::div(class = "svprev",
      shiny::p(class = "jq-sub", sprintf(.t("Vorschau: Dokument \u201e%s\u201c"), paste0(input$survey_prefix %||% "", "_", person_id))),
      shiny::tags$pre(substr(doc$body, 1, 1200)),
      if (nzchar(vars_text)) shiny::p(class = "jq-sub", shiny::strong(.t("Variablen: ")), vars_text))
  })

  shiny::observeEvent(input$survey_go, {
    survey <- rv$survey
    if (is.null(survey) || !is.null(survey$error)) { shiny::showNotification(.t("Bitte zuerst eine Datei w\u00e4hlen."), type = "warning"); return() }
    show_no_original <- function(warning) {   # the original could not be copied (ST-104)
      shiny::showNotification(conditionMessage(warning), type = "warning", duration = NULL)
      invokeRestart("muffleWarning")
    }
    result <- tryCatch(withCallingHandlers(
      shiny::withProgress(message = .t("Umfrage wird importiert"), value = 0.3,
        qda_import_survey(survey$path, sheet = survey$sheet %||% 1, text = input$survey_text,
                          vars = input$survey_vars %||% character(),
                          id = if (nzchar(input$survey_id %||% "")) input$survey_id else NA,
                          code_questions = isTRUE(input$survey_code),
                          prefix = {
                            prefix_text <- trimws(input$survey_prefix %||% "")
                            if (nzchar(prefix_text)) prefix_text else NULL
                          },
                          skip_known_ids = isTRUE(input$survey_skip_known) && nzchar(input$survey_id %||% ""),
                          name = survey$name, pseudonyms = rv$pseudo)),   # R/app_server_pseudonyms.R
      jellyqda_no_original = show_no_original),
      error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    if (is.null(result)) return()
    shiny::removeModal(); rv$survey <- NULL; bump()
    shiny::showNotification(sprintf(.t("%d Dokument(e) aus der Umfrage importiert, %d \u00fcbersprungen (ohne Antwort oder schon vorhanden)."),
                                    nrow(result), attr(result, "skipped") %||% 0L), type = "message")
    if (!is.null(rv$pseudo) && attr(result, "known") > 0) {
      shiny::showNotification(.not_pseudonymised_text(attr(result, "known")), type = "warning", duration = NULL)
    }
    if (attr(result, "repeated") > 0) {
      shiny::showNotification(.survey_repeated_text(attr(result, "repeated")), type = "warning", duration = NULL)
    }
    if (attr(result, "again") > 0) {
      shiny::showNotification(.survey_again_text(attr(result, "again")), type = "warning", duration = NULL)
    }
  })
}
