# jellyqda :: app_server_codes.R -- part of the Shiny server of qda_app()
#
# Server part codes: the code system tree, coded passages of the
# selected code and re-parenting codes by drag & drop.
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# code system tree (left bottom)
#' @noRd
.srv_code_system <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc; notify_undo <- shared$notify_undo
  code_agg <- shared$code_agg; assign_sel <- shared$assign_sel

  # code system (left bottom) ---------------------------------------------------
  # Click on a code: show its segments -- or, while text is marked, code the
  # marked text with this code.
  shiny::observeEvent(input$sel_code, {
    if (!is.null(rv$sel) && !is.null(rv$src)) {
      assign_sel(input$sel_code)
    } else {
      rv$sel_code <- input$sel_code
      # show the codings: "All Codings" starts collapsed (js/08-display.js)
      session$sendCustomMessage("jellyqdaOpenPanel", "panel-segs")
    }
  })
  # Code tree: top-level code in full colour, subcodes only with a border in
  # the colour of their code, connected by a line ("thread"). Expanding,
  # renaming (double click), "+ Subcode", deleting (with confirmation) and
  # filtering run in the browser (js/15-code-tree.js) and only send the
  # result to the server. The tree does NOT read rv$sel_code, so that a click
  # does not re-render it (the double click would get lost otherwise);
  # js/15-code-tree.js marks the selection.
  output$code_tree <- shiny::renderUI({
    rv$tick
    codes <- qda_codes()
    if (nrow(codes) == 0) {
      return(shiny::HTML(.t('<ul class="ctree" data-ctree="1"></ul><div class="jq-hint ctree-empty">Noch keine Codes. Oben rechts \u201e+ Code\u201c anklicken.</div>')))
    }
    code_tree <- .code_tree(codes)
    codings_with_subcodes <- stats::setNames(code_agg(code_tree), code_tree$id)
    with_memo <- unique(qda_memos(kind = "code")$code_id)
    # in: row number in code_tree; out: HTML of the code's <li>, with its
    # subcodes nested (recursive)
    node_html <- function(code_index) {
      id <- code_tree$id[code_index]; depth <- code_tree$depth[code_index]
      children <- which(!is.na(code_tree$parent_id) & code_tree$parent_id == id)
      memo_icon <- if (id %in% with_memo) {
        sprintf(.t('<span class="memoicon" data-codememo="%d" title="Code-Memo anzeigen"><i class="fa-solid fa-note-sticky"></i></span>'), id)
      } else ""
      color <- if (depth == 1L) {
        sprintf(.t('<label class="colordot" title="Farbe der Code-Familie \u00e4ndern"><input type="color" value="%s" data-codecolor="%d" aria-label="Farbe von %s"></label>'),
                esc(code_tree$color[code_index]), id, esc(code_tree$label[code_index], attribute = TRUE))
      } else ""
      row <- sprintf(paste0(
        '<div class="coderow" draggable="true" data-selcode="%d" data-codeid="%d" data-depth="%d" ',
        .t('data-nsub="%d" data-ncod="%d" data-label="%s" data-path="%s" title="%s \u2013 Klick: codierte Stellen zeigen (mit markiertem Text: codieren), Doppelklick: umbenennen">'),
        .t('<button class="cchev%s" data-codetoggle="%d" title="Ein-/ausklappen" tabindex="-1"><i class="fa-solid fa-chevron-down"></i></button>'),
        '%s<span class="codelabel keyrow" role="button" tabindex="0">%s</span>%s',
        .t('<span class="cacts">%s<button class="mini" data-renamecode="%d" title="Umbenennen (Doppelklick, F2)"><i class="fa-solid fa-pen"></i></button>'),
        .t('<button class="mini" data-guidecode="%d" title="Kodierleitfaden: Definition, Ankerbeispiel, Kodierregel"><i class="fa-solid fa-book-open"></i></button>'),
        .t('<button class="mini" data-mergecode="%d" title="Mit einem anderen Code zusammenf\u00fchren"><i class="fa-solid fa-code-merge"></i></button>'),
        .t('<button class="mini del" data-delcode="%d" title="%s l\u00f6schen (mit R\u00fcckfrage)"><i class="fa-solid fa-trash"></i></button></span>'),
        .t('<span class="fmt" title="eigene Codings">%d</span>%s</div>')),
                     id, id, depth, length(.code_descendants(code_tree, id)) - 1L,
                     as.integer(codings_with_subcodes[[as.character(id)]]),
                     esc(code_tree$label[code_index], attribute = TRUE),
                     esc(gsub(" / ", " \u203a ", code_tree$path[code_index], fixed = TRUE), attribute = TRUE),
                     esc(code_tree$path[code_index], attribute = TRUE),
                     if (length(children)) "" else " none", id,
                     color, esc(code_tree$label[code_index]), memo_icon,
                     if (depth < 3L) sprintf(.t('<button class="mini" data-addsub="%d" title="Subcode unter \u201e%s\u201c anlegen">+ Subcode</button>'),
                                             id, esc(code_tree$label[code_index], attribute = TRUE)) else "",
                     id, id, id, id, if (depth == 1L) "Code" else "Subcode",
                     code_tree$n_codings[code_index],
                     if (length(children)) sprintf(.t('<span class="agg" title="mit allen Subcodes">\u03a3 %d</span>'), as.integer(codings_with_subcodes[[as.character(id)]])) else "")
      sprintf('<li class="cnode lvl%d" data-cnode="%d" style="--c:%s">%s%s</li>',
              min(depth, 3L), id, .code_colors(code_tree$root_color[code_index]), row,
              if (length(children))
                paste0('<ul class="cchildren">', paste(vapply(children, node_html, character(1)), collapse = ""), "</ul>")
              else "")
    }
    shiny::HTML(paste0('<ul class="ctree" data-ctree="1">',
                       paste(vapply(which(code_tree$depth == 1L), node_html, character(1)), collapse = ""), "</ul>",
                       .t('<div class="ctree-topdrop">Hierher ziehen = Code auf oberster Ebene</div>')))
  })
  # new code / subcode (input field in the tree, js/15-code-tree.js) -> {label, parent}
  shiny::observeEvent(input$add_code, {
    code_label <- trimws(input$add_code$label %||% "")
    if (!nzchar(code_label)) return()
    parent_id <- input$add_code$parent
    parent_id <- if (is.null(parent_id) || identical(parent_id, "") || is.na(suppressWarnings(as.integer(parent_id))))
      NULL else as.integer(parent_id)
    result <- tryCatch(qda_code_add(code_label, parent = parent_id), error = function(e) {
      shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(result)) {
      bump()
      notify_undo(sprintf(.t("%s \u201e%s\u201c angelegt."), if (is.null(parent_id)) "Code" else "Subcode", code_label))
    }
  })
  # rename (double click in the tree) -> {id, label}
  shiny::observeEvent(input$rename_code, {
    code_label <- trimws(input$rename_code$label %||% "")
    id <- as.integer(input$rename_code$id)
    if (!nzchar(code_label) || is.na(id)) return()
    old_label <- qda_codes()$label[qda_codes()$id == id]
    if (identical(old_label, code_label)) return()
    result <- tryCatch(qda_code_rename(id, code_label), error = function(e) {
      shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(result)) {
      bump()
      notify_undo(sprintf(.t("Umbenannt: \u201e%s\u201c \u2192 \u201e%s\u201c"), old_label, code_label))
    }
  })
  # coding guideline (book icon on a code): dialog with three fields
  shiny::observeEvent(input$guide_code, {
    id <- as.integer(input$guide_code)
    code_row <- qda_codes(); code_row <- code_row[code_row$id == id, , drop = FALSE]
    if (nrow(code_row) == 0) return()
    # in: textarea id, label, current value, hint, height in rows; out: a labelled textarea
    guide_field <- function(field_id, label, value, hint, rows)
      shiny::div(class = "mb-2",
        shiny::tags$label(`for` = field_id, class = "form-label", shiny::strong(label),
                          shiny::span(class = "jq-sub", hint)),
        shiny::tags$textarea(id = field_id, class = "form-control", rows = rows, value))
    shiny::showModal(shiny::modalDialog(
      title = sprintf(.t("Kodierleitfaden: %s"), gsub(" / ", " \u203a ", code_row$path, fixed = TRUE)),
      guide_field("guide_def", .t("Definition"), code_row$description,
                  .t(" \u2013 was geh\u00f6rt in diese Kategorie?"), 3),
      guide_field("guide_anchor", .t("Ankerbeispiele"), code_row$anchor,
                  .t(" \u2013 typische Textstellen, eine pro Zeile (im Text: Coding anklicken \u2192 \u201eAls Ankerbeispiel\u201c)"), 4),
      guide_field("guide_rule", .t("Kodierregel"), code_row$coding_rule,
                  .t(" \u2013 wie werden Grenzf\u00e4lle entschieden?"), 3),
      easyClose = FALSE,   # Esc or a click beside it dropped the typed text (ST-70)
      footer = shiny::tagList(shiny::modalButton(.t("Abbrechen")),
                              shiny::tags$button(class = "btn btn-primary", `data-guidesave` = id, .t("Speichern")))))
  })
  shiny::observeEvent(input$guide_save, priority = 10, {   # before the backup of Ctrl+S
    guide <- input$guide_save
    n_before <- qda_history()$n_undo
    result <- tryCatch(qda_code_guide(as.integer(guide$id), definition = guide$def %||% "",
                                      anchor = guide$anchor %||% "", rule = guide$rule %||% ""),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (is.null(result)) return()   # not saved: the dialog stays open with its text (ST-54)
    # Ctrl+S: writing goes on (ST-53)
    if (isTRUE(guide$keep)) session$sendCustomMessage("jellyqdaGuideSaved", guide[c("id", "def", "anchor", "rule")])
    else shiny::removeModal()
    # unchanged guideline: no step, so no "Undo" link that would undo an older action (ST-16)
    if (!is.null(result)) {
      bump()
      if (qda_history()$n_undo > n_before)
        notify_undo(sprintf(.t("Kodierleitfaden von \u201e%s\u201c gespeichert."), result$label))
    }
  })
  # merge two codes (selection in the tree, js/16-analysis-tools.js) -> {from, into}
  shiny::observeEvent(input$merge_code, {
    merge_request <- input$merge_code
    codes <- qda_codes()
    from_label <- codes$label[codes$id == as.integer(merge_request$from)]
    into_label <- codes$label[codes$id == as.integer(merge_request$into)]
    result <- tryCatch(qda_code_merge(as.integer(merge_request$from), as.integer(merge_request$into)),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(result)) {
      if (identical(rv$sel_code, as.integer(merge_request$from))) rv$sel_code <- NULL
      rv$clicked <- NULL
      bump()
      notify_undo(sprintf(.t("\u201e%s\u201c in \u201e%s\u201c zusammengef\u00fchrt (%d Codings)."),
                          from_label, into_label, result$codings_moved))
    }
  })
  # colour of a code family (colour dot on the code)
  shiny::observeEvent(input$code_color, {
    n_before <- qda_history()$n_undo
    result <- tryCatch(qda_code_set_color(as.integer(input$code_color$id), input$code_color$color),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    # the same colour again is no step (ST-17): then no "Undo" link that would undo an older action
    if (!is.null(result)) { bump(); if (qda_history()$n_undo > n_before) notify_undo(.t("Farbe ge\u00e4ndert.")) }
  })
  # delete (after the confirmation in the tree, js/15-code-tree.js)
  shiny::observeEvent(input$del_code_id, {
    id <- as.integer(input$del_code_id)
    codes <- qda_codes()
    if (!id %in% codes$id) return()
    code_label <- codes$label[codes$id == id]
    is_subcode <- !is.na(codes$parent_id[codes$id == id])
    result <- .or_message(qda_code_delete(id))
    if (identical(rv$sel_code, id)) rv$sel_code <- NULL
    rv$clicked <- NULL
    bump()
    notify_undo(sprintf(.t("%s \u201e%s\u201c gel\u00f6scht (%d Codings)."), if (is_subcode) "Subcode" else "Code",
                        code_label, result$codings_deleted), type = "warning")
  })
}

# coded passages (center bottom)
#' @noRd
.srv_retrieved_segments <- function(input, output, session, rv, shared) {
  esc <- shared$esc

  filter_is_on <- function() !is.null(rv$var_filter) && nzchar(rv$var_filter)
  # the optional filter of the list: only documents having a certain variable value.
  # In and out: rows of qda_codings()
  with_variable <- function(codings) {
    if (!filter_is_on()) return(codings)
    filter_pair <- jsonlite::fromJSON(rv$var_filter)   # name, value (.var_filter_choices())
    source_vars <- .all_source_vars()
    keep <- vapply(source_vars,
                   function(vars_of_source) !is.na(vars_of_source[filter_pair[1]]) &&
                     vars_of_source[[filter_pair[1]]] == filter_pair[2],
                   logical(1))
    codings[codings$source_id %in% as.integer(names(source_vars))[keep], , drop = FALSE]
  }

  # coded passages / all codings (center bottom) -----------------------------------------
  output$seg_head <- shiny::renderUI({
    rv$tick
    if (!is.null(rv$sel_code)) {
      codes <- qda_codes()
      code_label <- codes$label[codes$id == rv$sel_code]
      if (length(code_label) == 0) code_label <- "?"
      ids <- .code_descendants(codes, rv$sel_code)
      shiny::span(sprintf(.t("Codierte Stellen: %s%s (%d)"), code_label, if (length(ids) > 1) .t(" + Subcodes") else "",
                          sum(with_variable(qda_codings())$code_id %in% ids)))   # as many as the list shows (F-36)
    } else {
      shiny::span(sprintf(.t("Alle Codings (%d)"),
                          if (filter_is_on()) nrow(with_variable(qda_codings()))
                          else DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM codings")$n))
    }
  })
  output$seg_panel <- shiny::renderUI({
    rv$tick
    codings <- if (!is.null(rv$sel_code)) {
      all_codings <- qda_codings()
      all_codings[all_codings$code_id %in% .code_descendants(qda_codes(), rv$sel_code), , drop = FALSE]
    } else {
      qda_codings()
    }
    codings <- with_variable(codings)
    if (nrow(codings) == 0 && filter_is_on()) {
      return(shiny::tags$div(class = "jq-hint", .t("Keine Codings f\u00fcr diese Auswahl.")))
    }
    if (nrow(codings) == 0) return(shiny::tags$div(class = "jq-hint", .t("Noch keine Codings.")))
    # large projects: show the first rows only (thousands of rows made the
    # page slow, see dev/stress-test-results.md); filtering narrows the list
    total <- nrow(codings); max_rows <- 300L
    codings <- utils::head(codings, max_rows)
    snippet <- ifelse(nchar(codings$text) > 80, paste0(substr(codings$text, 1, 80), "..."), codings$text)
    memo <- ifelse(nzchar(codings$memo), sprintf(.t('<span class="memo">Kommentar: %s</span>'), esc(codings$memo)), "")
    rows <- sprintf(.t('<div class="segrow" data-goto="%d" title="Im Dokument-Browser zeigen">
               <span class="snippet keyrow" role="button" tabindex="0">#%d <b>%s</b> &rarr; <b>%s</b> (%d-%d) %s%s</span>
               <button class="mini" data-delcoding="%d" title="Coding l\u00f6schen (Strg+Z macht es r\u00fcckg\u00e4ngig)"><i class="fa-solid fa-trash"></i> L\u00f6schen</button></div>'),
                    codings$id, codings$id, esc(codings$source), esc(codings$code), codings$start, codings$end,
                    esc(snippet), memo, codings$id)
    more_hint <- if (total > max_rows) sprintf(.t('<div class="jq-hint">Gezeigt: die ersten %d von %d Codings. Einen Code im Codebaum anklicken oder nach einer Variable filtern, um die Liste einzugrenzen.</div>'),
                                               max_rows, total) else ""
    shiny::HTML(paste0(paste(rows, collapse = ""), more_hint))
  })
}

# re-parent a code by drag & drop
#' @noRd
.srv_code_reparent <- function(input, output, session, rv, shared) {
  bump <- shared$bump

  # re-parent a code by drag & drop in the code tree ----------------------------
  shiny::observeEvent(input$reparent_code, {
    result <- tryCatch(
      qda_code_move(input$reparent_code$code, input$reparent_code$parent),
      error = function(e) {
        shiny::showNotification(paste(.t("Umh\u00e4ngen nicht m\u00f6glich:"), conditionMessage(e)), type = "warning")
        NULL
      })
    if (!is.null(result)) {
      bump()
      shiny::showNotification(.t("Code verschoben (neuer Parent)."), type = "message")
    }
  })
}
