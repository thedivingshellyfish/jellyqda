# jellyqda :: app_server_tables.R -- part of the Shiny server of qda_app()
#
# Server part tables: code matrix and summary grid.
#
# Every function here is called once per session from .jellyqda_server()
# (R/app_server.R) with the same arguments:
#   input, output, session -- as in any Shiny server
#   rv -- the reactive state of the session (see R/app_server.R)
#   shared -- helpers several parts use (bump(), esc(), notify_undo(), ...)

# code matrix
#' @noRd
.srv_code_matrix <- function(input, output, session, rv, shared) {
  bump <- shared$bump

  # code matrix (Code Matrix Browser) -------------------------------------------
  # Code matrix in code-tree order. Codes with subcodes show the sum incl.
  # subcodes (Sigma); the subcode rows collapse with the code tree
  # (data-anc = ancestors, js/15-code-tree.js).
  output$matrix_panel <- shiny::renderUI({
    rv$tick
    codes <- qda_codes()
    sources <- qda_sources()
    if (nrow(codes) == 0 || nrow(sources) == 0) {
      return(shiny::tags$div(class = "jq-hint", .t("Codes und Dokumente n\u00f6tig.")))
    }
    code_tree <- .code_tree(codes)
    html_escape <- .html_escape
    # in: a code id; out: ids of its parent, grandparent, ... (for data-anc)
    ancestors_of <- function(id) {
      ancestors <- integer(); parent <- code_tree$parent_id[code_tree$id == id]
      while (length(parent) && !is.na(parent)) {
        ancestors <- c(ancestors, parent); parent <- code_tree$parent_id[code_tree$id == parent]
      }
      ancestors
    }
    # columns: documents, the values of a document variable (case
    # comparison), the cases or the values of a case variable (R/cases.R).
    # Values of the select: "" | "<doc var>" | "@case" | "@case:<case var>"
    doc_vars <- sort(unique(unlist(lapply(.all_source_vars(), names))))
    n_cases <- DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM cases")$n
    case_vars <- if (n_cases) sort(unique(unlist(lapply(.all_case_vars(), names)))) else character()
    columns_by <- rv$mx_by %||% ""
    if (!columns_by %in% c(doc_vars, if (n_cases) c("@case", paste0("@case:", case_vars)))) columns_by <- ""
    # in: option values and labels; out: <option> tags, the current column choice selected
    option_html <- function(value, label) sprintf('<option value="%s"%s>%s</option>', html_escape(value, attribute = TRUE),
                                                  ifelse(value == columns_by, " selected", ""), html_escape(label))
    columns_select <- sprintf(paste0(.t('<div class="mxby"><label for="mx_by">Spalten</label>'),
                          .t('<select id="mx_by" class="form-select form-select-sm"><option value="">Dokumente</option>%s</select>%s</div>')),
                   paste(c(if (length(doc_vars)) option_html(doc_vars, sprintf(.t("Fallvergleich: %s"), doc_vars)),
                           if (n_cases) option_html("@case", .t("F\u00e4lle")),
                           if (length(case_vars)) option_html(paste0("@case:", case_vars), sprintf(.t("Fallvariable: %s"), case_vars))), collapse = ""),
                   if (length(doc_vars) == 0 && n_cases == 0) .t('<span class="jq-sub">Fallvergleich: erst Variablen an Dokumenten setzen</span>') else "")
    if (nzchar(columns_by)) {
      unit <- if (startsWith(columns_by, "@case")) "case" else "document"
      column_var <- if (unit == "case") {
        var_name <- sub("^@case:?", "", columns_by); if (nzchar(var_name)) var_name else NULL
      } else columns_by
      case_matrix <- qda_case_matrix(column_var, unit = unit)
      columns_by <- column_var %||% .t("Fall")
      value_columns <- .case_matrix_value_columns(case_matrix)                 # audit A-10 / F-5
      groups <- value_columns$cols
      n_units <- attr(case_matrix, "n_units")
      units_label <- if (unit == "case") ifelse(n_units[groups] == 1, .t(" Fall)"), .t(" F\u00e4lle)")) else .t(' Dok.)')
      max_count <- max(1, as.matrix(case_matrix[, groups, drop = FALSE]))
      header_html <- paste0('<tr><th>Code \\ ', html_escape(columns_by), '</th>',
                     paste0('<th>', html_escape(value_columns$labels), if (unit == "case" && is.null(column_var)) "" else paste0(' <span class="jq-sub">(', n_units[groups], units_label, '</span>'),
                            '</th>', collapse = ""),
                     '</tr>')
      group_rows <- vapply(seq_len(nrow(code_tree)), function(i) {
        cells <- vapply(groups, function(group) {
          count <- case_matrix[[group]][i]
          cell_style <- if (count > 0) sprintf(' style="background:rgba(44,111,187,%s)"',
                                               round(0.12 + 0.55 * count / max_count, 2)) else ""
          sprintf('<td class="mxcell nolink"%s>%s</td>', cell_style, if (count > 0) count else "")
        }, character(1))
        is_subcode <- code_tree$depth[i] > 1L
        sprintf('<tr data-mxrow="%d" data-anc="%s"%s><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s%s</td>%s</tr>',
                code_tree$id[i], paste(ancestors_of(code_tree$id[i]), collapse = " "),
                if (is_subcode) "" else ' class="mxtop"', code_tree$id[i],
                0.3 + 0.9 * (code_tree$depth[i] - 1L), if (is_subcode) " sub" else "",
                html_escape(code_tree$root_color[i]), html_escape(code_tree$label[i]),
                if (code_tree$has_children[i]) ' <span class="jq-sub">\u03a3</span>' else "", paste0(cells, collapse = ""))
      }, character(1))
      return(shiny::HTML(paste0(columns_select, '<table class="mx">', header_html, paste0(group_rows, collapse = ""), "</table>",
                                .t('<p class="jq-sub mxnote">Codings je Gruppe; Codes z\u00e4hlen ihre Subcodes mit.</p>'))))
    }
    coding_counts <- DBI::dbGetQuery(qda_con(),
                                     "SELECT code_id, source_id, COUNT(*) AS n FROM codings GROUP BY code_id, source_id")
    own_counts <- matrix(0L, nrow = nrow(code_tree), ncol = nrow(sources),
                  dimnames = list(as.character(code_tree$id), as.character(sources$id)))
    if (nrow(coding_counts) > 0) {
      known <- as.character(coding_counts$code_id) %in% rownames(own_counts) &
        as.character(coding_counts$source_id) %in% colnames(own_counts)
      own_counts[cbind(as.character(coding_counts$code_id[known]), as.character(coding_counts$source_id[known]))] <-
        coding_counts$n[known]
    }
    total_counts <- own_counts
    for (i in seq_len(nrow(code_tree))) {
      if (code_tree$has_children[i]) {
        descendant_ids <- as.character(.code_descendants(code_tree, code_tree$id[i]))
        total_counts[i, ] <- colSums(own_counts[descendant_ids, , drop = FALSE])
      }
    }
    max_count <- max(total_counts, 1L)
    header_html <- paste0(.t('<tr><th>Code \\ Dokument</th>'),
                   paste0('<th>', html_escape(sources$name), '</th>', collapse = ""), "<th>SUM</th></tr>")
    # all cells at once (matrix of strings), then one string per row -- with
    # 150 documents x 40 codes the per-cell loop took noticeable time
    # Heatmap: opacity 0.12..0.67 -- stronger would push the number in the
    # cell (light and dark) below the WCAG contrast of 4.5:1
    cell_styles <- ifelse(total_counts > 0,
                          sprintf(' style="background:rgba(44,111,187,%s)"',
                                  round(0.12 + 0.55 * total_counts / max_count, 2)),
                          "")
    # tooltip: the same two numbers as the code tree ("own n, with subcodes N")
    tooltips <- ifelse(rep(code_tree$has_children, times = ncol(total_counts)),
                  sprintf(.t("eigene %d \u00b7 mit Subcodes %d"), as.vector(own_counts), as.vector(total_counts)),
                  sprintf(.t("%d Codings"), as.vector(total_counts)))
    cell_matrix <- matrix(sprintf('<td class="mxcell" tabindex="%d" data-mxcode="%d" data-mxsrc="%d"%s title="%s">%s</td>',
                                  .cell_tab_stops(length(total_counts)), rep(code_tree$id, times = ncol(total_counts)),
                                  rep(sources$id, each = nrow(total_counts)),
                                  cell_styles, tooltips,
                                  ifelse(total_counts > 0, total_counts, "")), nrow = nrow(total_counts))
    row_cells <- apply(cell_matrix, 1, paste0, collapse = "")
    body_rows <- vapply(seq_len(nrow(code_tree)), function(i) {
      cells <- row_cells[i]
      is_subcode <- code_tree$depth[i] > 1L
      sprintf('<tr data-mxrow="%d" data-anc="%s"%s><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s%s</td>%s<td><b>%d</b></td></tr>',
              code_tree$id[i], paste(ancestors_of(code_tree$id[i]), collapse = " "),
              if (is_subcode) "" else ' class="mxtop"',
              code_tree$id[i], 0.3 + 0.9 * (code_tree$depth[i] - 1L), if (is_subcode) " sub" else "",
              html_escape(code_tree$root_color[i]), html_escape(code_tree$label[i]),
              if (code_tree$has_children[i]) ' <span class="jq-sub">\u03a3</span>' else "",
              paste0(cells, collapse = ""), as.integer(sum(total_counts[i, ])))
    }, character(1))
    is_top <- code_tree$depth == 1L
    colsums <- vapply(seq_len(nrow(sources)), function(j) as.integer(sum(total_counts[is_top, j])), integer(1))
    footer_html <- sprintf('<tr class="sumrow"><td>SUM</td>%s<td>%d</td></tr>',
                    paste0("<td>", colsums, "</td>", collapse = ""), as.integer(sum(total_counts[is_top, ])))
    shiny::HTML(paste0(columns_select, '<table class="mx" role="grid">', header_html, paste0(body_rows, collapse = ""), footer_html, "</table>",
                       .t('<p class="jq-sub mxnote">Zahl = Codings je Dokument; \u03a3 = der Code z\u00e4hlt seine Subcodes mit (Tooltip: eigene \u00b7 mit Subcodes, wie im Code-System). In R: <code>qda_matrix(subcodes = TRUE)</code>.</p>')))
  })
  shiny::observeEvent(input$mx_by, { rv$mx_by <- input$mx_by %||% "" })
  shiny::observeEvent(input$mx_cell, {
    rv$sel_code <- input$mx_cell$code
    rv$src <- input$mx_cell$source
    rv$sel <- NULL
    bump()
    shiny::showNotification(.t("Zelle gew\u00e4hlt: Code im Browser ge\u00f6ffnet."), type = "message")
  })
}

#' The tab stops of a table whose cells can be clicked: Tab reaches one cell, the arrow
#' keys go on from there (js/09-tables.js). With 40 codes and 150 documents a stop per
#' cell would be 6,000 (OT-12). In: `n` (number of cells). Out: 0 for the first, else -1.
#' @noRd
.cell_tab_stops <- function(n) rep(c(0L, -1L), times = c(min(n, 1L), max(n - 1L, 0L)))

# summary grid
#' @noRd
.srv_summary_grid <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc

  # summary grid -----------------------------------------------------------------
  output$sum_matrix <- shiny::renderUI({
    rv$tick
    codes <- qda_codes()
    sources <- qda_sources()
    if (nrow(codes) == 0 || nrow(sources) == 0) {
      return(shiny::tags$div(class = "jq-hint", .t("Codes und Dokumente n\u00f6tig.")))
    }
    coding_counts <- DBI::dbGetQuery(qda_con(),
                                     "SELECT code_id, source_id, COUNT(*) AS n FROM codings GROUP BY code_id, source_id")
    summaries <- qda_summaries()
    summary_keys <- if (nrow(summaries)) paste(summaries$code_id, summaries$source_id, sep = "_") else character()
    html_escape <- .html_escape
    codes <- .code_tree(codes)
    header_html <- paste0(.t('<tr><th>Code \\ Dokument</th>'),
                   paste0("<th>", html_escape(substr(sources$name, 1, 12)), "</th>", collapse = ""), "</tr>")
    # counts as a matrix (one lookup instead of scanning all codings per
    # cell), cells built at once
    counts <- matrix(0L, nrow(codes), nrow(sources))
    if (nrow(coding_counts)) {
      code_index <- match(coding_counts$code_id, codes$id); source_index <- match(coding_counts$source_id, sources$id)
      known <- !is.na(code_index) & !is.na(source_index)
      counts[cbind(code_index[known], source_index[known])] <- coding_counts$n[known]
    }
    # a cell shows whether its summary is written (pencil; the start of the
    # text on hover), the number of codings only small and grey: the grid is
    # for summarising (Kuckartz), the code matrix is for counting. The number
    # counts the codings of this code only, not of its subcodes.
    cell_code_ids <- rep(codes$id, times = nrow(sources)); cell_source_ids <- rep(sources$id, each = nrow(codes))
    cell_keys <- paste(cell_code_ids, cell_source_ids, sep = "_"); has_summary <- cell_keys %in% summary_keys
    summary_text <- if (nrow(summaries)) summaries$text_[match(cell_keys, summary_keys)]
                    else rep(NA_character_, length(cell_keys))
    summary_text <- ifelse(is.na(summary_text), "", gsub("\\s+", " ", summary_text))
    summary_text <- ifelse(nchar(summary_text) > 120, paste0(substr(summary_text, 1, 119), "\u2026"), summary_text)
    cell_counts <- as.vector(counts)
    count_tips <- sprintf(.t("%d direkte Codings (ohne Subcodes)"), cell_counts)
    tooltips <- ifelse(has_summary, paste0("\u270e ", summary_text, " \u00b7 ", count_tips), count_tips)
    cell_matrix <- matrix(sprintf('<td class="%s" tabindex="%d" data-sumcode="%d" data-sumsrc="%d" title="%s">%s%s</td>',
                                  ifelse(has_summary, "sumcell has", "sumcell"),
                                  .cell_tab_stops(length(cell_code_ids)), cell_code_ids, cell_source_ids,
                                  html_escape(tooltips, attribute = TRUE),
                                  ifelse(has_summary, sprintf('<span class="sumpen" aria-label="%s">\u270e</span>', html_escape(.t("Zusammenfassung geschrieben"), attribute = TRUE)), ""),
                                  ifelse(cell_counts > 0, sprintf('<span class="sumn">%d</span>', cell_counts), "")),
                          nrow = nrow(codes))
    row_cells <- apply(cell_matrix, 1, paste0, collapse = "")
    body_rows <- vapply(seq_len(nrow(codes)), function(i) {
      cells <- row_cells[i]
      sprintf('<tr><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s</td>%s</tr>',
              codes$id[i], 0.3 + 0.9 * (codes$depth[i] - 1L), if (codes$depth[i] > 1L) " sub" else "",
              html_escape(codes$root_color[i]), html_escape(codes$label[i]), paste0(cells, collapse = ""))
    }, character(1))
    shiny::HTML(paste0('<table class="mx sumgrid" role="grid">', header_html, paste0(body_rows, collapse = ""), "</table>",
                       .t('<p class="jq-sub mxnote">\u270e = Zusammenfassung geschrieben (Text beim Dar\u00fcberfahren) \u00b7 kleine Zahl = direkte Codings dieses Codes, ohne Subcodes. Zum Z\u00e4hlen: Code-Matrix.</p>')))
  })
  shiny::observeEvent(input$sum_cell, {
    rv$sum_cell <- list(code = input$sum_cell$code, source = input$sum_cell$source)
  })
  output$sum_detail <- shiny::renderUI({
    rv$tick
    cell <- rv$sum_cell
    if (is.null(cell)) {
      return(shiny::tags$div(class = "jq-hint", .t("Eine Zelle im Summary-Grid anklicken \u2026")))
    }
    codes <- qda_codes(); sources <- qda_sources()
    code_label <- codes$label[codes$id == cell$code]; source_label <- sources$name[sources$id == cell$source]
    # the code or document may be gone in the meantime (deleted, Ctrl+Z):
    # then there is nothing to summarise (stress test ST-11)
    if (length(code_label) != 1 || length(source_label) != 1) {
      return(shiny::tags$div(class = "jq-hint", .t("Eine Zelle im Summary-Grid anklicken \u2026")))
    }
    # from the project, not from the last click: Ctrl+Z may have changed it (F-21)
    saved_text <- qda_summaries(cell$code, cell$source)$text_
    cell_codings <- qda_codings()
    cell_codings <- cell_codings[cell_codings$code_id == cell$code & cell_codings$source_id == cell$source, ,
                                 drop = FALSE]
    seg_rows <- if (nrow(cell_codings) == 0) .t('<div class="jq-hint">keine codierten Stellen</div>') else {
      paste(vapply(seq_len(nrow(cell_codings)), function(i) {
        snippet <- if (nchar(cell_codings$text[i]) > 70) paste0(substr(cell_codings$text[i], 1, 70), "...")
                   else cell_codings$text[i]
        sprintf('<div class="segrow" data-goto="%d"><span class="snippet keyrow" role="button" tabindex="0">#%d (%d-%d) %s</span></div>',
                cell_codings$id[i], cell_codings$id[i], cell_codings$start[i], cell_codings$end[i], esc(snippet))
      }, character(1)), collapse = "")
    }
    # data-sumkey: which cell a draft belongs to (js/21-drafts.js)
    shiny::div(`data-sumkey` = paste(cell$code, cell$source, sep = "_"),
      shiny::tags$b(sprintf(.t("Zelle: %s \u00d7 %s \u00b7 codierte Stellen: %d"), code_label, source_label, nrow(cell_codings))),
      shiny::div(class = "sumdetail-segs", shiny::HTML(seg_rows)),
      shiny::textAreaInput("sum_text", .t("Zusammenfassung (wird gespeichert)"), rows = 3, value = if (length(saved_text)) saved_text[1] else ""),
      shiny::actionButton("sum_save_btn", .t("Zusammenfassung speichern"), icon = .jq_ico("floppy-disk"), class = "btn-sm btn-primary")
    )
  })
  shiny::observeEvent(input$sum_save_btn, {
    shiny::req(rv$sum_cell)
    summary_input <- input$sum_text %||% ""
    n_before <- qda_history()$n_undo
    # an error here must not end the session (stress test ST-11: the code
    # was deleted while the cell was open) -> message instead
    saved <- tryCatch({ qda_summary_set(rv$sum_cell$code, rv$sum_cell$source, summary_input); TRUE },
                   error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); FALSE })
    if (!saved) { rv$sum_cell <- NULL; bump(); return() }
    bump()
    # unchanged text is no step any more (ST-16): then no "saved" hint, as for memos (ST-6)
    if (qda_history()$n_undo > n_before) {
      shiny::showNotification(.t("Zusammenfassung gespeichert (Audit-Trail)."), type = "message")
    }
  })
}
