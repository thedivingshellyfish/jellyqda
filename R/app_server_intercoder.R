# jellyqda :: app_server_intercoder.R -- part of the Shiny server of qda_app()
#
# Server part intercoder agreement: the tab "Intercoder" in the analysis
# window (blind copy for the second coder, comparison with the second
# coder's project file, table per code, list of disagreements with "show"
# and "take over"). The statistics come from R/intercoder.R (qda_intercoder),
# R/intercoder_diff.R and R/intercoder_adopt.R; number formatting from
# R/intercoder_stats.R. The report section is in R/report_intercoder.R.
#
# Called once per session from .jellyqda_server() (R/app_server.R) with
#   input, output, session, rv (reactive state), shared (helpers).

#' The tab panel inside the analysis window (R/app_server_analysis.R).
#' @noRd
.ic_tab_ui <- function() {
  # in: input id, label, choices; out: a plain (not selectize) select box
  select_box <- function(id, label, choices) shiny::selectInput(id, label, choices, selectize = FALSE)
  # in: step number, title, content; out: one numbered step of the workflow
  step_box <- function(step_number, title, ...) shiny::div(class = "icstep", shiny::span(class = "icnum", step_number),
                                                           shiny::div(shiny::strong(title), ...))
  shiny::tabPanel(.t("Intercoder"), value = "intercoder",
    shiny::div(class = "icsteps",
      step_box("1", .t("Blind-Kopie weitergeben"),
        shiny::p(class = "jq-sub", .t("Gleiche Dokumente, Segmente und Code-System mit Kodierleitfaden \u2013 aber ohne Ihre Codings.")),
        shiny::downloadButton("ic_copy", .t("Blind-Kopie herunterladen"), class = "btn-sm btn-outline-secondary")),
      step_box("2", .t("Unabh\u00e4ngig kodieren"),
        shiny::p(class = "jq-sub", .t("Die zweite Person \u00f6ffnet die Kopie in jellyqda (qda_open(), qda_app()) und kodiert, ohne Ihre Codings zu sehen."))),
      step_box("3", .t("Vergleichen"),
        shiny::p(class = "jq-sub", .t("Projektdatei der zweiten Person w\u00e4hlen. Sie wird nur gelesen, nie ver\u00e4ndert.")),
        shiny::fileInput("ic_file", NULL, accept = ".jellyqda", buttonLabel = .t("Datei w\u00e4hlen\u2026"),
                         placeholder = .t("keine Datei gew\u00e4hlt")))),
    shiny::div(class = "anfilters",
      select_box("ic_unit", .t("Analyseeinheit"),
          stats::setNames(c("segment", "document"), .t(c("Segmente", "Dokumente")))),
      select_box("ic_level", .t("Kategorien"),
          stats::setNames(c("code", "top"), .t(c("jeder Code und Subcode", "Code-Familien (Code mit Subcodes)")))),
      shiny::downloadButton("ic_csv", .t("Tabelle f\u00fcr Excel (CSV)"), class = "btn-sm btn-outline-secondary")),
    shiny::uiOutput("ic_result"))
}

# intercoder tab
#' @noRd
.srv_intercoder <- function(input, output, session, rv, shared) {
  bump <- shared$bump; esc <- shared$esc
  # project files of a second coder can be larger than shiny's 5 MB default
  old_options <- options(shiny.maxRequestSize = max(getOption("shiny.maxRequestSize", 5 * 1024^2), 1024^3))
  session$onSessionEnded(function() options(old_options))

  rv$ic <- NULL          # list(path, name) of the uploaded file
  rv$ic_res <- NULL      # list(stats, diff, consensus)

  output$ic_copy <- shiny::downloadHandler(
    filename = function() paste0(sub("\\.jellyqda$", "", basename(project_path())), "_blind.jellyqda"),
    content = function(file) {
      copy_path <- file.path(tempfile("jqcopy"), "copy.jellyqda")
      qda_intercoder_copy(copy_path)
      file.copy(copy_path, file, overwrite = TRUE)
      unlink(dirname(copy_path), recursive = TRUE)
      bump()
    })

  # out: the names of coder A (this project) and B (the uploaded file)
  coder_names <- function() c(sub("\\.jellyqda$", "", basename(project_path()), ignore.case = TRUE),
                              sub("\\.jellyqda$", "", rv$ic$name, ignore.case = TRUE))
  # in: log = record the result in the audit trail?; out: list(stats, diff,
  # unit, level), list(error) on failure, or NULL without an uploaded file
  compute_result <- function(log) {
    if (is.null(rv$ic)) return(NULL)
    unit <- input$ic_unit %||% "segment"; level <- input$ic_level %||% "code"
    tryCatch({
      ic_stats <- qda_intercoder(rv$ic$path, unit = unit, level = level, coders = coder_names(), log = log)
      diff_table <- qda_intercoder_diff(rv$ic$path, unit = unit, level = level, coders = coder_names())
      list(stats = ic_stats, diff = diff_table, unit = unit, level = level)
    }, error = function(e) list(error = conditionMessage(e)))
  }
  # a new file or new settings: compute and record in the audit trail (the
  # independent result, before any consensus); after taking over codings the
  # numbers are recomputed WITHOUT a new audit-trail entry
  shiny::observeEvent(input$ic_file, {
    upload <- input$ic_file
    rv$ic <- list(path = upload$datapath[1], name = upload$name[1])
    result <- compute_result(log = TRUE); if (!is.null(result)) result$consensus <- FALSE
    rv$ic_res <- result; bump()
  })
  shiny::observeEvent(list(input$ic_unit, input$ic_level), {
    if (is.null(rv$ic)) return()
    # after a consensus step the numbers are no longer independent: show them,
    # but do not record them
    is_consensus <- isTRUE(rv$ic_res$consensus)
    result <- compute_result(log = !is_consensus); if (!is.null(result)) result$consensus <- is_consensus
    rv$ic_res <- result; bump()
  }, ignoreInit = TRUE)

  shiny::observeEvent(input$ic_adopt, {
    adopt_request <- input$ic_adopt
    if (is.null(rv$ic)) return()
    result <- tryCatch(qda_intercoder_adopt(rv$ic$path, as.integer(adopt_request$src),
                                            as.integer(adopt_request$start), as.integer(adopt_request$end),
                                            adopt_request$code, level = rv$ic_res$level %||% "code"),
                       error = function(e) { shiny::showNotification(conditionMessage(e), type = "warning"); NULL })
    if (is.null(result)) return()
    shiny::showNotification(sprintf(.t("%d Coding(s) \u00fcbernommen (Strg+Z macht es r\u00fcckg\u00e4ngig)."), nrow(result)),
                            type = "message")
    new_result <- compute_result(log = FALSE); if (!is.null(new_result)) new_result$consensus <- TRUE
    rv$ic_res <- new_result; bump()
  })

  output$ic_result <- shiny::renderUI({
    result <- rv$ic_res
    if (is.null(result)) return(shiny::div(class = "jq-hint",
      .t("Noch kein Vergleich. W\u00e4hlen Sie in Schritt 3 die Projektdatei der zweiten Person.")))
    if (!is.null(result$error)) return(shiny::div(class = "jq-hint ic-error", result$error))
    ic_stats <- result$stats; info <- attr(ic_stats, "info"); overall <- ic_stats[ic_stats$scope == "overall", ]
    per_code <- ic_stats[ic_stats$scope == "code", ]
    if (length(info$documents) == 0) return(shiny::div(class = "jq-hint ic-error",
      .t("Keine gemeinsamen Dokumente: Die Texte der beiden Projekte sind verschieden. Hat die zweite Person eine Blind-Kopie dieses Projekts kodiert?")))
    code_tree <- .code_tree(qda_codes()); code_tree$path <- .code_paths(code_tree)
    # in: code paths; out: the colour of their code family (grey if unknown here)
    col_of <- function(code_path) {
      path_index <- match(code_path, code_tree$path)
      ifelse(is.na(path_index), "#999999", code_tree$root_color[path_index])
    }
    # in: code paths; out: the paths with " \u203a " between the levels
    path_label <- function(code_path) gsub(" / ", " \u203a ", code_path, fixed = TRUE)
    unit_label <- if (result$unit == "segment") .t("Segmente") else .t("Dokumente")
    if (.lang() == "en") unit_label <- tolower(unit_label)
    # in: shares (0..1); out: percentages as text, e.g. "85,0 %"
    pct <- function(share) paste0(.ic_num(100 * share, 1), " %")

    header_html <- sprintf(.t('<p class="jq-sub">Verglichen: <b>%s</b> (A) mit <b>%s</b> (B) \u00b7 %d Dokument(e) \u00b7 %d %s als Analyseeinheit</p>'),
                    esc(info$coder_a), esc(info$coder_b), length(info$documents), overall$units, unit_label)
    warning_lines <- character()
    if (length(info$missing_documents)) warning_lines <- c(warning_lines, sprintf(.t("Nicht verglichen (Text in B anders oder fehlt): %s"),
                                                                 esc(paste(info$missing_documents, collapse = ", "))))
    only_b <- per_code$code[!per_code$in_a]
    if (length(only_b)) warning_lines <- c(warning_lines, sprintf(.t("Codes nur bei B (nicht in diesem Projekt): %s"),
                                                esc(paste(path_label(only_b), collapse = ", "))))
    if (isTRUE(result$consensus)) warning_lines <- c(warning_lines, .t("Werte nach \u00dcbernahme von Codings (Konsens). Im Protokoll und Bericht steht das unabh\u00e4ngige Ergebnis."))
    warn_html <- if (length(warning_lines)) paste0('<ul class="icwarn">', paste0("<li>", warning_lines, "</li>", collapse = ""), "</ul>") else ""

    # in: shown value, label, subtitle, css class; out: HTML of one key-figure card
    card <- function(value, label, subtitle, css_class = "")
      sprintf('<div class="iccard %s"><b>%s</b><span>%s</span><small>%s</small></div>',
              css_class, value, label, subtitle)
    # shown values rounded exactly from the counts (.ic_exact, R/intercoder_stats.R),
    # the same as in the audit trail and the report
    overall_exact <- .ic_exact(overall$both, overall$only_a, overall$only_b, overall$neither)
    per_code_exact <- .ic_exact(per_code$both, per_code$only_a, per_code$only_b, per_code$neither)
    cards <- paste0('<div class="iccards">',
      card(.ic_num(overall_exact$kappa), .t("Cohens Kappa"), esc(.ic_na(overall$rating)), .ic_class(overall_exact$kappa)),
      card(pct(overall_exact$agreement), .t("\u00dcbereinstimmung"),
           sprintf(.t("%d von %d Entscheidungen"), overall$both + overall$neither,
                   overall$both + overall$neither + overall$only_a + overall$only_b)),
      card(.ic_num(overall_exact$alpha), .t("Krippendorffs Alpha"), .t("ab 0,80 zuverl\u00e4ssig"), .ic_class_alpha(overall_exact$alpha)),
      card(.ic_num(overall_exact$kappa_bp), .t("Brennan & Prediger"), .t("robust bei seltenen Codes")),
      card(.ic_num(overall$mean_kappa), .t("Mittleres Kappa"), sprintf(.t("\u00fcber %d Codes"), sum(!is.na(per_code$kappa)))),
      "</div>")

    # bar width from the shown value, so bar, number and colour agree
    # in: one kappa; out: HTML of its bar ("" for NA)
    kappa_bar <- function(kappa) if (is.na(kappa)) "" else sprintf('<span class="icbar %s" style="width:%.0f%%"></span>',
                                                                   .ic_class(kappa), 100 * max(0, .ic_shown(kappa)))
    rows <- vapply(seq_len(nrow(per_code)), function(i) {
      code_row <- per_code[i, ]
      code_row$agreement <- per_code_exact$agreement[i]; code_row$kappa <- per_code_exact$kappa[i]
      code_row$alpha <- per_code_exact$alpha[i]
      sprintf('<tr><td><span class="swatch" style="--c:%s"></span> %s</td><td class="num">%d</td><td class="num">%d</td><td class="num">%d</td><td class="num">%s</td><td class="num %s"><b>%s</b></td><td class="icbarcell">%s</td><td class="num">%s</td><td>%s</td></tr>',
              esc(col_of(code_row$code)), esc(path_label(code_row$code)),
              code_row$both, code_row$only_a, code_row$only_b, pct(code_row$agreement),
              .ic_class(code_row$kappa), .ic_num(code_row$kappa), kappa_bar(code_row$kappa),
              .ic_num(code_row$alpha), esc(.ic_na(code_row$rating)))
    }, character(1))
    table_html <- paste0(sprintf(.t('<table class="antable ictable"><thead><tr><th>Code</th><th>beide</th><th>nur %s</th><th>nur %s</th><th>\u00dcbereinst.</th><th>Kappa</th><th></th><th>Alpha</th><th>Bewertung</th></tr></thead><tbody>'),
                          esc(info$coder_a), esc(info$coder_b)),
                  paste(rows, collapse = ""), "</tbody></table>",
                  .t('<p class="jq-sub">Bewertung nach Landis &amp; Koch (1977): unter 0 schlecht \u00b7 bis 0,20 etwas \u00b7 bis 0,40 ausreichend \u00b7 bis 0,60 mittelm\u00e4\u00dfig \u00b7 bis 0,80 substanziell \u00b7 dar\u00fcber fast vollkommen. Kappa \u201e\u2013\u201c = nicht berechenbar (Code nur von einer Seite und dort \u00fcberall bzw. nie vergeben).</p>'))

    diff_table <- result$diff
    shown <- utils::head(diff_table, 200)
    # in: texts, max_chars; out: one-line texts cut to max_chars, "..." where cut
    shorten <- function(text, max_chars = 220) {
      text <- gsub("\\s+", " ", text)
      ifelse(nchar(text) > max_chars, paste0(substr(text, 1, max_chars), "\u2026"), text)
    }
    diff_rows <- if (nrow(shown) == 0) "" else vapply(seq_len(nrow(shown)), function(i) {
      diff_row <- shown[i, ]
      where <- if (is.na(diff_row$segment)) esc(diff_row$source) else sprintf("%s<br><span class=\"jq-sub\">Seg %d</span>", esc(diff_row$source), diff_row$segment)
      adopt <- if (diff_row$coded_by == "B" && diff_row$b_codings > 0) sprintf(
        '<button class="btn btn-sm btn-outline-primary" data-icadopt="1" data-src="%d" data-start="%d" data-end="%d" data-code="%s" title="%s">%s</button>',
        diff_row$source_id, diff_row$start, diff_row$end, esc(diff_row$code, attribute = TRUE),
        esc(sprintf(.t("Coding von %s in dieses Projekt \u00fcbernehmen"), info$coder_b), attribute = TRUE), .t("\u00dcbernehmen")) else ""
      sprintf('<tr><td class="kref">%s</td><td><span class="swatch" style="--c:%s"></span> %s</td><td><span class="icwho %s">%s</span></td><td class="mtext">%s</td><td class="icbtns"><button class="btn btn-sm btn-outline-secondary" data-icgoto="1" data-src="%d" data-pos="%d">%s</button> %s</td></tr>',
              where, esc(col_of(diff_row$code)), esc(path_label(diff_row$code)),
              if (diff_row$coded_by == "A") "a" else "b",
              esc(sprintf(.t("nur %s"), diff_row$coder)), esc(shorten(diff_row$text)), diff_row$source_id, diff_row$start, .t("Zeigen"), adopt)
    }, character(1))
    diff_html <- if (nrow(diff_table) == 0) paste0('<div class="jq-hint">', .t("Keine Abweichungen \u2013 beide haben alle Einheiten gleich kodiert."), "</div>") else
      paste0(sprintf(.t('<p class="jq-sub">%d Abweichung(en)%s. Grundlage f\u00fcr die Konsens-Diskussion: \u201eZeigen\u201c springt zur Stelle, \u201e\u00dcbernehmen\u201c kopiert das Coding von B (Strg+Z macht es r\u00fcckg\u00e4ngig).</p>'),
                     nrow(diff_table), if (nrow(diff_table) > 200) .t(" (die ersten 200 gezeigt)") else ""),
             '<table class="antable icdiff"><tbody>', paste(diff_rows, collapse = ""), "</tbody></table>")

    shiny::HTML(paste0(header_html, warn_html, cards, table_html,
                       "<h6 class=\"ich\">", .t("Abweichungen"), "</h6>", diff_html))
  })

  output$ic_csv <- shiny::downloadHandler(
    filename = function() paste0("intercoder_", format(Sys.time(), "%Y%m%d-%H%M"), ".csv"),
    content = function(file) {
      ic_stats <- rv$ic_res$stats
      if (is.null(ic_stats)) ic_stats <- tibble::tibble(scope = character())
      csv_table <- as.data.frame(ic_stats)
      csv_table$in_a <- NULL; csv_table$in_b <- NULL
      readr::write_excel_csv2(csv_table, file)
    })
}
