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
  # Text typed in the summary grid, a memo or a coding when Save is used
  # (js/21-drafts.js) -> {items: [{key, field, owner, text, base, sent}]}. The priority makes
  # it run before the backup below: the backup holds these texts too.
  saved_here <- list()   # key -> the text this window saved last
  shiny::observeEvent(input$typed_texts, priority = 10, {
    result <- .save_typed_texts(input$typed_texts$items, saved_here)
    for (item in result$saved) saved_here[[item$key]] <<- item$text
    # tell the browser what is saved now, so that these drafts end there
    session$sendCustomMessage("jellyqdaDraftsSaved", result[c("saved", "failed")])
    bump()
    if (length(result$problems)) {
      shiny::showNotification(paste(.t("Nicht gespeichert:"), paste(unique(result$problems), collapse = " ")),
                              type = "error", duration = NULL)
    }
  })
  # Save (button or Ctrl+S): checkpoint the database + backup
  shiny::observeEvent(input$save_btn, {
    tryCatch(DBI::dbGetQuery(qda_con(), "PRAGMA wal_checkpoint(TRUNCATE)"), error = function(e) NULL)
    problem <- NULL
    disk_full <- FALSE   # the project's own disk: "Saved" would be wrong then (ST-101)
    backup_file <- tryCatch(qda_backup(.app_backup_dir(), quiet = TRUE), error = function(e) {
      problem <<- conditionMessage(e); disk_full <<- inherits(e, "jellyqda_disk_full"); NULL
    })
    if (disk_full) return(shiny::showNotification(problem, type = "error", duration = NULL))
    bump()
    if (is.null(problem)) {
      shiny::showNotification(paste(.t("Gespeichert \u00b7 Backup:"), basename(backup_file)), type = "message")
    } else {
      shiny::showNotification(sprintf(.t("Gespeichert, aber ohne Backup: %s"), problem),
                              type = "warning", duration = NULL)
    }
  })
}

#' Save the texts that were typed in the app but not saved with their button.
#' Texts of the same memo or coding are saved together; an error with one of
#' them does not stop the others.
#' In: `typed`, a list of list(key, field, owner, text, base): `field` is the id
#' of the input, `owner` the grid cell ("code_document") or the coding it belongs
#' to, `base` the text in the project when the writing began. If another text is
#' in the project now, the typed one is older: it is shown, not saved (EN-35).
#' `saved_here`: key -> the text this window saved last. A second Ctrl+S while the
#' first one still works comes with the old `base`, but nobody else wrote (ST-55).
#' `sent` (may be missing): the texts the button of the field or Enter has just
#' saved (EN-43).
#' Out: list(saved = list of list(key, sent, text) with the text as it is in
#' the project now, failed = list of keys, problems = error messages with the text).
#' @noRd
.save_typed_texts <- function(typed, saved_here = list()) {
  # what a field belongs to: kind ("sum", "memo", "cod"), ids and part
  target_of <- function(item) {
    if (identical(item$field, "sum_text")) return(c("sum", item$owner, "text"))
    if (item$field %in% c("cb_comment", "cb_para", "cb_gen")) return(c("cod", item$owner, item$field))
    pieces <- strsplit(item$field, "_", fixed = TRUE)[[1]]        # memo_edit_memo_3, memo_title_memo_3, memo_edit_cod_7
    if (length(pieces) != 4 || pieces[1] != "memo") return(NULL)
    if (pieces[3] == "cod") c("cod", pieces[4], "cb_comment") else c("memo", pieces[4], pieces[2])
  }
  targets <- lapply(typed, target_of)
  typed <- typed[!vapply(targets, is.null, logical(1))]
  targets <- Filter(Negate(is.null), targets)
  # a comment can be open in two places (memo panel, coding bar): then both are
  # saved one after the other, and Ctrl+Z brings back the first
  groups <- vapply(seq_along(targets), function(i)
    paste(targets[[i]][1], targets[[i]][2], startsWith(typed[[i]]$field, "memo_")), character(1))
  # compared before anything is saved: two open places of one comment both stay
  outdated <- vapply(seq_along(typed), function(i) {
    if (is.null(typed[[i]]$base)) return(FALSE)
    now <- .project_text(targets[[i]])
    if (is.null(now)) return(FALSE)   # gone, saving it says so
    known <- c(typed[[i]]$base, saved_here[[typed[[i]]$key]], typed[[i]]$sent, typed[[i]]$text)
    !any(vapply(known, .same_text, logical(1), b = now))
  }, logical(1))
  saved <- list(); failed <- list(); problems <- character()
  for (item in typed[outdated]) {
    failed <- c(failed, list(item$key))
    problems <- c(problems, sprintf(.t("Im Projekt steht inzwischen ein anderer Text. Dein Entwurf war: \u201e%s\u201c"), item$text))
  }
  typed <- typed[!outdated]; targets <- targets[!outdated]; groups <- groups[!outdated]
  for (group in unique(groups)) {
    items <- typed[groups == group]; parts <- vapply(targets[groups == group], `[`, character(1), 3)
    texts <- stats::setNames(lapply(items, function(item) as.character(item$text)), parts)
    target <- targets[groups == group][[1]]
    done <- tryCatch({
      ids <- as.integer(strsplit(target[2], "_", fixed = TRUE)[[1]])
      if (target[1] == "sum") qda_summary_set(ids[1], ids[2], texts$text)
      if (target[1] == "memo") qda_memo_update(ids[1], text_ = texts[["edit"]], title = texts[["title"]])
      if (target[1] == "cod") {
        texts <- lapply(texts, trimws)
        .save_coding_texts(ids[1], texts$cb_comment, texts$cb_para, texts$cb_gen)
      }
      TRUE
    }, error = function(e) {
      # with the text itself: its field may be gone, then this is the last copy
      problems <<- c(problems, sprintf("%s \u201e%s\u201c", conditionMessage(e), paste(unlist(texts), collapse = " / ")))
      FALSE
    })
    if (!done) failed <- c(failed, lapply(items, function(item) item$key)) else {
      saved <- c(saved, lapply(seq_along(items), function(i)
        list(key = items[[i]]$key, sent = items[[i]]$text, text = texts[[i]])))
    }
  }
  list(saved = saved, failed = failed, problems = problems)
}

#' Texts that are being typed when the page is about to go: save them. Used by
#' "Rescue project" (ST-65; they go into the rescued project), "Reset layout" and
#' EN/DE (ST-69), and the red X (EN-50). The fields of the page are empty afterwards.
#' In: `typed` (input$rescue_texts, js/21-drafts.js): `items` and `mayring` as for
#' .save_typed_texts(), `guide` list(id, def, anchor, rule), `memo` list(text,
#' title), `memo_id` (the memo it was just saved as, may be missing), `loose` texts
#' that belong to nothing yet; `new_memo` (rv$memo_new).
#' `saved_text`: the sentence if something was saved.
#' Out: sentences for the message, with every text that could not be saved.
#' @noRd
.save_rescued_texts <- function(typed, new_memo = NULL,
                                saved_text = .t("Was du gerade geschrieben hast, ist darin gespeichert.")) {
  filled <- function(texts) Filter(function(text) nzchar(trimws(text)), as.character(unlist(texts)))
  saved <- FALSE; problems <- character()
  # one after the other: a comment can be typed in two places, the second is then shown
  for (items in list(typed$items, typed$mayring)) {
    result <- .save_typed_texts(items)
    saved <- saved || length(result$saved) > 0
    problems <- c(problems, result$problems)
  }
  # in: `action`, saves some texts; `texts` for the message if it cannot
  save_or_tell <- function(action, texts) {
    tryCatch({ action; saved <<- TRUE }, error = function(error)
      problems <<- c(problems, sprintf("%s \u201e%s\u201c", conditionMessage(error), paste(filled(texts), collapse = " / "))))
  }
  guide <- typed$guide
  if (!is.null(guide)) {
    save_or_tell(qda_code_guide(as.integer(guide$id), definition = guide$def %||% "", anchor = guide$anchor %||% "",
                                rule = guide$rule %||% ""), guide[c("def", "anchor", "rule")])
  }
  loose <- filled(typed$loose)
  if (length(filled(typed$memo))) {
    if (is.null(new_memo) && !is.null(typed$memo_id)) {
      save_or_tell(qda_memo_update(typed$memo_id, text_ = typed$memo$text, title = typed$memo$title), typed$memo)
    } else if (is.null(new_memo)) loose <- c(filled(typed$memo), loose)
    else save_or_tell(.add_new_memo(new_memo, typed$memo$text, typed$memo$title), typed$memo)
  }
  c(if (saved) saved_text,
    if (length(problems) || length(loose))
      paste(c(.t("Nicht gespeichert:"), unique(problems), if (length(loose)) sprintf("\u201e%s\u201c", loose)), collapse = " "))
}

#' A new memo was just saved (Ctrl+S or the button) and its form is still on the page:
#' what stands in it belongs to this memo (ST-76, ST-78).
#' In: `typed` (input$rescue_texts), `rv`. Out: `typed`, with `memo_id` if that is so.
#' @noRd
.with_saved_memo <- function(typed, rv) {
  if (is.null(rv$memo_new)) typed$memo_id <- rv$memo_just_saved
  typed
}

#' The app is about to load the page again ("Rescue project", "Reset layout", other
#' language): all fields and `rv` are empty then. Save what is being typed (ST-65),
#' and keep the message about it and the active list of pseudonyms for the next
#' page. Without the list the next import would freeze the real names (ST-69). It
#' stays in memory, never in the project or the browser. Two windows can load again at
#' the same time: each keeps its own under the ticket of its page (ST-77).
#' In: `typed` (input$rescue_texts, with `ticket`), `rv`, `before` and `after` (more
#' sentences for the message; with `before`, the texts went into a rescued project).
#' Out: invisible NULL.
#' @noRd
.keep_for_reload <- function(typed, rv, before = NULL, after = NULL) {
  # the second click of a double click: everything is kept already, a new memo
  # would be saved twice (EN-48)
  if (isTRUE(shiny::isolate(rv$reloading))) return(invisible(NULL))
  rv$reloading <- TRUE
  saved_text <- if (is.null(before)) .t("Was du gerade geschrieben hast, ist gespeichert.")
                else .t("Was du gerade geschrieben hast, ist darin gespeichert.")
  note <- c(before, .save_rescued_texts(.with_saved_memo(typed, rv), rv$memo_new, saved_text), after,
            if (!is.null(before) && length(rv$pseudo)) sprintf(.t("Pseudonymisierung aktiv: %d Name(n)."), length(rv$pseudo)))
  kept <- list(rescue_note = if (length(note)) paste(note, collapse = " "),
               kept_pseudonyms = if (length(rv$pseudo)) list(key_list = rv$pseudo, lines = rv$pseudo_lines))
  if (.is_ticket(typed$ticket)) {
    .jellyqda_env$kept_pages[[typed$ticket]] <- kept
  } else {   # a browser that keeps nothing: the next page takes it
    .jellyqda_env$rescue_note <- kept$rescue_note
    .jellyqda_env$kept_pseudonyms <- kept$kept_pseudonyms
  }
  invisible(NULL)
}

#' What .keep_for_reload() has kept for this page. It is handed out once.
#' In: `ticket` (input$page_ticket, js/21-drafts.js), NULL or "" if the page has none.
#' Out: list(rescue_note, kept_pseudonyms), either can be NULL.
#' @noRd
.take_kept <- function(ticket) {
  if (.is_ticket(ticket)) {
    kept <- .jellyqda_env$kept_pages[[ticket]]
    .jellyqda_env$kept_pages[[ticket]] <- NULL
    return(kept)
  }
  kept <- list(rescue_note = .jellyqda_env$rescue_note, kept_pseudonyms = .jellyqda_env$kept_pseudonyms)
  .jellyqda_env$rescue_note <- NULL; .jellyqda_env$kept_pseudonyms <- NULL
  kept
}

#' A ticket is one text that is not empty (it comes from the browser).
#' @noRd
.is_ticket <- function(ticket) is.character(ticket) && length(ticket) == 1 && !is.na(ticket) && nzchar(ticket)

#' The text a draft belongs to, as it is in the project now.
#' In: `target`, c(kind, ids, part) from .save_typed_texts(). Out: a text, "" if
#' none is written yet, NULL if its memo, coding, code or document is gone.
#' @noRd
.project_text <- function(target) {
  ids <- as.integer(strsplit(target[2], "_", fixed = TRUE)[[1]])
  text <- if (target[1] == "sum") {
    if (!ids[1] %in% qda_codes()$id || !ids[2] %in% qda_sources()$id) return(NULL)
    qda_summaries(ids[1], ids[2])$text_
  } else if (target[1] == "memo") {
    memos <- qda_memos()
    if (!ids[1] %in% memos$id) return(NULL)
    memos[[if (target[3] == "title") "title" else "text_"]][memos$id == ids[1]]
  } else {
    codings <- qda_codings()
    if (!ids[1] %in% codings$id) return(NULL)
    column <- c(cb_comment = "memo", cb_para = "paraphrase", cb_gen = "generalization")[[target[3]]]
    codings[[column]][codings$id == ids[1]]
  }
  if (length(text) && !is.na(text[1])) text[1] else ""
}

#' The same text, apart from line breaks and spaces at the edges, which a field
#' in the browser changes by itself?
#' @noRd
.same_text <- function(a, b) {
  plain <- function(text) trimws(gsub("[\r\n]+", " ", as.character(text)))
  identical(plain(a), plain(b))
}

#' Comment, paraphrase and generalisation of a coding: save what has changed.
#' In: `id` of the coding; the three texts, `NULL` = leave as it is.
#' Out: TRUE if something changed.
#' @noRd
.save_coding_texts <- function(id, comment = NULL, paraphrase = NULL, generalization = NULL) {
  row <- qda_codings(); row <- row[row$id == id, , drop = FALSE]
  if (nrow(row) == 0) stop(sprintf(.t("Coding #%d gibt es nicht mehr."), id), call. = FALSE)
  new_comment <- comment %||% row$memo
  new_paraphrase <- paraphrase %||% row$paraphrase
  new_generalization <- generalization %||% row$generalization
  # one click on "Save" is one undo step, also if both parts have changed (F-28)
  if (!identical(new_comment, row$memo) &&
      !identical(c(new_paraphrase, new_generalization), c(row$paraphrase, row$generalization))) {
    before <- .snapshot_rows("codings", row$id)
    .in_one_step({
      DBI::dbExecute(qda_con(), "UPDATE codings SET memo = ?, paraphrase = ?, generalization = ? WHERE id = ?",
                     params = list(new_comment, new_paraphrase, new_generalization, row$id))
      log_event("coding_update", list(coding_id = row$id, memo = new_comment, old_memo = row$memo, summary = TRUE),
                changes = list(.change_record("codings", before, .snapshot_rows("codings", row$id))),
                desc = sprintf(.t("Kommentar und Mayring-Felder von Coding #%d ge\u00e4ndert"), row$id))
    })
    return(TRUE)
  }
  changed <- FALSE
  if (!identical(comment %||% row$memo, row$memo)) {
    qda_coding_set_memo(id, comment); changed <- TRUE
  }
  if (!identical(paraphrase %||% row$paraphrase, row$paraphrase) ||
      !identical(generalization %||% row$generalization, row$generalization)) {
    qda_coding_set_summary(id, paraphrase = paraphrase, generalization = generalization); changed <- TRUE
  }
  changed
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
  # Both load the page again. What is being typed comes as input$rescue_texts
  # just before (js/21-drafts.js).
  shiny::observeEvent(input$layout_reset, {
    .keep_for_reload(input$rescue_texts, rv)
    session$sendCustomMessage("jellyqdaReset", 1)
  })
  # the EN/DE button (js/17-language.js)
  shiny::observeEvent(input$switch_lang, {
    lang <- .valid_lang(input$switch_lang)
    if (is.null(lang)) return()
    .jq_i18n$lang <- lang   # the message is shown on the next page
    .keep_for_reload(input$rescue_texts, rv)
    session$sendCustomMessage("jellyqdaLanguage", lang)
  })
}

# close the app
#' @noRd
.srv_close_app <- function(input, output, session, rv, shared) {
  # close app: save work (backup, then export), then stop ------------------------
  # An error in one step must neither stop the other one nor closing (EN-15):
  # every action is in the project file already. R shows what is missing.
  # What is being typed is saved first (input$rescue_texts, js/21-drafts.js). A
  # text that cannot be saved is shown and the app stays open; the next click
  # closes it all the same (EN-50).
  shown <- NULL
  shiny::observeEvent(input$close_app, {
    # nothing here may keep the app from closing, not even a file that cannot be read
    memo_ids <- function() tryCatch(qda_memos()$id, error = function(e) integer())
    ids_before <- memo_ids()
    unsaved <- tryCatch(.save_rescued_texts(.with_saved_memo(input$rescue_texts, rv), rv$memo_new, saved_text = NULL),
                        error = function(e) conditionMessage(e))
    if (length(unsaved) && !identical(unsaved, shown)) {
      shown <<- unsaved
      new_id <- setdiff(memo_ids(), ids_before)
      if (length(new_id)) { rv$memo_new <- NULL; rv$memo_just_saved <- new_id[1] }   # its form is done
      shiny::showNotification(paste(unsaved, .t("Zum Beenden noch einmal auf das rote X klicken.")),
                              type = "warning", duration = NULL)
      shared$bump()
      return()
    }
    try_step <- function(step, action) tryCatch(action(), error = function(e) {
      message(sprintf(.t("Beim Beenden hat nicht geklappt: %s (%s). Das Projekt selbst ist gespeichert."),
                      step, conditionMessage(e)))
      NULL
    })
    backup_file <- try_step("Backup", function() qda_backup(.app_backup_dir(), quiet = TRUE))
    export <- try_step("Export", function() qda_export("all", .export_dir()))
    if (!is.null(backup_file) && !is.null(export)) shiny::showNotification(paste(.t("Gespeichert. Export + Backup:"), backup_file), type = "message", duration = 10)
    shiny::stopApp()
  })
}
