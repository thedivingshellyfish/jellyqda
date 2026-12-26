# jellyqda :: app_server_coding.R -- part of the Shiny server of qda_app()
#
# Server part coding: the document browser with text selection and the
# coding bar, and the bar of a clicked coding (inspect / comment / delete).
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# document browser, text selection and the coding bar
#' @noRd
.srv_document_browser <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc
  code_defs <- shared$code_defs; assign_sel <- shared$assign_sel

  # document browser (center top) ----------------------------------------------
  output$doc_title <- shiny::renderText({
    rv$tick
    if (is.null(rv$src)) .t("Dokument-Browser") else .resolve_source(rv$src)$name
  })
  # Output "doc_view" (not "doc"): the rendered HTML brings its own
  # <div id="doc">, and an id must be unique (stress test ST-10).
  output$doc_view <- shiny::renderUI({
    rv$tick
    id <- rv$src
    if (is.null(id)) return(shiny::tags$div(class = "jq-hint", .t("Ein Dokument ausw\u00e4hlen ...")))
    shiny::HTML(.render_doc_html(id, sel_mid = rv$sel_memo))
  })
  # Text selection from the browser (js/02-text-selection.js). NULL = selection
  # cleared -> the action bar disappears (hence ignoreNULL = FALSE).
  shiny::observeEvent(input$selection, {
    rv$sel <- input$selection
    if (!is.null(input$selection)) rv$caret <- NULL   # selection instead of a cursor
  }, ignoreNULL = FALSE)

  # Action bar ("coding bar"): appears as soon as rv$sel is set.
  # Step 1: one coloured chip per top-level code (Ctrl+1..9). If a code has
  # subcodes, a click unfolds a second row on the "thread":
  # "<code> (code only)" (key 0) + subcodes (keys 1..9). Without subcodes the
  # click codes directly. Plus: search field over all codes (path), Enter
  # without a hit creates a new code; "Recent" = recently assigned codes.
  # Everything that codes has class "codebtn" -> input$assign_code.
  bar_selection <- NULL   # the marked passage the bar was last drawn for
  output$actionbar <- shiny::renderUI({
    rv$tick
    selection <- rv$sel
    # drawn again for the same passage (e.g. after Ctrl+S): keep the typed memo
    typed_memo <- if (!is.null(selection) && identical(selection, bar_selection)) shiny::isolate(input$memo_field)
    bar_selection <<- selection
    if (is.null(selection)) return(NULL)
    codes <- qda_codes()
    code_tree <- .code_tree(codes)
    definitions <- stats::setNames(code_defs(code_tree), code_tree$id)
    # in: a code id; out: its path with " \u203a " between the levels
    path_label <- function(code_id) gsub(" / ", " \u203a ", code_tree$path[code_tree$id == code_id], fixed = TRUE)
    # in: a code id; out: tooltip text: path, plus the definition if there is one
    chip_title <- function(code_id) {
      definition <- definitions[[as.character(code_id)]]
      paste0(path_label(code_id), if (nzchar(definition)) paste0(" \u2013 ", definition) else "")
    }
    # the code family of the most recently assigned code is unfolded
    open_root <- if (length(rv$recent)) code_tree$root_id[match(rv$recent[1], code_tree$id)] else NA
    roots <- code_tree[code_tree$depth == 1L, , drop = FALSE]
    chips <- if (nrow(roots) == 0) {
      .t('<span class="jq-sub">Noch keine Codes: im Suchfeld tippen und Enter = neuen Code anlegen und vergeben</span>')
    } else paste(vapply(seq_len(nrow(roots)), function(i) {
      root <- roots[i, ]
      key <- if (i <= 9) sprintf(.t('<span class="k">Strg+%d</span>'), i) else ""
      if (root$has_children) {
        sprintf(.t('<button class="rootchip%s" data-openroot="%d" data-def="%s" style="--c:%s" title="%s (Subcodes zeigen)">%s <span class="k">%d\u25be</span>%s</button>'),
                if (!is.na(open_root) && open_root == root$id) " open" else "", root$id,
                esc(definitions[[as.character(root$id)]], attribute = TRUE), .code_colors(root$color),
                esc(chip_title(root$id)), esc(root$label), root$n_children, key)
      } else {
        sprintf('<button class="codebtn rootchip" data-codeid="%d" data-def="%s" style="--c:%s" title="%s">%s%s</button>',
                root$id, esc(definitions[[as.character(root$id)]], attribute = TRUE), .code_colors(root$color),
                esc(chip_title(root$id)), esc(root$label), if (nzchar(key)) paste0(" ", key) else "")
      }
    }, character(1)), collapse = "")
    sublines <- paste(vapply(which(roots$has_children), function(i) {
      root <- roots[i, ]
      family <- code_tree[code_tree$root_id == root$id & code_tree$depth > 1L, , drop = FALSE]
      sub_buttons <- vapply(seq_len(nrow(family)), function(j) {
        sprintf('<button class="codebtn sub" data-codeid="%d" data-def="%s" title="%s">%s%s%s</button>',
                family$id[j], esc(definitions[[as.character(family$id[j])]], attribute = TRUE),
                esc(chip_title(family$id[j])), strrep("\u21b3 ", max(0L, family$depth[j] - 2L)),
                esc(family$label[j]), if (j <= 9) sprintf(' <span class="k">%d</span>', j) else "")
      }, character(1))
      sprintf('<div class="subline" data-subfor="%d" style="--c:%s"%s><span class="thread"></span><div class="chips">%s%s</div></div>',
              root$id, .code_colors(root$color), if (!is.na(open_root) && open_root == root$id) "" else " hidden",
              sprintf(.t('<button class="codebtn self" data-codeid="%d" data-def="%s" title="Nur den Code \u201e%s\u201c vergeben">%s (nur Code) <span class="k">0</span></button>'),
                      root$id, esc(definitions[[as.character(root$id)]], attribute = TRUE),
                      esc(root$label), esc(root$label)),
              paste(sub_buttons, collapse = ""))
    }, character(1)), collapse = "")
    # search results: all codes, filtered in the browser (js/15-code-tree.js)
    results <- paste(vapply(seq_len(nrow(code_tree)), function(i) {
      sprintf('<button class="codebtn%s" data-codeid="%d" data-path="%s" data-def="%s" style="--c:%s" title="%s" hidden>%s</button>',
              if (code_tree$depth[i] > 1L) " sub" else "", code_tree$id[i],
              esc(tolower(code_tree$path[i]), attribute = TRUE),
              esc(definitions[[as.character(code_tree$id[i])]], attribute = TRUE), .code_colors(code_tree$root_color[i]),
              esc(chip_title(code_tree$id[i])), esc(path_label(code_tree$id[i])))
    }, character(1)), collapse = "")
    recent_ids <- rv$recent[rv$recent %in% code_tree$id]
    recent <- if (length(recent_ids)) paste0(.t('<span class="jq-sub">Zuletzt:</span>'), paste(vapply(recent_ids, function(code_id) {
      code_index <- match(code_id, code_tree$id)
      sprintf('<button class="codebtn%s small" data-codeid="%d" data-def="%s" style="--c:%s" title="%s">%s</button>',
              if (code_tree$depth[code_index] > 1L) " sub" else "", code_id,
              esc(definitions[[as.character(code_id)]], attribute = TRUE),
              .code_colors(code_tree$root_color[code_index]), esc(chip_title(code_id)), esc(path_label(code_id)))
    }, character(1)), collapse = "")) else ""
    shiny::div(class = "actionbar",
      shiny::div(class = "pk-top",
        shiny::span(class = "selinfo", sprintf(.t("Markiert: Zeichen %d-%d"), selection$start, selection$end)),
        shiny::tags$input(type = "search", id = "code_search", class = "form-control form-control-sm",
                          autocomplete = "off", `aria-label` = .t("Code suchen"),
                          placeholder = .t("Code suchen oder neu anlegen \u2026 (Enter)"))),
      shiny::div(class = "chips pk-roots", shiny::HTML(chips)),
      shiny::HTML(sublines),
      shiny::div(class = "chips pk-results", hidden = NA, shiny::HTML(results),
                 shiny::span(class = "jq-sub pk-none", hidden = NA,
                             .t("Kein Code gefunden \u2013 Enter legt ihn als neuen Code an und vergibt ihn."))),
      shiny::div(class = "pk-def", id = "pk_def",
                 .t("Maus \u00fcber einen Code: Definition aus dem Code-Memo. Oder im Codebaum auf einen Code klicken.")),
      shiny::div(class = "pk-bottom",
        shiny::HTML(recent),
        shiny::span(class = "pk-spacer"),
        # narrow window: shows the buttons below (js/20-narrow-view.js)
        shiny::tags$button(class = "pk-more", type = "button", `aria-expanded` = "false", .t("Weitere Aktionen")),
        shiny::tags$button(class = "segdefbtn invivobtn", `data-invivo` = "1", .t("In vivo"),
                           title = .t("Markierten Text als neuen Code anlegen und vergeben (In-vivo-Code)")),
        shiny::tags$button(class = "segdefbtn", `data-segact` = "define", .t("Als Segment"),
                           title = .t("Markierten Text als eigenes Segment festlegen (Strg+Z macht es r\u00fcckg\u00e4ngig)")),
        shiny::tags$button(id = "memo_only_btn", .t("Memo speichern"),
                           title = paste(.t("Textstellen-Memo zur Markierung anlegen (Strg+M)."),
                                         .t("Mit Text im Feld daneben: sofort speichern; ohne: Formular im Memo-Panel"))),
        shiny::textInput("memo_field", label = NULL, value = typed_memo %||% "",
                         placeholder = .t("Memo oder Kommentar zum Coding (optional)")))
    )
  })
  shiny::observeEvent(input$assign_code, {
    shiny::req(rv$src, rv$sel)
    assign_sel(input$assign_code)
  })
  # In vivo: the marked text itself becomes the code name (shortened). If a
  # top-level code with this name exists already, it is assigned.
  shiny::observeEvent(input$invivo, {
    shiny::req(rv$src, rv$sel)
    code_label <- .invivo_label(rv$sel$text %||% "")
    if (!nzchar(code_label)) {
      shiny::showNotification(.t("Kein Text markiert."), type = "warning"); return()
    }
    codes <- qda_codes()
    existing <- codes$id[is.na(codes$parent_id)][.is_label(codes$label[is.na(codes$parent_id)], code_label)]
    id <- if (length(existing)) existing[1] else tryCatch(qda_code_add(code_label)$id, error = function(e) {
      shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(id)) assign_sel(id)
  })
  # search field of the coding bar: Enter without a hit -> new code + assign
  shiny::observeEvent(input$add_code_assign, {
    shiny::req(rv$src, rv$sel)
    code_label <- trimws(input$add_code_assign$label %||% "")
    if (!nzchar(code_label)) return()
    result <- tryCatch(qda_code_add(code_label), error = function(e) {
      shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(result)) assign_sel(result$id)
  })

  # "Save memo" in the action bar (or Ctrl+M): passage memo.
  # With text in the field -> saved at once; otherwise the form in the memo
  # panel opens (earlier the marked text itself was saved as the memo, so the
  # memo only repeated the passage).
  shiny::observeEvent(input$add_memo_only, {
    shiny::req(rv$src, rv$sel)
    selection <- rv$sel
    text_length <- nchar(.or_message(.resolve_source(rv$src))$frozen_text, type = "chars")
    passage_end <- min(selection$end, text_length)
    memo_txt <- trimws(input$memo_field %||% "")
    if (nzchar(memo_txt)) {
      result <- .or_message(qda_memo_add(memo_txt, source = rv$src, start = selection$start, end = passage_end))
      rv$sel_memo <- result$id
      rv$memo_focus <- paste0("memo_", result$id)
      bar_selection <<- NULL   # the typed text is saved: draw the bar with an empty field
      bump()
      session$sendCustomMessage("jellyqdaMemoFocus", list(key = rv$memo_focus))
      shiny::showNotification(.t("Textstellen-Memo gespeichert (Strg+Z macht es r\u00fcckg\u00e4ngig)."),
                              type = "message")
    } else {
      rv$memo_new <- list(kind = "passage", source = rv$src, start = selection$start, end = passage_end)
      session$sendCustomMessage("jellyqdaMemoFocus", list(key = "new"))
    }
  })
}

# clicked coding: inspect, comment, delete, jump
#' @noRd
.srv_coding_details <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc; notify_undo <- shared$notify_undo

  # click on a highlight -> inspect / delete ----------------------------------
  shiny::observeEvent(input$clicked_coding, { rv$clicked <- input$clicked_coding })
  output$clicked_bar <- shiny::renderUI({
    rv$tick
    coding_id <- rv$clicked
    if (is.null(coding_id)) return(NULL)
    codings <- qda_codings()
    row <- codings[codings$id == coding_id, , drop = FALSE]
    if (nrow(row) == 0) { rv$clicked <- NULL; return(NULL) }
    # F-3: memo typed for a passage that already had the code -> offered here
    prefill <- shiny::isolate(rv$cb_prefill)
    comment_val <- row$memo
    if (!is.null(prefill) && identical(as.integer(prefill$id), as.integer(coding_id))) {
      comment_val <- if (!nzchar(row$memo)) prefill$memo
                     else if (grepl(prefill$memo, row$memo, fixed = TRUE)) row$memo
                     else paste(row$memo, prefill$memo)
      rv$cb_prefill <- NULL
    }
    # re-code: all codes of the same family (code + subcodes) as chips
    code_tree <- .code_tree(qda_codes())
    code_index <- match(row$code_id, code_tree$id)
    family <- code_tree[code_tree$root_id == code_tree$root_id[code_index], , drop = FALSE]
    chips <- paste(vapply(seq_len(nrow(family)), function(j) {
      sprintf('<button class="recodebtn%s%s" data-recode="%d" style="--c:%s" title="%s">%s%s%s</button>',
              if (family$depth[j] > 1L) " sub" else "", if (family$id[j] == row$code_id) " cur" else "",
              family$id[j], .code_colors(family$root_color[j]), esc(family$path[j]),
              strrep("\u21b3 ", max(0L, family$depth[j] - 2L)), esc(family$label[j]),
              if (family$depth[j] == 1L && nrow(family) > 1) .t(" (nur Code)") else "")
    }, character(1)), collapse = "")
    shiny::div(class = "clickedbar",
      shiny::span(class = "snippet",
        sprintf(.t("Coding #%d - %s - %s - Zeichen %d-%d: '%s'%s"),
                row$id, row$source, gsub(" / ", " \u203a ", code_tree$path[code_index], fixed = TRUE),
                row$start, row$end,
                if (nchar(row$text) > 90) paste0(substr(row$text, 1, 90), "...") else row$text,
                if (nzchar(row$memo)) paste0(.t("  |  Kommentar: "), row$memo) else "")),
      if (nrow(family) > 1) shiny::div(class = "recode",
        shiny::span(class = "jq-sub", sprintf(.t("Umkodieren innerhalb von \u201e%s\u201c:"), code_tree$label[code_tree$id == code_tree$root_id[code_index]])),
        shiny::HTML(chips)),
      # comment + Mayring fields: plain <input>s, saved by button or Enter
      # (js/16-analysis-tools.js) -> input$save_coding_fields
      shiny::div(class = "cbfields", `data-cbid` = row$id,
        shiny::tags$label(`for` = "cb_comment", .t("Kommentar")),
        shiny::tags$input(type = "text", id = "cb_comment", class = "form-control form-control-sm",
                          # another text than the saved one: a draft (js/21-drafts.js)
                          `data-saved` = if (!identical(comment_val, row$memo)) row$memo,
                          value = comment_val, placeholder = .t("Kommentar zum Coding \u2026")),
        shiny::tags$details(class = "cbmayring",
                            open = if (nzchar(row$paraphrase) || nzchar(row$generalization)) NA else NULL,
          shiny::tags$summary(.t("Mayring: Paraphrase und Generalisierung je Coding")),
          shiny::tags$label(`for` = "cb_para", .t("Paraphrase")),
          shiny::tags$input(type = "text", id = "cb_para", class = "form-control form-control-sm",
                            value = row$paraphrase, placeholder = .t("Inhalt kurz in eigenen Worten")),
          shiny::tags$label(`for` = "cb_gen", .t("Generalisierung")),
          shiny::tags$input(type = "text", id = "cb_gen", class = "form-control form-control-sm",
                            value = row$generalization, placeholder = .t("auf das Abstraktionsniveau der Analyse gehoben")))),
      shiny::div(class = "cbbtns",
        shiny::tags$button(class = "btn btn-sm btn-primary", `data-savecoding` = row$id,
                           title = .t("Kommentar und Mayring-Felder speichern (Enter)"), .t("Speichern")),
        shiny::tags$button(class = "btn btn-sm btn-outline-secondary", `data-anchorfrom` = row$id,
                           title = .t("Diese Textstelle als Ankerbeispiel in den Kodierleitfaden des Codes \u00fcbernehmen"),
                           fontawesome::fa("quote-left"), sprintf(.t(" Als Ankerbeispiel f\u00fcr \u201e%s\u201c"), code_tree$label[code_index])),
        shiny::actionButton("del_clicked_coding", .t("L\u00f6schen"), icon = .jq_ico("trash"),
                            class = "btn-sm btn-outline-danger"))
    )
  })
  # save comment / paraphrase / generalisation of a coding
  shiny::observeEvent(input$save_coding_fields, {
    fields <- input$save_coding_fields
    id <- as.integer(fields$id)
    row <- qda_codings(); row <- row[row$id == id, , drop = FALSE]
    if (nrow(row) == 0) return()
    changed <- .or_message(.save_coding_texts(id, trimws(fields$memo %||% ""), trimws(fields$paraphrase %||% ""),
                                              trimws(fields$generalization %||% "")))
    if (changed) { bump(); notify_undo(.t("Coding gespeichert.")) }
  })
  # passage as anchor example into the coding guideline of the code
  shiny::observeEvent(input$anchor_from_coding, {
    id <- as.integer(input$anchor_from_coding)
    row <- qda_codings(); row <- row[row$id == id, , drop = FALSE]
    if (nrow(row) == 0) return()
    segments <- .segments_for(row$source_id)
    segment_number <- .segment_at(segments, row$start)
    passage_text <- gsub("\\s+", " ", trimws(row$text))
    anchor_text <- sprintf(.t("\u201e%s\u201c (%s%s)"), passage_text, row$source,
                           if (!is.na(segment_number)) paste0(", Seg ", segment_number) else "")
    .or_message(qda_code_guide(row$code_id, anchor = anchor_text, append_anchor = TRUE))
    bump()
    notify_undo(sprintf(.t("Ankerbeispiel f\u00fcr \u201e%s\u201c \u00fcbernommen."), row$code))
  })
  shiny::observeEvent(input$recode_coding, {
    shiny::req(rv$clicked)
    result <- tryCatch(qda_coding_recode(rv$clicked, as.integer(input$recode_coding)),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (!is.null(result)) {
      bump()
      code_path <- qda_codes()$path[qda_codes()$id == as.integer(input$recode_coding)]
      notify_undo(sprintf(.t("Umkodiert: %s"), gsub(" / ", " \u203a ", code_path, fixed = TRUE)))
    }
  })
  shiny::observeEvent(input$del_clicked_coding, {
    shiny::req(rv$clicked)
    .or_message(qda_coding_delete(rv$clicked))
    rv$clicked <- NULL; bump()
    shiny::showNotification(.t("Coding gel\u00f6scht (Audit-Trail)."), type = "message")
  })
  shiny::observeEvent(input$del_coding, {
    .or_message(qda_coding_delete(input$del_coding)); bump()
    shiny::showNotification(.t("Coding gel\u00f6scht (Audit-Trail)."), type = "message")
  })
  # click a segment/coding in a list -> jump to it in the document browser ----
  shiny::observeEvent(input$goto_coding, {
    codings <- qda_codings()
    row <- codings[codings$id == input$goto_coding, , drop = FALSE]
    if (nrow(row) == 0) return()
    rv$src <- row$source_id
    rv$sel <- NULL; rv$caret <- NULL
    rv$clicked <- row$id
    bump()
    session$sendCustomMessage("jellyqdaScroll", list(cid = row$id))
  })
}
