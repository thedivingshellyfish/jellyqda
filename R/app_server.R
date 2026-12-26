# jellyqda :: app_server.R -- the Shiny server of qda_app()
#
# .jellyqda_server() holds the reactive state of a session (rv) and the
# helpers several parts share, then registers the parts. Each part lives in
# its own file, grouped by topic:
#
#   R/app_server_documents.R  -- document tree, search, variables, segments
#   R/app_server_coding.R     -- document browser, coding bar, clicked coding
#   R/app_server_codes.R      -- code system, coded passages, re-parenting
#   R/app_server_memos.R      -- memo panel
#   R/app_server_project.R    -- header, undo / redo, layout, closing the app
#   R/app_server_analysis.R   -- analysis window
#   R/app_server_intercoder.R -- tab "Intercoder" in the analysis window
#   R/app_server_query.R      -- tab "Abfrage" (code query), analysis window
#   R/app_server_visuals.R    -- window "Grafiken" (co-occurrence, network ...)
#   R/app_server_report.R     -- dialog "Bericht" (overview or complete)
#   R/app_server_survey.R     -- dialog "Fragebogen importieren" (CSV / Excel)
#   R/app_server_cases.R      -- dialog "Faelle" (create and fill cases)
#   R/app_server_merge.R      -- dialog "Projekt zusammenfuehren"
#   R/app_server_pseudonyms.R -- dialog "Pseudonymisieren" (key list for import)
#   R/app_server_tables.R     -- code matrix and summary grid
#
# The parts are registered in a fixed order (the calls at the end of
# .jellyqda_server()), so observers are always created in the same order;
# the code matrix, summary grid, layout and closing parts come last. A new
# part goes into this list and into those calls (audit B-10).

# --- server -------------------------------------------------------------------
#' The Shiny server: state of the session, shared helpers, all parts.
#' @param input,output,session as given by Shiny
#' @noRd
.jellyqda_server <- function(input, output, session) {
  # a page of another website must not reach the project (OS-9)
  if (.from_other_site(session)) {
    session$close()
    return(invisible(NULL))
  }
  # language of this session (same rule as the page: ?lang=xx, else current)
  query_lang <- .lang_from_query(shiny::isolate(session$clientData$url_search))
  if (!is.null(query_lang)) .jq_i18n$lang <- query_lang
  # Reactive state of the session:
  #   src       -- id of the open document
  #   sel       -- current text selection list(start, end, text), 1-based,
  #                from js/02-text-selection.js (input$selection) or the
  #                segment badge
  #   clicked   -- id of the clicked coding (blue bar)
  #   sel_code  -- code selected in the code tree
  #   sel_memo  -- passage memo highlighted in the text
  #   memo_filter / memo_new / memo_focus -- state of the memo panel
  #   tick      -- counter; every change to the database calls bump(), and
  #                all outputs that read rv$tick re-render
  rv <- shiny::reactiveValues(src = NULL, sel = NULL, clicked = NULL, sel_code = NULL,
                              edit_entry = NULL, sum_cell = NULL, sel_memo = NULL, tick = 0,
                              search = NULL, var_filter = "",
                              memo_filter = "all", memo_new = NULL, memo_focus = NULL)
  bump <- function() {
    # the project file is gone: drawing again would read it, and an error in an
    # observer ends the session. Explain it now and stop the action (ST-54)
    if (.project_gone()) {
      show_gone()
      shiny::req(FALSE)
    }
    .drop_stale_refs(rv)
    rv$tick <- shiny::isolate(rv$tick) + 1
    rv$last_saved <- format(Sys.time(), "%H:%M:%S")
  }
  rv$last_saved <- format(Sys.time(), "%H:%M:%S")
  esc <- .html_escape

  # notification with an "Undo" link (js/15-code-tree.js then clicks #undo_btn)
  notify_undo <- function(message_text, type = "message") {
    shiny::showNotification(message_text, type = type, duration = 7,
      action = shiny::tags$a(href = "#", `data-undonow` = "1", .t("R\u00fcckg\u00e4ngig")))
  }
  # most recently assigned codes (row "Recent" in the coding bar)
  rv$recent <- integer()

  # definition + coding rule (coding guideline), else the newest code memo
  code_defs <- function(codes) {
    code_memos <- qda_memos(kind = "code")
    vapply(seq_len(nrow(codes)), function(code_row) {
      definition <- trimws(codes$description[code_row] %||% "")
      rule <- trimws(if (is.null(codes$coding_rule) || is.na(codes$coding_rule[code_row])) ""
                     else codes$coding_rule[code_row])
      if (!nzchar(definition)) {
        memos_of_code <- code_memos[!is.na(code_memos$code_id) & code_memos$code_id == codes$id[code_row], ,
                                    drop = FALSE]
        definition <- if (nrow(memos_of_code)) trimws(memos_of_code$text_[nrow(memos_of_code)]) else ""
      }
      paste0(definition, if (nzchar(rule)) paste0(if (nzchar(definition)) " \u00b7 " else "", .t("Regel: "), rule) else "")
    }, character(1))
  }
  # Anzahl Codings je Code inkl. aller Subcodes
  code_agg <- function(codes) {
    vapply(codes$id, function(code_id) sum(codes$n_codings[codes$id %in% .code_descendants(codes, code_id)]),
           numeric(1))
  }

  # Report: dialog (overview / complete), progress bar, own browser tab --
  # see R/app_server_report.R

  # Store the marked text with a code (coding bar, code tree, search).
  # Exactly rv$sel$start..end is stored -- so rv$sel must not be overwritten
  # by the segment click before (see BUGFIX in js/03-document-clicks.js).
  assign_sel <- function(code_id) {
    selection <- rv$sel
    text_length <- nchar(.or_message(.resolve_source(rv$src))$frozen_text, type = "chars")
    memo <- trimws(shiny::isolate(input$memo_field) %||% "")
    result <- .or_message(suppressMessages(qda_code(rv$src, as.integer(code_id), start = selection$start,
                                                    end = min(selection$end, text_length), memo = memo)))
    rv$recent <- utils::head(unique(c(as.integer(code_id), rv$recent)), 3)
    rv$sel <- NULL
    bump()
    path <- gsub(" / ", " \u203a ", qda_codes()$path[qda_codes()$id == code_id], fixed = TRUE)
    if (isTRUE(attr(result, "existing")) && nzchar(memo)) {
      # F-3 (audit 11 Dec 2026, app side of A-9): the existing coding stays as
      # it is, so the typed memo was not saved. It must not vanish with the
      # popover: open the existing coding in the clicked bar with the memo in
      # its comment field (after an existing comment), "Save" keeps it.
      rv$cb_prefill <- list(id = result$id[1], memo = memo)
      rv$clicked <- result$id[1]
      shiny::showNotification(sprintf(.t("Diese Stelle hat den Code schon: %s. Das Memo ist noch nicht gespeichert: unten als Kommentar zum Coding speichern."), path),
                              type = "warning", duration = 10)
    } else if (isTRUE(attr(result, "existing"))) {   # nothing stored, so nothing to undo
      shiny::showNotification(sprintf(.t("Diese Stelle hat den Code schon: %s"), path), type = "message")
    } else {
      notify_undo(sprintf(.t("Codiert: %s"), path))
    }
    invisible(result)
  }

  # helpers shared by the server parts (R/app_server_*.R)
  shared <- list(bump = bump, esc = esc, notify_undo = notify_undo,
                 code_defs = code_defs, code_agg = code_agg, assign_sel = assign_sel,
                 # what the page before this one has left (R/app_server_project.R)
                 kept = .take_kept(shiny::isolate(input$page_ticket)))

  # stress test ST-20 / audit F-6: the project file was deleted, moved or
  # replaced by another file while open. Every 2 s check that it is still
  # the same file; if not, a dialog that cannot be
  # closed explains it and offers to rescue the project into a new file
  # (qda_rescue(): the open connection still holds everything).
  gone_shown <- shiny::reactiveVal(FALSE)
  show_gone <- function() {   # once, until the project is rescued
    if (shiny::isolate(gone_shown())) return()
    gone_shown(TRUE)
    shiny::showModal(shiny::modalDialog(
      title = .t("Projektdatei verschwunden oder ersetzt"), easyClose = FALSE,
      shiny::p(sprintf(.t("Die Datei %s wurde gel\u00f6scht, verschoben oder durch eine andere Datei ersetzt, w\u00e4hrend jellyqda sie offen hatte (z. B. vom Dateimanager oder einer Cloud-Synchronisation, die eine neuere Fassung ablegt). Ab jetzt wird nichts mehr gespeichert."),
                       basename(.jellyqda_env$path %||% ""))),
      shiny::p(.t("jellyqda kann das offene Projekt aber noch vollst\u00e4ndig lesen. \u201eProjekt retten\u201c schreibt es in eine neue Datei neben der alten und arbeitet dort weiter. Eine Datei, die es ersetzt hat, bleibt, wie sie ist.")),
      shiny::uiOutput("rescue_msg"),
      footer = shiny::actionButton("rescue_btn", .t("Projekt retten"), class = "btn-primary")))
  }
  # stress test ST-22: after a rescue the page reloads; the note with the
  # new path (.keep_for_reload()) is kept in memory and shown here, after the reload,
  # until it is closed
  if (!is.null(note <- shared$kept$rescue_note)) {
    shiny::showNotification(note, type = "message", duration = NULL)
  }
  # damaged details of documents or cases (utils.R), said once per page
  if (length(damaged <- .damaged_details())) {
    shiny::showNotification(.damaged_text(damaged), type = "warning", duration = NULL)
  }
  backup_problem_shown <- shiny::reactiveVal(FALSE)
  shiny::observe({
    shiny::invalidateLater(2000)
    # a failed automatic backup (backup.R), once
    if (!shiny::isolate(backup_problem_shown()) && !is.null(.jellyqda_env$backup_problem)) {
      backup_problem_shown(TRUE)
      shiny::showNotification(.jellyqda_env$backup_problem, type = "warning", duration = NULL)
    }
    if (.project_gone()) show_gone()
  })
  shiny::observeEvent(input$rescue_btn, {
    warnings <- character()   # originals that could not be copied (EN-6)
    result <- withCallingHandlers(
      # another window has rescued it, or the file is back: no second copy (ST-71, EN-46)
      tryCatch(if (.project_gone()) suppressMessages(qda_rescue(.default_rescue_path())) else project_path(), error = function(e) e),
      warning = function(w) { warnings <<- c(warnings, conditionMessage(w)); invokeRestart("muffleWarning") })
    if (inherits(result, "error")) {
      output$rescue_msg <- shiny::renderUI(shiny::p(class = "text-danger", conditionMessage(result)))
    } else {
      gone_shown(FALSE)
      shiny::removeModal()
      # the reload empties all fields: what was typed goes into the rescued project (ST-65)
      .keep_for_reload(input$rescue_texts, rv, before = sprintf(.t("Projekt gerettet: %s"), result), after = warnings)
      session$reload()
    }
  })

  # server parts, in this order
  .srv_document_tree(input, output, session, rv, shared)
  .srv_document_browser(input, output, session, rv, shared)
  .srv_coding_details(input, output, session, rv, shared)
  .srv_code_system(input, output, session, rv, shared)
  .srv_retrieved_segments(input, output, session, rv, shared)
  .srv_search(input, output, session, rv, shared)
  .srv_variables(input, output, session, rv, shared)
  .srv_code_reparent(input, output, session, rv, shared)
  .srv_memos(input, output, session, rv, shared)
  .srv_header(input, output, session, rv, shared)
  .srv_undo_redo(input, output, session, rv, shared)
  .srv_segments(input, output, session, rv, shared)
  .srv_analysis(input, output, session, rv, shared)
  .srv_intercoder(input, output, session, rv, shared)
  .srv_visuals(input, output, session, rv, shared)
  .srv_report(input, output, session, rv, shared)
  .srv_query(input, output, session, rv, shared)
  .srv_survey(input, output, session, rv, shared)
  .srv_cases(input, output, session, rv, shared)
  .srv_merge(input, output, session, rv, shared)
  .srv_pseudonyms(input, output, session, rv, shared)
  .srv_code_matrix(input, output, session, rv, shared)
  .srv_summary_grid(input, output, session, rv, shared)
  .srv_layout(input, output, session, rv, shared)
  .srv_close_app(input, output, session, rv, shared)
}

#' After every action (bump()): forget what the app still points at but is
#' gone from the project -- deleted, or removed by Ctrl+Z. Otherwise the next
#' click on "Save" etc. works on an id that no longer exists, and an error
#' inside an observer ends the whole Shiny session (stress test ST-11).
#' Never fails itself.
#' @param rv the reactive state of the session
#' @return invisible NULL (changes `rv` in place)
#' @noRd
.drop_stale_refs <- function(rv) {
  exists_in <- function(table, id) {
    id <- suppressWarnings(as.integer(id))
    length(id) == 1 && !is.na(id) &&
      nrow(DBI::dbGetQuery(qda_con(), sprintf("SELECT 1 FROM %s WHERE id = ?", table), params = list(id))) > 0
  }
  tryCatch(shiny::isolate({
    if (!is.null(rv$src) && !exists_in("sources", rv$src)) {
      rv$src <- NULL; rv$sel <- NULL; rv$caret <- NULL; rv$clicked <- NULL
    }
    if (!is.null(rv$clicked) && !exists_in("codings", rv$clicked)) rv$clicked <- NULL
    if (!is.null(rv$sel_code) && !exists_in("codes", rv$sel_code)) rv$sel_code <- NULL
    if (!is.null(rv$sel_memo) && !exists_in("memos", rv$sel_memo)) rv$sel_memo <- NULL
    if (!is.null(rv$case_sel) && !exists_in("cases", rv$case_sel)) rv$case_sel <- NULL
    summary_cell <- rv$sum_cell
    if (!is.null(summary_cell) && !(exists_in("codes", summary_cell$code) && exists_in("sources", summary_cell$source)))
      rv$sum_cell <- NULL
    new_memo <- rv$memo_new
    if (!is.null(new_memo) && ((!is.null(new_memo$code) && !exists_in("codes", new_memo$code)) ||
                         (!is.null(new_memo$source) && !exists_in("sources", new_memo$source)))) rv$memo_new <- NULL
    edit_entry <- rv$edit_entry
    if (!is.null(edit_entry)) {
      parts <- strsplit(as.character(edit_entry), "_", fixed = TRUE)[[1]]
      if (length(parts) == 2 && !exists_in(if (parts[1] == "cod") "codings" else "memos", parts[2]))
        rv$edit_entry <- NULL
    }
  }), error = function(e) NULL)
  invisible()
}

#' Run an action of the app that writes to the project. If it cannot (another
#' program writes, the file was moved, the disk is full), show the message and stop
#' the observer: an error in an observer would end the whole session (ST-54).
#' In: `expr`, e.g. a call of qda_code(). Out: its value.
#' @noRd
.or_message <- function(expr) {
  tryCatch(expr, error = function(error) {
    shiny::showNotification(conditionMessage(error), type = "error", duration = NULL)
    shiny::req(FALSE)
  })
}
