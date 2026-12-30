# jellyqda :: app_server_cases.R -- part of the Shiny server of qda_app()
#
# Server part cases: the button "F\u00e4lle \u2026" in the documents panel opens a
# dialog to create cases, fill them (open document, marked passage, all
# turns of each speaker, one case per value of a document variable), set
# case variables, rename and delete. Everything goes through the functions
# of R/cases*.R, so every step can be undone with Ctrl+Z. The code matrix
# compares cases (R/app_server_tables.R).
#
# Clicks on "\u00d7" in the lists use Shiny.setInputValue() directly
# (case_unassign, case_var_del), no extra browser code needed.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

# cases dialog
#' @noRd
.srv_cases <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc; notify_undo <- shared$notify_undo
  rv$case_sel <- NULL          # id of the case shown in the dialog
  # in: an action (lazy expression), the message shown with "Undo" and the text
  # fields it has used: they are empty afterwards, any other typed text stays
  # (js/21-drafts.js, F-26);
  # out: invisible TRUE if the action ran without error, else FALSE (shown)
  run_action <- function(expr, done_message = NULL, fields = character()) {
    n_before <- qda_history()$n_undo
    succeeded <- tryCatch({ force(expr); TRUE },
                          error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); FALSE })
    if (succeeded && length(fields)) session$sendCustomMessage("jellyqdaCaseSaved", as.list(fields))
    # "Undo" only if the action made a step: after a no-op (same value again,
    # ST-16) the link would undo an older action
    if (succeeded) { bump(); if (!is.null(done_message) && qda_history()$n_undo > n_before) notify_undo(done_message) }
    invisible(succeeded)
  }

  shiny::observeEvent(input$cases_btn, {
    shiny::showModal(shiny::modalDialog(
      title = .t("F\u00e4lle"), size = "l", easyClose = TRUE,
      shiny::p(class = "jq-sub", .t("Ein Fall ist das, was du vergleichen willst \u2013 eine Person, ein Team, eine Organisation. Er kann aus mehreren Dokumenten bestehen (eine Person, zwei Interviews) oder aus Textstellen (eine Person in einem Gruppeninterview). Die Code-Matrix vergleicht dann F\u00e4lle und Fallvariablen.")),
      shiny::uiOutput("cases_body"),
      footer = shiny::modalButton(.t("Schlie\u00dfen"))))
  })

  output$cases_body <- shiny::renderUI({
    rv$tick
    cases <- qda_cases()
    vars <- sort(unique(unlist(lapply(.all_source_vars(), names))))
    if (!is.null(rv$case_sel) && !rv$case_sel %in% cases$id) rv$case_sel <- NULL
    selected_case <- rv$case_sel %||% (if (nrow(cases)) cases$id[1] else NULL)
    has_doc <- !is.null(rv$src)
    # a label for screen readers; people who see the field know it from its place
    hidden_label <- function(text) shiny::span(class = "visually-hidden", text)
    new_row <- shiny::div(class = "csrow",
      shiny::textInput("case_new", hidden_label(.t("Name des neuen Falls")), placeholder = .t("Name des neuen Falls (z. B. Person A)")),
      shiny::checkboxInput("case_new_doc", .t("mit dem offenen Dokument"), has_doc),
      shiny::actionButton("case_add_btn", .t("Fall anlegen"), icon = .jq_ico("plus"), class = "btn-sm btn-primary"))
    build_row <- shiny::div(class = "csrow",
      shiny::actionButton("case_speakers_btn", .t("Ein Fall je Sprecher*in (offenes Dokument)"), icon = .jq_ico("users"),
                          class = "btn-sm btn-outline-secondary",
                          title = .t("F\u00fcr Gruppeninterviews: alle Beitr\u00e4ge einer Person werden ein Fall (Segmente nach Sprecherwechsel)")),
      if (length(vars)) shiny::tagList(
        shiny::selectInput("case_var_key", hidden_label(.t("Dokument-Variable")), vars, selectize = FALSE),
        shiny::actionButton("case_fromvar_btn", .t("Ein Fall je Wert"), icon = .jq_ico("layer-group"), class = "btn-sm btn-outline-secondary",
                            title = .t("F\u00fcr mehrere Dokumente je Fall: Dokumente mit demselben Wert werden ein Fall")))
      else shiny::span(class = "jq-sub", .t("Tipp: Mit einer Dokument-Variable (z. B. Person = P07) wird aus mehreren Interviews ein Fall.")))
    if (nrow(cases) == 0) {
      return(shiny::tagList(new_row, build_row, shiny::div(class = "jq-hint", .t("Noch keine F\u00e4lle."))))
    }
    case_row <- cases[cases$id == selected_case, ]
    members <- qda_case_members(selected_case)
    members_ui <- if (nrow(members) == 0) shiny::div(class = "jq-sub", .t("Noch nichts zugeordnet.")) else shiny::HTML(paste0(
      '<ul class="cslist">', paste(sprintf('<li><b>%s</b> %s <button class="mini" title="%s" onclick="Shiny.setInputValue(\'case_unassign\', %d, {priority: \'event\'})">\u00d7</button></li>',
        esc(members$source), ifelse(is.na(members$start), .t("(ganzes Dokument)"), paste0("\u00b7 \u201e", esc(.shorten(members$text, 90, squish = TRUE)), "\u201c")),
        .t("Aus dem Fall nehmen"), members$id), collapse = ""), "</ul>"))
    case_vars <- qda_case_vars(selected_case)
    # js_text(): a name as a JavaScript string inside onclick="..."
    js_text <- function(names) {
      strings <- vapply(names, function(name) as.character(jsonlite::toJSON(name, auto_unbox = TRUE)), character(1))
      esc(unname(strings), attribute = TRUE)
    }
    case_vars_ui <- if (length(case_vars)) shiny::HTML(paste0('<ul class="cslist">', paste(sprintf('<li>%s = <b>%s</b> <button class="mini" onclick="Shiny.setInputValue(\'case_var_del\', %s, {priority: \'event\'})">\u00d7</button></li>',
        esc(names(case_vars)), esc(case_vars), js_text(names(case_vars))), collapse = ""), "</ul>")) else NULL
    selection <- rv$sel
    overview <- paste0('<table class="antable"><thead><tr><th>', .t("Fall"), "</th><th>", .t("Dokumente"), "</th><th>", .t("Stellen"), "</th><th>",
      .t("Variablen"), "</th></tr></thead><tbody>", paste(vapply(seq_len(nrow(cases)), function(i) {
        vars_of_case <- qda_case_vars(cases$id[i])
        sprintf("<tr><td>%s</td><td>%d</td><td>%d</td><td>%s</td></tr>", esc(cases$name[i]), cases$documents[i], cases$passages[i],
                esc(paste(names(vars_of_case), vars_of_case, sep = " = ", collapse = " \u00b7 ")))
      }, character(1)), collapse = ""), "</tbody></table>")
    shiny::tagList(new_row, build_row, shiny::hr(),
      shiny::div(class = "csgrid",
        shiny::div(
          shiny::selectInput("case_sel", .t("Fall bearbeiten"), stats::setNames(cases$id, cases$name), selected = selected_case, selectize = FALSE),
          shiny::div(class = "csrow",
            shiny::textInput("case_rename", hidden_label(.t("Neuer Name des Falls")), value = case_row$name),
            shiny::actionButton("case_rename_btn", .t("Umbenennen"), class = "btn-sm btn-outline-secondary"),
            shiny::actionButton("case_delete_btn", .t("Fall l\u00f6schen"), icon = .jq_ico("trash"), class = "btn-sm btn-outline-danger")),
          shiny::h6(.t("Geh\u00f6rt zum Fall")), members_ui,
          shiny::div(class = "csrow",
            shiny::actionButton("case_assign_doc", .t("Offenes Dokument zuordnen"), icon = .jq_ico("file-lines"),
                                class = "btn-sm btn-outline-primary", disabled = if (!has_doc) "disabled"),
            shiny::actionButton("case_assign_sel", .t("Markierte Stelle zuordnen"), icon = .jq_ico("highlighter"),
                                class = "btn-sm btn-outline-primary",
                                disabled = if (is.null(selection) || !has_doc) "disabled")),
          if (!is.null(selection) && has_doc) shiny::p(class = "jq-sub", sprintf(.t("Markiert: \u201e%s\u201c"), .shorten(selection$text %||% "", 70, squish = TRUE)))),
        shiny::div(
          shiny::h6(.t("Fallvariablen")), case_vars_ui,
          shiny::div(class = "csrow",
            shiny::textInput("case_var_k", NULL, placeholder = .t("Variable (z.B. Alter)")),
            shiny::textInput("case_var_v", NULL, placeholder = .t("Wert")),
            shiny::actionButton("case_var_set", .t("Setzen"), class = "btn-sm btn-secondary")))),
      shiny::hr(), shiny::h6(.t("Alle F\u00e4lle")), shiny::HTML(overview))
  })

  shiny::observeEvent(input$case_sel, { rv$case_sel <- as.integer(input$case_sel) }, ignoreInit = TRUE)
  # out: id of the case being edited (the first case if none is chosen)
  current_case <- function() rv$case_sel %||% qda_cases()$id[1]

  shiny::observeEvent(input$case_add_btn, {
    case_name <- trimws(input$case_new %||% "")
    if (!nzchar(case_name)) { shiny::showNotification(.t("Bitte einen Namen f\u00fcr den Fall eingeben."), type = "warning"); return() }
    source_ids <- if (isTRUE(input$case_new_doc) && !is.null(rv$src)) rv$src else NULL
    if (run_action(qda_case_add(case_name, sources = source_ids), sprintf(.t("Fall angelegt: %s"), case_name), "case_new")) {
      rv$case_sel <- .resolve_case(case_name)$id
    }
  })
  shiny::observeEvent(input$case_speakers_btn, {
    if (is.null(rv$src)) { shiny::showNotification(.t("Erst ein Dokument \u00f6ffnen."), type = "warning"); return() }
    # paragraphs in no case, as their speaker is not clear (A-22); segments with several speakers (EN-77)
    show <- function(warning) {
      shiny::showNotification(conditionMessage(warning), type = "warning", duration = NULL)
      invokeRestart("muffleWarning")
    }
    run_action(withCallingHandlers(qda_cases_from_speakers(rv$src),
                                   jellyqda_unknown_speaker = show, jellyqda_speakers_within = show),
               .t("F\u00e4lle aus den Sprecher*innen angelegt"))
  })
  shiny::observeEvent(input$case_fromvar_btn, {
    shiny::req(input$case_var_key)
    run_action(qda_cases_from_variable(input$case_var_key), sprintf(.t("Ein Fall je Wert von %s"), input$case_var_key))
  })
  shiny::observeEvent(input$case_rename_btn, run_action(qda_case_update(current_case(), name = input$case_rename), .t("Fall umbenannt"), "case_rename"))
  shiny::observeEvent(input$case_delete_btn, run_action(qda_case_delete(current_case()), .t("Fall gel\u00f6scht")))
  shiny::observeEvent(input$case_assign_doc, { shiny::req(rv$src); run_action(qda_case_assign(current_case(), rv$src), .t("Dokument zugeordnet")) })
  shiny::observeEvent(input$case_assign_sel, {
    shiny::req(rv$src, rv$sel)
    run_action(qda_case_assign(current_case(), rv$src, start = rv$sel$start, end = rv$sel$end), .t("Stelle zugeordnet"))
  })
  shiny::observeEvent(input$case_unassign, run_action(qda_case_unassign(current_case(), member = as.integer(input$case_unassign)), .t("Aus dem Fall genommen")))
  shiny::observeEvent(input$case_var_set, {
    var_name <- trimws(input$case_var_k %||% "")
    if (!nzchar(var_name)) { shiny::showNotification(.t("Bitte einen Variablennamen eingeben."), type = "warning"); return() }
    run_action(qda_case_set_var(current_case(), var_name, input$case_var_v %||% ""), sprintf(.t("Fallvariable gesetzt: %s"), var_name),
               c("case_var_k", "case_var_v"))
  })
  shiny::observeEvent(input$case_var_del, run_action(qda_case_del_var(current_case(), input$case_var_del), .t("Fallvariable gel\u00f6scht")))
}
