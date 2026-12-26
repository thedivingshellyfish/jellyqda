# jellyqda :: app_server_memos.R -- part of the Shiny server of qda_app()
#
# Server part memos: the memo panel (right column) -- memos of all four
# kinds plus comments on codings.
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# memo panel (right column)
#' @noRd
.srv_memos <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc

  # memos (right column) ---------------------------------------------------------
  # Four memo kinds (memos.R) + comments on codings. All actions arrive as
  # data-* clicks from js/13-memo-panel.js and go through the
  # qda_memo_*() functions -> audit trail + undo.
  kind_label <- c(passage = .t("Textstelle"), document = .t("Dokument"), code = "Code",
                  project = .t("Projekt"), comment = .t("Kommentar"))
  kind_icon <- c(passage = "highlighter", document = "file-lines", code = "tag",
                 project = "book", comment = "comment")
  # in: ISO 8601 UTC timestamps; out: local "dd.mm.yyyy hh:mm" ("" if unreadable)
  fmt_date <- function(timestamp) {
    parsed <- tryCatch(as.POSIXct(timestamp, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), error = function(e) NA)
    ifelse(is.na(parsed), "", format(parsed, "%d.%m.%Y %H:%M", tz = ""))
  }

  # all entries of the panel as one table: memos + comments on codings;
  # in: nothing; out: data.frame(key, id, kind, title, text, ref, source_id,
  # code_id, start, updated), one row per memo or comment
  memo_entries <- function() {
    memos <- qda_memos()
    segments_cache <- list()
    # in: document id, character position; out: number of the segment there
    # (NA if none); the segments of each document are read once
    segment_number <- function(source_id, position) {
      cache_key <- as.character(source_id)
      if (is.null(segments_cache[[cache_key]])) segments_cache[[cache_key]] <<- .segments_for(source_id)
      .segment_at(segments_cache[[cache_key]], position)
    }
    ref <- vapply(seq_len(nrow(memos)), function(i) {
      switch(memos$kind[i],
        passage = sprintf(.t("%s \u00b7 Seg %s \u00b7 \u201e%s\u201c"), memos$source[i],
                          segment_number(memos$source_id[i], memos$start[i]), .shorten(memos$passage[i], 60)),
        document = memos$source[i] %||% "",
        code = paste("Code:", memos$code[i]),
        project = .t("Projekt"))
    }, character(1))
    # sprintf, not paste0: paste0("memo_", <empty>) gives "memo_" (one value),
    # sprintf gives character(0) as it should -- otherwise an error without memos
    entries <- data.frame(key = sprintf("memo_%d", memos$id), id = memos$id, kind = memos$kind, title = memos$title,
                          text = memos$text_, ref = ref, source_id = memos$source_id, code_id = memos$code_id,
                          start = memos$start, updated = memos$updated_at, stringsAsFactors = FALSE)
    commented <- qda_codings()
    commented <- commented[nzchar(commented$memo), , drop = FALSE]
    if (nrow(commented) > 0) {
      entries <- rbind(entries, data.frame(
        key = sprintf("cod_%d", commented$id), id = commented$id, kind = "comment", title = "",
        text = commented$memo, ref = sprintf(.t("%s \u00b7 %s \u00b7 \u201e%s\u201c"), commented$source, commented$code, .shorten(commented$text, 60)),
        source_id = commented$source_id, code_id = commented$code_id, start = commented$start, updated = NA_character_,
        stringsAsFactors = FALSE))
    }
    entries
  }

  # toolbar: "+ Passage" etc.; disabled when the reference is missing
  output$memo_toolbar <- shiny::renderUI({
    rv$tick
    # in: memo kind, enabled?, tooltip when disabled; out: the "+ kind" button
    memo_button <- function(kind, enabled, disabled_hint) {
      shiny::tags$button(class = "newmemo", `data-newmemo` = kind,
                         disabled = if (!enabled) "disabled" else NULL,
                         title = if (enabled) sprintf(.t("Neues %s-Memo"), kind_label[[kind]]) else disabled_hint,
                         fontawesome::fa(kind_icon[[kind]]), paste0("+ ", kind_label[[kind]]))
    }
    shiny::div(class = "memotoolbar",
      memo_button("passage", !is.null(rv$sel), .t("Zuerst Text im Dokument markieren")),
      memo_button("document", !is.null(rv$src), .t("Zuerst ein Dokument \u00f6ffnen")),
      memo_button("code", !is.null(rv$sel_code), .t("Zuerst einen Code im Code-System anklicken")),
      memo_button("project", TRUE, ""))
  })
  shiny::observeEvent(input$new_memo, {
    kind <- input$new_memo$kind
    rv$memo_new <- switch(kind,
      passage = if (!is.null(rv$sel)) list(kind = kind, source = rv$src, start = rv$sel$start, end = rv$sel$end),
      document = if (!is.null(rv$src)) list(kind = kind, source = rv$src),
      code = if (!is.null(rv$sel_code)) list(kind = kind, code = rv$sel_code),
      project = list(kind = kind))
    if (!is.null(rv$memo_new)) session$sendCustomMessage("jellyqdaMemoFocus", list(key = "new"))
  })
  shiny::observeEvent(rv$memo_new, { rv$memo_just_saved <- NULL })   # another new memo has begun
  output$memo_new_form <- shiny::renderUI({
    new_memo <- rv$memo_new
    if (is.null(new_memo)) return(NULL)
    ref <- switch(new_memo$kind,
      passage = {
        source <- .resolve_source(new_memo$source)
        sprintf(.t("%s \u00b7 \u201e%s\u201c"), source$name, .shorten(substring(source$frozen_text, new_memo$start, new_memo$end), 90))
      },
      document = .resolve_source(new_memo$source)$name,
      code = paste("Code:", qda_codes()$label[qda_codes()$id == new_memo$code]),
      project = .t("Projekt (ohne Bezug)"))
    shiny::div(class = paste("memocard editing new kind-", new_memo$kind, sep = ""),
      shiny::div(class = "mc-head", shiny::span(class = "mc-kind", fontawesome::fa(kind_icon[[new_memo$kind]]),
                                                sprintf(.t("Neues %s-Memo"), kind_label[[new_memo$kind]]))),
      shiny::div(class = "mc-ref", ref),
      shiny::tags$input(id = "memo_new_title", type = "text", class = "form-control mc-titlein",
                        placeholder = if (new_memo$kind == "code") .t("Titel, z.B. Definition / Kodierregel") else .t("Titel (optional)")),
      shiny::tags$textarea(id = "memo_new_text", class = "form-control", rows = 4,
                           placeholder = .t("Memo-Text ...")),
      shiny::div(class = "mc-btns",
        shiny::tags$button(class = "mini ok", `data-memonew` = "save", fontawesome::fa("check"), .t("Speichern")),
        shiny::tags$button(class = "mini", `data-memonew` = "cancel", .t("Abbrechen"))))
  })
  shiny::observeEvent(input$memo_new_save, priority = 10, {   # before the backup of Ctrl+S
    new_memo <- rv$memo_new
    shiny::req(new_memo)
    memo_text <- input$memo_new_save$text %||% ""
    memo_title <- input$memo_new_save$title %||% ""
    if (!nzchar(trimws(memo_text)) && !nzchar(trimws(memo_title))) {
      shiny::showNotification(.t("Bitte Titel oder Text eingeben."), type = "warning"); return()
    }
    # the code or document may be gone meanwhile (Ctrl+Z): message, no crash (ST-11)
    result <- tryCatch(.add_new_memo(new_memo, memo_text, memo_title),
      error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    # not saved: the form stays open with its text (ST-54)
    if (is.null(result)) { session$sendCustomMessage("jellyqdaMemoNotSaved", list(key = "new")); return() }
    rv$memo_new <- NULL
    rv$memo_just_saved <- result$id   # for .with_saved_memo(): after Ctrl+S (ST-76) and the button (ST-78)
    rv$memo_focus <- paste0("memo_", result$id)
    # Ctrl+S: writing goes on in the memo that is there now (ST-53, js/21-drafts.js)
    if (isTRUE(input$memo_new_save$keep)) {
      memo_row <- qda_memos(); memo_row <- memo_row[memo_row$id == result$id, ]
      session$sendCustomMessage("jellyqdaNewMemoSaved", list(key = rv$memo_focus, text = memo_row$text_, title = memo_row$title))
      rv$edit_entry <- rv$memo_focus
    }
    if (new_memo$kind == "passage") rv$sel_memo <- result$id
    bump()
    session$sendCustomMessage("jellyqdaMemoFocus", list(key = rv$memo_focus))
    shiny::showNotification(paste0(qda_history()$undo, .t(" (Strg+Z macht es r\u00fcckg\u00e4ngig)")), type = "message")
  })
  shiny::observeEvent(input$memo_new_cancel, { rv$memo_new <- NULL; rv$memo_just_saved <- NULL })

  # filter bar with the number per kind
  shiny::observeEvent(input$memo_filter, { rv$memo_filter <- input$memo_filter })
  output$memo_filters <- shiny::renderUI({
    rv$tick
    entries <- memo_entries()
    kinds <- c(all = .t("Alle"), passage = .t("Textstelle"), document = .t("Dokument"), code = "Code",
               project = .t("Projekt"), comment = .t("Kommentare"))
    chips <- vapply(names(kinds), function(kind_key) {
      count <- if (kind_key == "all") nrow(entries) else sum(entries$kind == kind_key)
      sprintf('<button class="memochip%s" data-memofilter="%s">%s <span class="n">%d</span></button>',
              if (identical(rv$memo_filter, kind_key)) " active" else "", kind_key, kinds[[kind_key]], count)
    }, character(1))
    shiny::HTML(paste0('<div class="memochips">', paste(chips, collapse = ""), '</div>'))
  })
  memo_search <- shiny::debounce(shiny::reactive(input$memo_search %||% ""), 300)

  # the memo cards
  output$memos_list <- shiny::renderUI({
    rv$tick
    entries <- memo_entries()
    if (nrow(entries) == 0) {
      return(shiny::tags$div(class = "jq-hint",
        .t("Noch keine Memos. Oben eine Art w\u00e4hlen (+ Textstelle, + Dokument, + Code, + Projekt) "),
        .t("oder Text markieren und in der Aktionsleiste 'Memo speichern'.")))
    }
    # the memo being written stays, whatever the filters say (ST-61)
    in_edit <- function() entries$key %in% rv$edit_entry
    kind_filter <- rv$memo_filter %||% "all"
    if (kind_filter != "all") entries <- entries[entries$kind == kind_filter | in_edit(), , drop = FALSE]
    if (isTRUE(input$memo_only_doc)) {
      entries <- entries[(!is.na(entries$source_id) & !is.null(rv$src) & entries$source_id %in% rv$src) | in_edit(), , drop = FALSE]
    }
    search_text <- trimws(memo_search())
    if (nzchar(search_text)) {
      haystack <- tolower(paste(entries$title, entries$text, entries$ref))
      entries <- entries[grepl(tolower(search_text), haystack, fixed = TRUE) | in_edit(), , drop = FALSE]
    }
    if (nrow(entries) == 0) return(shiny::tags$div(class = "jq-hint", .t("Keine passenden Memos.")))
    # order: most recently changed first; comments/passages of a document in
    # text order when only the open document is shown
    row_order <- if (isTRUE(input$memo_only_doc)) order(entries$start, na.last = TRUE) else
      order(entries$updated, entries$id, decreasing = TRUE, na.last = TRUE)
    entries <- entries[row_order, , drop = FALSE]
    cards <- vapply(seq_len(nrow(entries)), function(i) {
      entry_key <- entries$key[i]; kind <- entries$kind[i]
      focus <- if (identical(rv$memo_focus, entry_key)) " focus" else ""
      header_html <- sprintf('<div class="mc-head"><span class="mc-kind"><i class="fa-solid fa-%s"></i> %s</span><span class="mc-date">%s</span></div>',
                      kind_icon[[kind]], kind_label[[kind]], esc(fmt_date(entries$updated[i])))
      ref <- sprintf(.t('<div class="mc-ref keyrow" role="button" tabindex="0" data-memojump="%s" title="Hinspringen">%s</div>'), entry_key, esc(entries$ref[i]))
      if (identical(rv$edit_entry, entry_key)) {
        title_input <- if (kind == "comment") "" else
          sprintf(.t('<input type="text" class="form-control mc-titlein" id="memo_title_%s" value="%s" placeholder="Titel (optional)">'),
                  entry_key, esc(entries$title[i], attribute = TRUE))
        sprintf(.t('<div class="memocard editing kind-%s%s" data-memokey="%s">%s%s%s
                 <textarea id="memo_edit_%s" class="form-control" rows="4">%s</textarea>
                 <div class="mc-btns"><button class="mini ok" data-savememo="%s"><i class="fa-solid fa-check"></i> Speichern</button>
                 <button class="mini" data-canceledit="1">Abbrechen</button></div></div>'),
                kind, focus, entry_key, header_html, ref, title_input, entry_key, esc(entries$text[i]), entry_key)
      } else {
        delete_button <- if (kind == "comment") {
          sprintf(.t('<button class="mini danger" data-delcomment="%d" title="Kommentar entfernen (das Coding bleibt)"><i class="fa-solid fa-trash"></i> Entfernen</button>'), entries$id[i])
        } else {
          sprintf(.t('<button class="mini danger" data-delmemo="%d" title="Memo l\u00f6schen (Strg+Z macht es r\u00fcckg\u00e4ngig)"><i class="fa-solid fa-trash"></i> L\u00f6schen</button>'), entries$id[i])
        }
        sprintf(.t('<div class="memocard kind-%s%s" data-memokey="%s">%s%s%s<div class="mc-text">%s</div>
                 <div class="mc-btns"><button class="mini" data-editmemo="%s"><i class="fa-solid fa-pen"></i> Bearbeiten</button>%s</div></div>'),
                kind, focus, entry_key, header_html,
                if (nzchar(entries$title[i])) sprintf('<div class="mc-title">%s</div>', esc(entries$title[i])) else "",
                ref, esc(entries$text[i]), entry_key, delete_button)
      }
    }, character(1))
    shiny::HTML(paste(cards, collapse = ""))
  })

  shiny::observeEvent(input$edit_memo_entry, { rv$edit_entry <- input$edit_memo_entry })
  shiny::observeEvent(input$cancel_edit, { rv$edit_entry <- NULL; bump() })
  # Save: js/05-memos.js sends {key, text, title} directly from the fields (not
  # via the delayed Shiny inputs, which might miss the last typed
  # characters). A bare key (older calls/tests) reads the inputs
  # memo_edit_<key> / memo_title_<key>.
  shiny::observeEvent(input$save_memo_entry, {
    save_request <- input$save_memo_entry
    key <- if (is.list(save_request)) save_request$key else save_request
    memo_text <- if (is.list(save_request)) save_request$text else input[[paste0("memo_edit_", key)]]
    memo_title <- if (is.list(save_request)) save_request$title else input[[paste0("memo_title_", key)]]
    if (is.null(memo_text)) return()
    parts <- strsplit(key, "_", fixed = TRUE)[[1]]
    n_before <- qda_history()$n_undo
    succeeded <- tryCatch({
      if (parts[1] == "cod") {
        qda_coding_set_memo(as.integer(parts[2]), memo_text)
      } else {
        qda_memo_update(as.integer(parts[2]), text_ = memo_text, title = memo_title)
      }
      TRUE
    }, error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); FALSE })
    # not saved: the form stays open with its text (ST-54)
    if (!succeeded) { session$sendCustomMessage("jellyqdaMemoNotSaved", list(key = key)); return() }
    rv$edit_entry <- NULL
    rv$memo_focus <- key
    bump()
    # an unchanged memo is not an undo step any more: then no "Ctrl+Z" hint
    # that would name an older action
    if (qda_history()$n_undo > n_before) {
      shiny::showNotification(paste0(qda_history()$undo, .t(" (Strg+Z macht es r\u00fcckg\u00e4ngig)")), type = "message")
    }
  })
  shiny::observeEvent(input$del_memo, {
    succeeded <- tryCatch({ qda_memo_delete(input$del_memo); TRUE },
                          error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); FALSE })
    if (!succeeded) { bump(); return() }
    if (identical(rv$sel_memo, input$del_memo)) rv$sel_memo <- NULL
    bump()
    shiny::showNotification(paste0(qda_history()$undo, .t(" (Strg+Z macht es r\u00fcckg\u00e4ngig)")), type = "message")
  })
  shiny::observeEvent(input$del_comment, {
    .or_message(qda_coding_set_memo(input$del_comment, ""))   # ST-62
    bump()
    shiny::showNotification(.t("Kommentar entfernt (Strg+Z macht es r\u00fcckg\u00e4ngig)."), type = "message")
  })

  # click the reference of a card -> jump there
  shiny::observeEvent(input$memo_jump, {
    key <- input$memo_jump
    parts <- strsplit(key, "_", fixed = TRUE)[[1]]
    id <- as.integer(parts[2])
    rv$memo_focus <- key
    if (parts[1] == "cod") {
      codings <- qda_codings(); row <- codings[codings$id == id, , drop = FALSE]
      if (nrow(row) == 0) return()
      rv$src <- row$source_id; rv$sel <- NULL; rv$clicked <- row$id; rv$caret <- NULL
      bump()
      session$sendCustomMessage("jellyqdaScroll", list(cid = row$id))
      return()
    }
    memo <- qda_memos(); memo <- memo[memo$id == id, , drop = FALSE]
    if (nrow(memo) == 0) return()
    if (memo$kind %in% c("passage", "document")) {
      rv$src <- memo$source_id; rv$sel <- NULL; rv$caret <- NULL
      rv$sel_memo <- if (memo$kind == "passage") memo$id else NULL
      bump()
      if (memo$kind == "passage") session$sendCustomMessage("jellyqdaScroll", list(mid = memo$id))
    } else if (memo$kind == "code") {
      rv$sel_code <- memo$code_id
      bump()
    } else bump()
  })
  # underlined passage clicked in the document -> show the card
  shiny::observeEvent(input$clicked_memo, {
    key <- paste0("memo_", input$clicked_memo)
    rv$sel_memo <- input$clicked_memo
    rv$memo_focus <- key
    rv$memo_filter <- "all"
    bump()
    session$sendCustomMessage("jellyqdaMemoFocus", list(key = key))
  })
  # memo icon in the code tree / in the document list
  shiny::observeEvent(input$code_memo, {
    rv$sel_code <- input$code_memo
    code_memos <- qda_memos(kind = "code", code = input$code_memo)
    rv$memo_filter <- "code"
    rv$memo_focus <- if (nrow(code_memos)) paste0("memo_", code_memos$id[nrow(code_memos)]) else NULL
    bump()
    session$sendCustomMessage("jellyqdaMemoFocus", list(key = rv$memo_focus))
  })
  shiny::observeEvent(input$doc_memo, {
    document_memos <- qda_memos(kind = "document", source = input$doc_memo)
    rv$memo_filter <- "document"
    rv$memo_focus <- if (nrow(document_memos)) paste0("memo_", document_memos$id[nrow(document_memos)]) else NULL
    bump()
    session$sendCustomMessage("jellyqdaMemoFocus", list(key = rv$memo_focus))
  })
}

#' Save the form of a new memo.
#' In: `new_memo` (rv$memo_new: list(kind, source, start, end, code), what is
#' missing for this kind is NULL); text and title. Out: as qda_memo_add().
#' @noRd
.add_new_memo <- function(new_memo, text, title) {
  switch(new_memo$kind,
    passage = qda_memo_add(text, source = new_memo$source, start = new_memo$start, end = new_memo$end, title = title),
    document = qda_memo_add(text, source = new_memo$source, title = title),
    code = qda_memo_add(text, code = new_memo$code, title = title),
    project = qda_memo_add(text, title = title))
}
