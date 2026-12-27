# jellyqda :: app_server_documents.R -- part of the Shiny server of qda_app()
#
# Server part documents: document tree + import, full-text search,
# variables (case attributes) and editing segments.
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# document tree (left top) + import
#' @noRd
.srv_document_tree <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc

  # document tree (left top) ---------------------------------------------------
  output$doc_tree <- shiny::renderUI({
    rv$tick
    sources <- qda_sources()
    if (nrow(sources) == 0) return(shiny::tags$div(class = "jq-hint", .t("Noch keine Dokumente importiert.")))
    per_source <- qda_stats()$per_source
    with_memo <- unique(qda_memos(kind = "document")$source_id)
    rows <- vapply(seq_len(nrow(sources)), function(i) {
      row_class <- if (!is.null(rv$src) && rv$src == sources$id[i]) "docrow sel" else "docrow"
      pct_coded <- if (sources$id[i] %in% per_source$id) per_source$pct_coded[match(sources$id[i], per_source$id)]
                   else 0
      memo_icon <- if (sources$id[i] %in% with_memo) {
        sprintf(.t('<span class="memoicon" data-docmemo="%d" title="Dokument-Memo anzeigen"><i class="fa-solid fa-note-sticky"></i></span>'),
                sources$id[i])
      } else ""
      sprintf(.t('<div class="%s" data-src="%d"><i class="fa-solid fa-file-lines"></i>
               <span class="keyrow" role="button" tabindex="0"%s>%s</span>%s<span class="fmt">%s - %d Seg.</span>
               <span class="pbar" title="%.1f %% codiert"><span style="width:%.1f%%"></span></span></div>'),
              row_class, sources$id[i], if (row_class == "docrow sel") ' aria-current="true"' else "", esc(sources$name[i]), memo_icon, esc(sources$format[i]), sources$segments[i],
              pct_coded, pct_coded)
    }, character(1))
    shiny::HTML(paste(rows, collapse = ""))
  })
  shiny::observeEvent(input$open_source, {
    rv$src <- input$open_source; rv$sel <- NULL; rv$clicked <- NULL; rv$caret <- NULL
  })
  shiny::observeEvent(input$import_btn, {
    shiny::req(input$import_files)
    # original upload names (datapath is only a temp name like 0.pdf)
    # rv$pseudo: active key list from the pseudonymisation dialog (R/app_server_pseudonyms.R)
    no_original <- FALSE   # an original could not be copied (ST-100)
    show_no_original <- function(warning) {
      no_original <<- TRUE
      shiny::showNotification(conditionMessage(warning), type = "warning", duration = NULL)
      invokeRestart("muffleWarning")
    }
    result <- tryCatch(suppressMessages(withCallingHandlers(
                         qda_import(input$import_files$datapath, names = input$import_files$name,
                                    segments = input$import_segrule %||% "blankline", pseudonyms = rv$pseudo),
                         jellyqda_no_original = show_no_original)),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    if (is.null(result)) return()
    bump()
    skipped <- sum(is.na(result$id))   # already in the project
    if (skipped > 0) {
      shiny::showNotification(
        if (is.null(rv$pseudo)) sprintf(.t("%d Dokument(e) schon im Projekt: \u00fcbersprungen."), skipped)
        else .not_pseudonymised_text(skipped), type = "warning", duration = if (is.null(rv$pseudo)) 5 else NULL)
    }
    if (skipped == nrow(result) || no_original) return()   # else "original in originals/" would be wrong
    shiny::showNotification(if (is.null(rv$pseudo)) .t("Importiert (Text eingefroren, Original in originals/).")
                            else .t("Pseudonymisiert importiert (Text eingefroren; keine Originale gespeichert)."), type = "message")
  })
}

# project-wide full-text search
#' @noRd
.srv_search <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc; notify_undo <- shared$notify_undo

  # project-wide full-text search ----------------------------------------------
  shiny::observeEvent(input$search_btn, {
    query_text <- input$search_q
    if (is.null(query_text) || !nzchar(trimws(query_text))) return()
    query_text <- trimws(query_text)
    # .find_all() (R/analysis.R) also finds the places for "Codieren" below:
    # what is announced here is exactly what will be coded
    source_ids <- qda_sources()$id
    positions <- lapply(.frozen_texts(source_ids), .find_all, pattern = query_text)
    n_hits <- vapply(positions, nrow, integer(1))
    starts <- unlist(lapply(positions, function(places) places[, 1]))
    rv$search <- data.frame(src = rep(source_ids, n_hits), pos = as.integer(starts))
    rv$search_sources <- source_ids
    rv$search_q <- query_text
    bump()
    shiny::showNotification(sprintf(.t("Suche '%s': %d Treffer"), query_text, sum(n_hits)), type = "message")
  })
  output$search_results <- shiny::renderUI({
    rv$tick
    hits <- rv$search
    if (is.null(hits)) return(NULL)
    if (nrow(hits) == 0) return(shiny::tags$div(class = "jq-hint", .t("Keine Treffer.")))
    # long lists make the page slow: show the first ones, but name the total
    shown <- utils::head(hits, 200L)
    sources <- qda_sources()
    shown$name <- sources$name[match(shown$src, sources$id)]
    shown$snippet <- .passages(shown$src, pmax(1L, shown$pos - 40L), shown$pos + nchar(rv$search_q) + 40L)
    rows <- sprintf(.t('<div class="segrow" data-gotopos data-src="%d" data-pos="%d" title="Im Dokument-Browser springen">
               <span class="snippet keyrow" role="button" tabindex="0"><b>%s</b> (Pos %d): ...%s...</span></div>'),
                    shown$src, shown$pos, esc(shown$name), shown$pos, esc(shown$snippet))
    # code all hits at once (qda_autocode, one undo step)
    code_tree <- .code_tree(qda_codes())
    code_options <- paste(sprintf('<option value="%d">%s%s</option>', code_tree$id, strrep("\u00a0\u00a0", code_tree$depth - 1L),
                          esc(code_tree$label)), collapse = "")
    autocode_bar <- if (nrow(code_tree) == 0) "" else sprintf(paste0(
      .t('<div class="autocode"><span>Alle %d Treffer von \u201e%s\u201c codieren mit</span>'),
      '<select id="autocode_code" class="form-select form-select-sm" aria-label="Code">%s</select>',
      .t('<select id="autocode_scope" class="form-select form-select-sm" aria-label="Umfang">'),
      .t('<option value="match">nur Treffer</option><option value="segment">ganzes Segment</option></select>'),
      .t('<button class="btn btn-sm btn-primary" data-autocode="1">Codieren</button></div>')),
      nrow(hits), esc(rv$search_q %||% ""), code_options)
    shown_of <- if (nrow(hits) > nrow(shown)) {
      sprintf(.t('<div class="jq-hint">%d von %d Treffern angezeigt.</div>'),
              nrow(shown), nrow(hits))
    } else ""
    heading <- .t('<div class="memogroup">Treffer (Klick = springen)</div>')
    shiny::HTML(paste0(autocode_bar, shown_of, heading, paste(rows, collapse = "")))
  })
  shiny::observeEvent(input$autocode, {
    query_text <- rv$search_q
    shiny::req(query_text)
    result <- tryCatch(qda_autocode(query_text, as.integer(input$autocode$code),
                                    scope = input$autocode$scope %||% "match",
                                    source = rv$search_sources,   # none imported since the search
                                    ignore_case = TRUE, whole_word = FALSE),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (is.null(result)) return()
    bump()
    if (nrow(result) == 0) {
      shiny::showNotification(.t("Nichts Neues zu codieren (alle Stellen haben diesen Code schon)."), type = "message")
    } else {
      notify_undo(sprintf(.t("%d Stellen automatisch codiert."), nrow(result)))
    }
  })
  shiny::observeEvent(input$goto_pos, {
    rv$src <- input$goto_pos$src
    rv$sel <- NULL; rv$clicked <- NULL; rv$caret <- NULL
    bump()
    .scroll_when_drawn(session, pos = input$goto_pos$pos)
  })
}

#' The choices of the filter "Nur Dokumente mit Variable". The value of each
#' choice is the pair as JSON, because "=" may also be part of a name or value.
#' In: `source_vars` (from .all_source_vars()). Out: named character vector,
#' label "name=value" -> JSON array of name and value.
#' @noRd
.var_filter_choices <- function(source_vars) {
  names <- unlist(lapply(source_vars, names), use.names = FALSE)
  values <- unlist(source_vars, use.names = FALSE)
  if (length(names) == 0) return(character())
  as_json <- function(name, value) as.character(jsonlite::toJSON(c(name, value)))
  pairs <- unlist(Map(as_json, names, values), use.names = FALSE)
  labels <- paste0(names, "=", values)
  first <- !duplicated(pairs)
  choices <- stats::setNames(pairs[first], labels[first])
  choices[order(names(choices))]
}

# document variables (case attributes)
#' @noRd
.srv_variables <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc

  # variables (case attributes) per document ------------------------------------
  shiny::observe({
    rv$tick
    sources <- qda_sources()
    shiny::updateSelectInput(session, "var_doc",
                             choices = stats::setNames(as.character(sources$id), sources$name),
                             selected = if (nrow(sources) && !is.null(rv$src)) as.character(rv$src) else NULL)
    # variable filter options across all sources
    source_vars <- .all_source_vars()       # one query for all documents (utils.R)
    shiny::updateSelectInput(session, "var_filter",
                             choices = c(stats::setNames("", .t("(alle)")), .var_filter_choices(source_vars)),
                             selected = rv$var_filter %||% "")
  })
  shiny::observeEvent(input$var_filter, { rv$var_filter <- input$var_filter %||% "" })
  shiny::observeEvent(input$var_add_btn, {
    shiny::req(input$var_doc, input$var_key)
    if (!nzchar(trimws(input$var_key))) return()
    .or_message(qda_source_set_var(as.integer(input$var_doc), trimws(input$var_key), input$var_val %||% ""))
    shiny::updateTextInput(session, "var_key", value = "")
    shiny::updateTextInput(session, "var_val", value = "")
    bump()
    shiny::showNotification(.t("Variable gesetzt."), type = "message")
  })
  shiny::observeEvent(input$del_var, {
    # "<source id>|<variable name>": only the first "|" separates, the name
    # may contain more of them
    source_id <- as.integer(sub("\\|.*$", "", input$del_var))
    .or_message(qda_source_del_var(source_id, sub("^[^|]*\\|", "", input$del_var)))
    bump()
  })
  output$var_list <- shiny::renderUI({
    rv$tick
    # empty selection ("") gives NA -> then the open document
    source_id <- suppressWarnings(as.integer(input$var_doc %||% NA))
    if (length(source_id) != 1 || is.na(source_id)) source_id <- rv$src
    if (is.null(source_id)) return(NULL)
    vars <- qda_source_vars(source_id)
    if (length(vars) == 0) return(shiny::tags$div(class = "jq-hint", .t("Keine Variablen.")))
    rows <- vapply(seq_along(vars), function(i) {
      sprintf(.t('<div class="segrow"><span class="snippet"><b>%s</b> = %s</span>
               <button class="mini" data-delvar="1" data-varsrc="%d" data-varkey="%s"><i class="fa-solid fa-trash"></i> L\u00f6schen</button></div>'),
              esc(names(vars)[i]), esc(vars[i]), source_id, esc(names(vars)[i]))
    }, character(1))
    shiny::HTML(paste(rows, collapse = ""))
  })
  # JS: del-var button carries data-varsrc/data-varkey -> single input
  output$doc_vars <- shiny::renderUI({
    rv$tick
    if (is.null(rv$src)) return(NULL)
    vars <- qda_source_vars(rv$src)
    if (length(vars) == 0) return(NULL)
    shiny::div(class = "docvars",
      lapply(seq_along(vars), function(i) shiny::span(class = "chip", paste0(names(vars)[i], " = ", vars[i]))))
  })
}

# edit segments
#' @noRd
.srv_segments <- function(input, output, session, rv, shared) {
  bump <- shared$bump

  # Edit segments ----------------------------------------------------------------
  # Click into the text without a selection -> js/02-text-selection.js sends the cursor
  # position (input$caret, 0-based = number of characters before it). Then
  # the segment bar with split / merge appears.
  shiny::observeEvent(input$caret, {
    rv$caret <- input$caret$pos
    rv$caret_src <- rv$src      # the position is only valid in this document
  })
  # segment containing the cursor (also directly after the last character)
  # in: nothing (reads rv$src, rv$caret, rv$caret_src); out: list(i = number of
  # the segment, n = number of segments, start, end), or NULL without a document
  # or without a cursor in this document (after a jump to another one)
  caret_segment <- function() {
    if (is.null(rv$src) || is.null(rv$caret) || !identical(rv$caret_src, rv$src)) return(NULL)
    segments <- .segments_for(rv$src)
    caret_pos <- rv$caret + 1L
    segment_index <- which(segments$start <= caret_pos & segments$end + 1L >= caret_pos)
    if (length(segment_index) == 0) return(NULL)
    list(i = segment_index[1], n = nrow(segments),
         start = segments$start[segment_index[1]], end = segments$end[segment_index[1]])
  }
  output$segbar <- shiny::renderUI({
    rv$tick
    if (!is.null(rv$sel)) return(NULL)        # with a selection: action bar
    caret_seg <- caret_segment()
    if (is.null(caret_seg)) return(NULL)
    # in: action name, label, tooltip, enabled; out: a button that sends the
    # action to input$seg_action (js/02-text-selection.js)
    segment_button <- function(action, label, title, enabled = TRUE) {
      shiny::tags$button(class = "mini segact", `data-segact` = action, title = title,
                         disabled = if (!enabled) "disabled" else NULL, label)
    }
    shiny::div(class = "segbar",
      shiny::span(class = "seginfo", sprintf(.t("Segment %d von %d (Zeichen %d-%d)"),
                                             caret_seg$i, caret_seg$n, caret_seg$start, caret_seg$end)),
      segment_button("split", .t("Hier teilen"), .t("Neues Segment ab der Cursorposition beginnen")),
      segment_button("prev", .t("\u2191 Mit vorherigem zusammenf\u00fchren"),
                  .t("Dieses Segment an das vorherige anh\u00e4ngen"), caret_seg$i > 1),
      segment_button("next", .t("\u2193 Mit n\u00e4chstem zusammenf\u00fchren"),
                  .t("Das n\u00e4chste Segment an dieses anh\u00e4ngen"), caret_seg$i < caret_seg$n),
      shiny::tags$button(class = "mini segclose", `data-segact` = "close", title = .t("Schlie\u00dfen"), "\u00d7")
    )
  })
  # action from the segment bar or the action bar ("As segment")
  shiny::observeEvent(input$seg_action, {
    shiny::req(rv$src)
    action <- input$seg_action$act
    if (identical(action, "close")) { rv$caret <- NULL; return() }
    caret_seg <- caret_segment()
    n_before <- qda_history()$n_undo
    succeeded <- tryCatch({
      if (action %in% c("split", "prev", "next") && is.null(caret_seg)) {
        stop(.t("An der Cursorposition liegt kein Segment."), call. = FALSE)
      }
      if (action == "define" && is.null(rv$sel)) stop(.t("Bitte zuerst Text markieren."), call. = FALSE)
      switch(action,
        split  = qda_segment_split(rv$src, at = rv$caret + 1L),
        prev   = qda_segment_merge(rv$src, caret_seg$i - 1L),
        "next" = qda_segment_merge(rv$src, caret_seg$i),
        define = qda_segment_define(rv$src, rv$sel$start, rv$sel$end),
        stop(.t("Unbekannte Segment-Aktion."), call. = FALSE))
      TRUE
    }, error = function(e) {
      shiny::showNotification(conditionMessage(e), type = "warning"); FALSE
    })
    if (isTRUE(succeeded)) {
      rv$caret <- NULL; rv$sel <- NULL
      bump()
      if (qda_history()$n_undo > n_before) {   # no hint after a no-op (ST-17)
        shiny::showNotification(paste0(qda_history()$undo, .t("  (Strg+Z macht es r\u00fcckg\u00e4ngig)")),
                                type = "message")
      }
    }
  })
  # re-segment the whole document by a rule (documents panel)
  shiny::observeEvent(input$seg_apply, {
    if (is.null(rv$src)) {
      shiny::showNotification(.t("Bitte zuerst ein Dokument \u00f6ffnen."), type = "warning")
      return()
    }
    n_before <- qda_history()$n_undo
    .or_message(qda_segments_set(rv$src, input$seg_rule %||% "speaker"))
    rv$caret <- NULL; rv$sel <- NULL
    bump()
    if (qda_history()$n_undo > n_before) {   # same rule again: no step, no hint (ST-17)
      shiny::showNotification(paste0(qda_history()$undo, .t("  (Strg+Z macht es r\u00fcckg\u00e4ngig)")),
                              type = "message")
    }
  })
}
