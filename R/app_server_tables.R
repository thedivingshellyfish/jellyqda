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
    tr <- .code_tree(codes)
    esc2 <- htmltools::htmlEscape
    anc_of <- function(id) {
      out <- integer(); p <- tr$parent_id[tr$id == id]
      while (length(p) && !is.na(p)) { out <- c(out, p); p <- tr$parent_id[tr$id == p] }
      out
    }
    # columns: documents, the values of a document variable (case
    # comparison), the cases or the values of a case variable (R/cases.R).
    # Values of the select: "" | "<doc var>" | "@case" | "@case:<case var>"
    vars <- sort(unique(unlist(lapply(.all_source_vars(), names))))
    ncase <- DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM cases")$n
    cvars <- if (ncase) sort(unique(unlist(lapply(.all_case_vars(), names)))) else character()
    by <- rv$mx_by %||% ""
    if (!by %in% c(vars, if (ncase) c("@case", paste0("@case:", cvars)))) by <- ""
    opt <- function(value, label) sprintf('<option value="%s"%s>%s</option>', esc2(value, attribute = TRUE),
                                          ifelse(value == by, " selected", ""), esc2(label))
    sel <- sprintf(paste0(.t('<div class="mxby"><label for="mx_by">Spalten</label>'),
                          .t('<select id="mx_by" class="form-select form-select-sm"><option value="">Dokumente</option>%s</select>%s</div>')),
                   paste(c(if (length(vars)) opt(vars, sprintf(.t("Fallvergleich: %s"), vars)),
                           if (ncase) opt("@case", .t("F\u00e4lle")),
                           if (length(cvars)) opt(paste0("@case:", cvars), sprintf(.t("Fallvariable: %s"), cvars))), collapse = ""),
                   if (length(vars) == 0 && ncase == 0) .t('<span class="jq-sub">Fallvergleich: erst Variablen an Dokumenten setzen</span>') else "")
    if (nzchar(by)) {
      unit <- if (startsWith(by, "@case")) "case" else "document"
      var <- if (unit == "case") { v <- sub("^@case:?", "", by); if (nzchar(v)) v else NULL } else by
      cm <- qda_case_matrix(var, unit = unit)
      by <- var %||% .t("Fall")
      gl <- .case_matrix_value_columns(cm)                 # audit A-10 / F-5
      groups <- gl$cols
      nd <- attr(cm, "n_units")
      nlab <- if (unit == "case") ifelse(nd[groups] == 1, .t(" Fall)"), .t(" F\u00e4lle)")) else .t(' Dok.)')
      maxn <- max(1, as.matrix(cm[, groups, drop = FALSE]))
      head <- paste0('<tr><th>Code \\ ', esc2(by), '</th>',
                     paste0('<th>', esc2(gl$labels), if (unit == "case" && is.null(var)) "" else paste0(' <span class="jq-sub">(', nd[groups], nlab, '</span>'),
                            '</th>', collapse = ""),
                     '</tr>')
      body <- vapply(seq_len(nrow(tr)), function(i) {
        cells <- vapply(groups, function(g) {
          n <- cm[[g]][i]
          bg <- if (n > 0) sprintf(' style="background:rgba(44,111,187,%s)"', round(0.12 + 0.55 * n / maxn, 2)) else ""
          sprintf('<td class="mxcell nolink"%s>%s</td>', bg, if (n > 0) n else "")
        }, character(1))
        sub <- tr$depth[i] > 1L
        sprintf('<tr data-mxrow="%d" data-anc="%s"%s><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s%s</td>%s</tr>',
                tr$id[i], paste(anc_of(tr$id[i]), collapse = " "), if (sub) "" else ' class="mxtop"', tr$id[i],
                0.3 + 0.9 * (tr$depth[i] - 1L), if (sub) " sub" else "", esc2(tr$root_color[i]), esc2(tr$label[i]),
                if (tr$has_children[i]) ' <span class="jq-sub">\u03a3</span>' else "", paste0(cells, collapse = ""))
      }, character(1))
      return(shiny::HTML(paste0(sel, '<table class="mx">', head, paste0(body, collapse = ""), "</table>",
                                .t('<p class="jq-sub mxnote">Codings je Gruppe; Codes z\u00e4hlen ihre Subcodes mit.</p>'))))
    }
    cod <- DBI::dbGetQuery(qda_con(), "SELECT code_id, source_id, COUNT(*) AS n FROM codings GROUP BY code_id, source_id")
    own <- matrix(0L, nrow = nrow(tr), ncol = nrow(sources),
                  dimnames = list(as.character(tr$id), as.character(sources$id)))
    if (nrow(cod) > 0) {
      ok <- as.character(cod$code_id) %in% rownames(own) & as.character(cod$source_id) %in% colnames(own)
      own[cbind(as.character(cod$code_id[ok]), as.character(cod$source_id[ok]))] <- cod$n[ok]
    }
    cnt <- own
    for (i in seq_len(nrow(tr))) {
      if (tr$has_children[i]) {
        ids <- as.character(.code_descendants(tr, tr$id[i]))
        cnt[i, ] <- colSums(own[ids, , drop = FALSE])
      }
    }
    maxn <- max(cnt, 1L)
    head <- paste0(.t('<tr><th>Code \\ Dokument</th>'),
                   paste0('<th>', esc2(sources$name), '</th>', collapse = ""), "<th>SUM</th></tr>")
    # all cells at once (matrix of strings), then one string per row -- with
    # 150 documents x 40 codes the per-cell loop took noticeable time
    # Heatmap: opacity 0.12..0.67 -- stronger would push the number in the
    # cell (light and dark) below the WCAG contrast of 4.5:1
    bg <- ifelse(cnt > 0, sprintf(' style="background:rgba(44,111,187,%s)"', round(0.12 + 0.55 * cnt / maxn, 2)), "")
    # tooltip: the same two numbers as the code tree ("own n, with subcodes N")
    tip <- ifelse(rep(tr$has_children, times = ncol(cnt)),
                  sprintf(.t("eigene %d \u00b7 mit Subcodes %d"), as.vector(own), as.vector(cnt)),
                  sprintf(.t("%d Codings"), as.vector(cnt)))
    cell_m <- matrix(sprintf('<td class="mxcell" data-mxcode="%d" data-mxsrc="%d"%s title="%s">%s</td>',
                             rep(tr$id, times = ncol(cnt)), rep(sources$id, each = nrow(cnt)), bg, tip,
                             ifelse(cnt > 0, cnt, "")), nrow = nrow(cnt))
    row_cells <- apply(cell_m, 1, paste0, collapse = "")
    body_rows <- vapply(seq_len(nrow(tr)), function(i) {
      cells <- row_cells[i]
      sub <- tr$depth[i] > 1L
      sprintf('<tr data-mxrow="%d" data-anc="%s"%s><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s%s</td>%s<td><b>%d</b></td></tr>',
              tr$id[i], paste(anc_of(tr$id[i]), collapse = " "), if (sub) "" else ' class="mxtop"',
              tr$id[i], 0.3 + 0.9 * (tr$depth[i] - 1L), if (sub) " sub" else "",
              esc2(tr$root_color[i]), esc2(tr$label[i]),
              if (tr$has_children[i]) ' <span class="jq-sub">\u03a3</span>' else "",
              paste0(cells, collapse = ""), as.integer(sum(cnt[i, ])))
    }, character(1))
    top <- tr$depth == 1L
    colsums <- vapply(seq_len(nrow(sources)), function(j) as.integer(sum(cnt[top, j])), integer(1))
    foot <- sprintf('<tr class="sumrow"><td>SUM</td>%s<td>%d</td></tr>',
                    paste0("<td>", colsums, "</td>", collapse = ""), as.integer(sum(cnt[top, ])))
    shiny::HTML(paste0(sel, '<table class="mx">', head, paste0(body_rows, collapse = ""), foot, "</table>",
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
    cod <- DBI::dbGetQuery(qda_con(), "SELECT code_id, source_id, COUNT(*) AS n FROM codings GROUP BY code_id, source_id")
    has_sum <- qda_summaries()
    has_keys <- if (nrow(has_sum)) paste(has_sum$code_id, has_sum$source_id, sep = "_") else character()
    esc2 <- htmltools::htmlEscape
    codes <- .code_tree(codes)
    head <- paste0(.t('<tr><th>Code \\ Dokument</th>'),
                   paste0("<th>", esc2(substr(sources$name, 1, 12)), "</th>", collapse = ""), "</tr>")
    # counts as a matrix (one lookup instead of scanning all codings per
    # cell), cells built at once
    cnt <- matrix(0L, nrow(codes), nrow(sources))
    if (nrow(cod)) {
      i <- match(cod$code_id, codes$id); j <- match(cod$source_id, sources$id)
      ok <- !is.na(i) & !is.na(j); cnt[cbind(i[ok], j[ok])] <- cod$n[ok]
    }
    # a cell shows whether its summary is written (pencil; the start of the
    # text on hover), the number of codings only small and grey: the grid is
    # for summarising (Kuckartz), the code matrix is for counting. The number
    # counts the codings of this code only, not of its subcodes.
    ci <- rep(codes$id, times = nrow(sources)); sj <- rep(sources$id, each = nrow(codes))
    key <- paste(ci, sj, sep = "_"); has <- key %in% has_keys
    stxt <- if (nrow(has_sum)) has_sum$text_[match(key, has_keys)] else rep(NA_character_, length(key))
    stxt <- ifelse(is.na(stxt), "", gsub("\\s+", " ", stxt))
    stxt <- ifelse(nchar(stxt) > 120, paste0(substr(stxt, 1, 119), "\u2026"), stxt)
    n <- as.vector(cnt)
    ntip <- sprintf(.t("%d direkte Codings (ohne Subcodes)"), n)
    tip <- ifelse(has, paste0("\u270e ", stxt, " \u00b7 ", ntip), ntip)
    cell_m <- matrix(sprintf('<td class="%s" data-sumcode="%d" data-sumsrc="%d" title="%s">%s%s</td>',
                             ifelse(has, "sumcell has", "sumcell"), ci, sj, esc2(tip, attribute = TRUE),
                             ifelse(has, sprintf('<span class="sumpen" aria-label="%s">\u270e</span>', esc2(.t("Zusammenfassung geschrieben"), attribute = TRUE)), ""),
                             ifelse(n > 0, sprintf('<span class="sumn">%d</span>', n), "")),
                     nrow = nrow(codes))
    row_cells <- apply(cell_m, 1, paste0, collapse = "")
    body_rows <- vapply(seq_len(nrow(codes)), function(i) {
      cells <- row_cells[i]
      sprintf('<tr><td class="rowlab" data-selcode="%d" style="padding-left:%.1frem"><span class="swatch%s" style="--c:%s"></span> %s</td>%s</tr>',
              codes$id[i], 0.3 + 0.9 * (codes$depth[i] - 1L), if (codes$depth[i] > 1L) " sub" else "",
              esc2(codes$root_color[i]), esc2(codes$label[i]), paste0(cells, collapse = ""))
    }, character(1))
    shiny::HTML(paste0('<table class="mx sumgrid">', head, paste0(body_rows, collapse = ""), "</table>",
                       .t('<p class="jq-sub mxnote">\u270e = Zusammenfassung geschrieben (Text beim Dar\u00fcberfahren) \u00b7 kleine Zahl = direkte Codings dieses Codes, ohne Subcodes. Zum Z\u00e4hlen: Code-Matrix.</p>')))
  })
  shiny::observeEvent(input$sum_cell, {
    rv$sum_cell <- list(code = input$sum_cell$code, source = input$sum_cell$source)
    s <- qda_summaries()
    row <- s[s$code_id == rv$sum_cell$code & s$source_id == rv$sum_cell$source, , drop = FALSE]
    rv$sum_text_val <- if (nrow(row)) row$text_[1] else ""
  })
  output$sum_detail <- shiny::renderUI({
    rv$tick
    sc <- rv$sum_cell
    if (is.null(sc)) {
      return(shiny::tags$div(class = "jq-hint", .t("Eine Zelle im Summary-Grid anklicken \u2026")))
    }
    codes <- qda_codes(); sources <- qda_sources()
    clab <- codes$label[codes$id == sc$code]; slab <- sources$name[sources$id == sc$source]
    # the code or document may be gone in the meantime (deleted, Ctrl+Z):
    # then there is nothing to summarise (stress test ST-11)
    if (length(clab) != 1 || length(slab) != 1) {
      return(shiny::tags$div(class = "jq-hint", .t("Eine Zelle im Summary-Grid anklicken \u2026")))
    }
    segs <- qda_codings()
    segs <- segs[segs$code_id == sc$code & segs$source_id == sc$source, , drop = FALSE]
    seg_rows <- if (nrow(segs) == 0) .t('<div class="jq-hint">keine codierten Stellen</div>') else {
      paste(vapply(seq_len(nrow(segs)), function(i) {
        snippet <- if (nchar(segs$text[i]) > 70) paste0(substr(segs$text[i], 1, 70), "...") else segs$text[i]
        sprintf('<div class="segrow" data-goto="%d"><span class="snippet">#%d (%d-%d) %s</span></div>',
                segs$id[i], segs$id[i], segs$start[i], segs$end[i], esc(snippet))
      }, character(1)), collapse = "")
    }
    shiny::div(
      shiny::tags$b(sprintf(.t("Zelle: %s \u00d7 %s \u00b7 codierte Stellen: %d"), clab, slab, nrow(segs))),
      shiny::div(class = "sumdetail-segs", shiny::HTML(seg_rows)),
      shiny::textAreaInput("sum_text", .t("Zusammenfassung (wird gespeichert)"), rows = 3, value = rv$sum_text_val %||% ""),
      shiny::actionButton("sum_save_btn", .t("Zusammenfassung speichern"), icon = .jq_ico("floppy-disk"), class = "btn-sm btn-primary")
    )
  })
  shiny::observeEvent(input$sum_save_btn, {
    shiny::req(rv$sum_cell)
    txt <- input$sum_text %||% ""
    n_before <- qda_history()$n_undo
    # an error here must not end the session (stress test ST-11: the code
    # was deleted while the cell was open) -> message instead
    ok <- tryCatch({ qda_summary_set(rv$sum_cell$code, rv$sum_cell$source, txt); TRUE },
                   error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); FALSE })
    if (!ok) { rv$sum_cell <- NULL; bump(); return() }
    rv$sum_text_val <- txt
    bump()
    # unchanged text is no step any more (ST-16): then no "saved" hint, as for memos (ST-6)
    if (qda_history()$n_undo > n_before) {
      shiny::showNotification(.t("Zusammenfassung gespeichert (Audit-Trail)."), type = "message")
    }
  })
}
