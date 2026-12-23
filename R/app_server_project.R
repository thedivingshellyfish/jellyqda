# jellyqda :: app_server_project.R -- part of the Shiny server of qda_app()
#
# Server part project: header (stats, save, backup, export), undo / redo,
# layout reset and closing the app.
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# header: stats, save, backup, export
#' @noRd
.srv_header <- function(input, output, session, rv, shared) {
  bump <- shared$bump

  # header: stats + backup + export ---------------------------------------------
  output$stats_line <- shiny::renderText({
    rv$tick
    overall <- qda_stats()$overall
    sprintf(.t("%d Quellen - %d Codes - %d Codings - %.1f %% codiert"),
            overall$n_sources, overall$n_codes, overall$n_codings, overall$pct_coded)
  })
  output$saved_line <- shiny::renderText({
    rv$tick
    sprintf(.t("Alles gespeichert \u00b7 %s"), rv$last_saved %||% "-")
  })
  # Save (button or Ctrl+S): checkpoint the database + restore point
  shiny::observeEvent(input$save_btn, {
    tryCatch(DBI::dbGetQuery(qda_con(), "PRAGMA wal_checkpoint(TRUNCATE)"), error = function(e) NULL)
    problem <- NULL
    backup_file <- tryCatch(qda_backup(quiet = TRUE), error = function(e) { problem <<- conditionMessage(e); NULL })
    bump()
    if (is.null(problem)) {
      shiny::showNotification(paste(.t("Gespeichert \u00b7 Sicherungspunkt:"), basename(backup_file)), type = "message")
    } else {
      shiny::showNotification(sprintf(.t("Gespeichert, aber ohne Sicherungspunkt: %s"), problem),
                              type = "warning", duration = NULL)
    }
  })
}

# undo / redo
#' @noRd
.srv_undo_redo <- function(input, output, session, rv, shared) {
  bump <- shared$bump

  # Undo / redo ------------------------------------------------------------------
  # Buttons in the top bar or Ctrl+Z / Ctrl+Y (js/06-shortcuts.js).
  shiny::observeEvent(input$undo_btn, {
    result <- tryCatch(qda_undo(), error = function(e) {
      shiny::showNotification(paste(.t("R\u00fcckg\u00e4ngig nicht m\u00f6glich:"), conditionMessage(e)),
                              type = "warning")
      NULL
    })
    if (!is.null(result)) {
      if (result$undone == "nothing") {
        shiny::showNotification(.t("Nichts mehr r\u00fcckg\u00e4ngig zu machen."), type = "message")
      } else {
        rv$sel <- NULL; rv$clicked <- NULL; rv$caret <- NULL
        bump()
        shiny::showNotification(paste(.t("R\u00fcckg\u00e4ngig:"), result$detail), type = "message")
      }
    }
  })
  shiny::observeEvent(input$redo_btn, {
    result <- tryCatch(qda_redo(), error = function(e) {
      shiny::showNotification(paste(.t("Wiederholen nicht m\u00f6glich:"), conditionMessage(e)),
                              type = "warning")
      NULL
    })
    if (!is.null(result)) {
      if (result$redone == "nothing") {
        shiny::showNotification(.t("Nichts zu wiederholen."), type = "message")
      } else {
        rv$sel <- NULL; rv$clicked <- NULL; rv$caret <- NULL
        bump()
        shiny::showNotification(paste(.t("Wiederholt:"), result$detail), type = "message")
      }
    }
  })
  # after every change: set tooltips + enabled/disabled state of both buttons
  shiny::observe({
    rv$tick
    history <- qda_history()
    session$sendCustomMessage("jellyqdaHistory", list(undo = history$undo, redo = history$redo))
  })
  # click on a segment badge -> select the whole segment (action bar appears).
  # js/03-document-clicks.js sends input$seg_click only for a real click on the "Seg N"
  # badge, not after a mouse selection in the text.
  shiny::observeEvent(input$seg_click, {
    shiny::req(rv$src)
    segments <- .segments_for(rv$src)
    segment_number <- as.integer(input$seg_click)
    if (segment_number < 1 || segment_number > nrow(segments)) return()
    rv$caret <- NULL   # the click on the badge also sets a cursor -> discard it
    rv$sel <- list(start = segments$start[segment_number], end = segments$end[segment_number],
                   text = substring(.resolve_source(rv$src)$frozen_text,
                                    segments$start[segment_number], segments$end[segment_number]))
    bump()
  })
}

# flexible layout
#' @noRd
.srv_layout <- function(input, output, session, rv, shared) {
  # flexible layout -------------------------------------------------------------
  shiny::observeEvent(input$layout_reset, {
    session$sendCustomMessage("jellyqdaReset", 1)
  })
}

# close the app
#' @noRd
.srv_close_app <- function(input, output, session, rv, shared) {
  # close app: save work (backup, then export), then stop ------------------------
  # An error in one step must neither stop the other one nor closing (EN-15):
  # every action is in the project file already. R shows what is missing.
  shiny::observeEvent(input$close_app, {
    try_step <- function(step, action) tryCatch(action(), error = function(e) {
      message(sprintf(.t("Beim Beenden hat nicht geklappt: %s (%s). Das Projekt selbst ist gespeichert."),
                      step, conditionMessage(e)))
      NULL
    })
    backup_file <- try_step("Backup", function() qda_backup(quiet = TRUE))
    export <- try_step("Export", function() qda_export("all"))
    if (!is.null(backup_file) && !is.null(export)) shiny::showNotification(paste(.t("Gespeichert. Export + Backup:"), backup_file), type = "message", duration = 10)
    shiny::stopApp()
  })
}
