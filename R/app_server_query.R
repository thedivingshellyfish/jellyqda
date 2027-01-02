# jellyqda :: app_server_query.R -- part of the Shiny server of qda_app()
#
# Server part code query: the tab "Abfrage" in the analysis window. Three
# fields -- all of these codes (AND), at least one (OR), none (NOT) -- plus a
# filter on document variables; the hits are listed with "Zeigen" (jump to
# the passage, handled in inst/app/www/js/18-visuals.js), can be saved as a
# code and downloaded as CSV. The query itself: R/query.R.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

#' The tab panel inside the analysis window (R/app_server_analysis.R).
#' @noRd
.query_tab_ui <- function() {
  categories <- .code_categories()
  codes <- stats::setNames(categories$path, paste0(strrep("\u00a0\u00a0", categories$depth - 1L),
                                                   gsub(" / ", " \u203a ", categories$path, fixed = TRUE)))
  source_vars <- .all_source_vars()
  var_options <- sort(unique(unlist(lapply(source_vars, function(vars_of_source)
    if (length(vars_of_source)) paste0(names(vars_of_source), " = ", vars_of_source)), use.names = FALSE)))
  # in: input id, label, choices, placeholder; out: a multiple selectize input
  multi_select <- function(id, label, choices, placeholder)
    shiny::selectizeInput(id, label, choices, multiple = TRUE, options = list(placeholder = placeholder))
  shiny::tabPanel(.t("Abfrage"), value = "query",
    shiny::p(class = "jq-sub", .t("Welche Stellen enthalten bestimmte Codes zusammen? Z. B. \u201eBelastung UND F\u00fchrung im selben Segment, aber NICHT Familie\u201c \u2013 auf Wunsch nur bei Dokumenten mit bestimmten Variablen.")),
    shiny::div(class = "qgrid",
      multi_select("q_all", .t("Alle diese Codes (UND)"), codes, .t("Codes w\u00e4hlen \u2026")),
      multi_select("q_any", .t("Mindestens einer (ODER)"), codes, .t("Codes w\u00e4hlen \u2026")),
      multi_select("q_none", .t("Keiner dieser Codes (NICHT)"), codes, .t("Codes w\u00e4hlen \u2026")),
      multi_select("q_vars", .t("Nur Dokumente mit"), var_options,
            if (length(var_options)) .t("Variable = Wert \u2026") else .t("noch keine Variablen"))),
    shiny::div(class = "anfilters",
      shiny::selectInput("q_unit", .t("Gemeinsam hei\u00dft"), selectize = FALSE,
        stats::setNames(c("segment", "document"), .t(c("im selben Segment", "im selben Dokument")))),
      shiny::checkboxInput("q_sub", .t("Subcodes z\u00e4hlen mit"), TRUE)),
    shiny::uiOutput("q_result"),
    shiny::div(class = "qsave",
      shiny::textInput("q_code", NULL, placeholder = .t("Name f\u00fcr einen neuen oder vorhandenen Code")),
      shiny::actionButton("q_save", .t("Treffer als Code speichern"), class = "btn-sm btn-outline-primary"),
      shiny::downloadButton("q_csv", .t("Tabelle f\u00fcr Excel (CSV)"), class = "btn-sm btn-outline-secondary")))
}

# code query tab
#' @noRd
.srv_query <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc
  # "key = value" chips -> list(key = c(values)); several values of one
  # variable mean OR, different variables mean AND; in: chip values;
  # out: that list, or NULL without chips
  vars_of <- function(chip_values) {
    if (!length(chip_values)) return(NULL)
    # looked up, not split at the first " = ": the name can hold it, too, e.g. a
    # survey question with its scale, "Stress (1 = low, 5 = high)" (F-33)
    source_vars <- .all_source_vars()
    all_names <- unlist(lapply(source_vars, names), use.names = FALSE)
    all_values <- unlist(source_vars, use.names = FALSE)
    row <- match(chip_values, paste0(all_names, " = ", all_values))
    # a value that is gone by now: split, so that the filter finds nothing
    key_value <- strsplit(chip_values, " = ", fixed = TRUE)
    first <- vapply(key_value, `[`, character(1), 1)
    rest <- vapply(key_value, function(pair) paste(pair[-1], collapse = " = "), character(1))
    split(ifelse(is.na(row), rest, all_values[row]), ifelse(is.na(row), first, all_names[row]))
  }
  # the hits of the query (qda_query()), NULL without AND/OR codes, or an
  # empty list with attribute "error"
  hits <- shiny::reactive({
    rv$tick
    if (!length(input$q_all) && !length(input$q_any)) return(NULL)
    tryCatch(qda_query(all = input$q_all, any = input$q_any, none = input$q_none,
                       vars = vars_of(input$q_vars), unit = input$q_unit %||% "segment",
                       subcodes = isTRUE(input$q_sub %||% TRUE)),
             error = function(e) structure(list(), error = conditionMessage(e)))
  })
  output$q_result <- shiny::renderUI({
    hit_table <- hits()
    if (is.null(hit_table)) return(shiny::div(class = "jq-hint", .t("Mindestens einen Code bei UND oder ODER w\u00e4hlen.")))
    if (!is.null(attr(hit_table, "error"))) return(shiny::div(class = "jq-hint ic-error", attr(hit_table, "error")))
    info <- attr(hit_table, "info")
    unit_label <- if (identical(info$unit, "document")) .t("Dokumente") else .t("Segmente")
    if (.lang() == "en") unit_label <- tolower(unit_label)
    header_html <- sprintf(.t('<p class="jq-sub"><b>%d Treffer</b> in %d Dokument(en) \u00b7 durchsucht: %d %s in %d Dokument(en)</p>'),
                    nrow(hit_table), length(unique(hit_table$source_id)), info$units, unit_label, info$documents)
    if (nrow(hit_table) == 0) return(shiny::HTML(paste0(header_html, '<div class="jq-hint">', .t("Keine Stelle erf\u00fcllt diese Abfrage."), "</div>")))
    shown <- utils::head(hit_table, 200)
    where <- ifelse(is.na(shown$segment), esc(shown$source),
                    sprintf('%s<br><span class="jq-sub">Seg %s</span>', esc(shown$source), shown$segment))
    # from the list, not from the text in `codes`: a code name can hold ", " (F-35)
    chips <- vapply(utils::head(info$present, 200), function(code_list)
      paste(sprintf('<span class="qchip">%s</span>', esc(gsub(" / ", " \u203a ", code_list, fixed = TRUE))), collapse = " "), character(1))
    rows <- sprintf('<tr><td class="kref">%s</td><td class="mtext">%s<div class="qchips">%s</div></td><td class="icbtns"><button class="btn btn-sm btn-outline-secondary" data-jump="1" data-src="%d" data-pos="%d">%s</button></td></tr>',
                    where, esc(.shorten(shown$text, 260, squish = TRUE)), chips, shown$source_id, shown$start, .t("Zeigen"))
    shiny::HTML(paste0(header_html, if (nrow(hit_table) > 200) .t('<p class="jq-sub">Die ersten 200 Treffer sind gezeigt; die CSV-Tabelle enth\u00e4lt alle.</p>') else "",
                       '<div class="vizpairs"><table class="antable icdiff"><tbody>', paste(rows, collapse = ""), "</tbody></table></div>"))
  })
  shiny::observeEvent(input$q_save, {
    hit_table <- hits(); name <- trimws(input$q_code %||% "")
    if (is.null(hit_table) || !is.null(attr(hit_table, "error")) || nrow(hit_table) == 0) {
      shiny::showNotification(.t("Keine Treffer zum Speichern."), type = "warning"); return()
    }
    if (!nzchar(name)) { shiny::showNotification(.t("Bitte einen Namen f\u00fcr den Code eingeben."), type = "warning"); return() }
    result <- tryCatch(qda_query_to_code(hit_table, name),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "error"); NULL })
    if (is.null(result)) return()
    bump()
    if (nrow(result) == 0) {   # no step, so no hint to Ctrl+Z: it would undo an older action (F-32)
      shiny::showNotification(.t("Nichts Neues zu codieren (alle Stellen haben diesen Code schon)."), type = "message")
      return()
    }
    shiny::showNotification(sprintf(.t("%d Stelle(n) mit \u201e%s\u201c codiert (Strg+Z macht es r\u00fcckg\u00e4ngig)."), nrow(result), name), type = "message")
  })
  output$q_csv <- shiny::downloadHandler(
    filename = function() paste0("query_", format(Sys.time(), "%Y%m%d-%H%M"), ".csv"),
    content = function(file) {
      hit_table <- hits()
      csv_table <- if (is.null(hit_table) || !is.null(attr(hit_table, "error"))) data.frame(source = character())
                   else as.data.frame(hit_table)
      readr::write_excel_csv2(csv_table, file)
    })
}
