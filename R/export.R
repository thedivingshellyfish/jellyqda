# jellyqda :: export.R -- qda_export(): CSV/XLSX/DOCX exports + standalone
# HTML report (.report_html(), reuses .render_doc_html() from render.R).
# The app writes to exports/ next to the project file; every export is logged.

# Export ---------------------------------------------------------------------

#' Export segments, codebook, codings or the audit trail
#'
#' Writes files into the folder `path`. The app writes into `exports/` next to
#' the project file.
#'
#' * `"segments"`: all codings with extracted text -- CSV, plus `.xlsx` if the
#'   `writexl` package is installed
#' * `"codings"`: raw codings table -- CSV
#' * `"codebook"`: the code tree -- CSV and `.docx` (via officer)
#' * `"audit"`: the full events audit trail -- CSV
#' * `"cases"`: the cases with their variables and members (documents or
#'   passages) -- CSV, one row per member (see [qda_cases()])
#' * `"report"`: a standalone HTML report -- all documents with colored coding
#'   marks, the codebook, all memos and project statistics
#' * `"qdpx"`: the whole project in the REFI-QDA exchange format for MAXQDA,
#'   ATLAS.ti, NVivo, QualCoder ... (see [qda_export_qdpx()])
#' * `"all"`: all of the above except `"qdpx"` (`"cases"` only if the
#'   project has cases)
#'
#' @param what One or more of `"all"`, `"segments"`, `"codings"`, `"codebook"`,
#'   `"audit"`, `"cases"`, `"report"`, `"qdpx"`.
#' @param path Output directory (created if missing). There is no default.
#' @param report_documents Logical; include every document with its marks in
#'   the report (`TRUE`, default). `FALSE` writes the overview only, which is
#'   much faster and smaller for large projects.
#' @return Invisibly, a tibble of written files: `file`, `what`, `rows`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' folder <- file.path(tempdir(), "exports")
#' out <- qda_export("all", folder)
#' basename(out$file)
#' qda_export("audit", folder)   # for the methods section
#' qda_close()
qda_export <- function(what = "all", path, report_documents = TRUE) {
  .need_path(missing(path), 'qda_export("all", path = "exports")')
  con <- qda_con()
  what <- match.arg(what, c("all", "segments", "codings", "codebook", "audit", "cases", "report", "qdpx"),
                    several.ok = TRUE)
  .check_path(path)
  if ("all" %in% what) {
    # what is named next to "all" is written, too: c("all", "qdpx") left the .qdpx out (F-38)
    what <- unique(c("segments", "codings", "codebook", "audit", "report",
                     if (DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM cases")$n > 0) "cases", setdiff(what, "all")))
  }
  dir <- path
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  timestamp <- .free_export_time(dir)
  written <- list()
  add_file <- function(file, kind, rows) {
    written[[length(written) + 1]] <<- tibble::tibble(file = file, what = kind, rows = rows)
  }
  if ("segments" %in% what) {
    table <- qda_codings()
    file <- file.path(dir, paste0("segments_", timestamp, ".csv"))
    readr::write_csv(table, file)
    add_file(file, "segments", nrow(table))
    if (requireNamespace("writexl", quietly = TRUE)) {
      xlsx_file <- file.path(dir, paste0("segments_", timestamp, ".xlsx"))
      writexl::write_xlsx(.fit_excel_cells(as.data.frame(table)), xlsx_file)
      add_file(xlsx_file, "segments", nrow(table))
    }
  }
  if ("codings" %in% what) {
    table <- DBI::dbGetQuery(con, "SELECT * FROM codings ORDER BY id")
    file <- file.path(dir, paste0("codings_", timestamp, ".csv"))
    readr::write_csv(table, file)
    add_file(file, "codings", nrow(table))
  }
  if ("codebook" %in% what) {
    # in code-tree order; depth 1 = code, 2+ = subcode
    table <- .code_tree(qda_codes())
    table <- table[, c("id", "label", "parent_id", "color", "description", "anchor", "coding_rule", "path", "n_codings", "depth")]
    file <- file.path(dir, paste0("codebook_", timestamp, ".csv"))
    readr::write_csv(table, file)
    add_file(file, "codebook", nrow(table))
    code_memos <- qda_memos(kind = "code")
    docx <- officer::read_docx()
    docx <- officer::body_add_par(docx, .t("Codebuch"), style = "heading 1")
    docx <- .codebook_docx_entries(docx, .no_control_chars(table), .no_control_chars(code_memos))
    docx_file <- file.path(dir, paste0("codebook_", timestamp, ".docx"))
    print(docx, target = docx_file)
    add_file(docx_file, "codebook", nrow(table))
  }
  if ("audit" %in% what) {
    table <- DBI::dbGetQuery(con, "SELECT id, action, details, created_at FROM events ORDER BY id")
    file <- file.path(dir, paste0("audit_", timestamp, ".csv"))
    readr::write_csv(table, file)
    add_file(file, "audit", nrow(table))
  }
  if ("cases" %in% what) {   # R/cases.R
    table <- .cases_table()
    file <- file.path(dir, paste0("cases_", timestamp, ".csv"))
    readr::write_csv(table, file)
    add_file(file, "cases", nrow(table))
  }
  if ("report" %in% what) {
    file <- file.path(dir, paste0("report_", timestamp, ".html"))
    # (the app sets .jellyqda_env$progress for a progress bar, R/app_server_analysis.R)
    writeLines(.report_html(documents = report_documents, progress = .jellyqda_env$progress), file, useBytes = TRUE)
    add_file(file, "report", 1L)
  }
  if ("qdpx" %in% what) {   # R/export_qdpx.R
    file <- qda_export_qdpx(file.path(dir, paste0(sub("\\.jellyqda$", "", basename(project_path())), "_", timestamp, ".qdpx")))
    add_file(file, "qdpx", nrow(qda_sources()))
  }
  files <- vapply(written, function(entry) entry$file, character(1))
  log_event("export", list(what = what, files = files))
  invisible(do.call(rbind, written))
}

#' The time in the file names of one export. The names do not hold the project: if two
#' projects are exported into one folder within a second, the second one replaced the
#' files of the first without a word (EN-62). If the time is taken, the next free second.
#' In: `dir` (the folder). Out: text such as "20260131-120000" (UTC).
#' @noRd
.free_export_time <- function(dir) {
  time <- Sys.time()
  repeat {
    stamp <- format(time, "%Y%m%d-%H%M%S", tz = "UTC")
    if (!length(list.files(dir, pattern = paste0("_", stamp, "\\.")))) return(stamp)
    time <- time + 1
  }
}

#' Shorten texts that do not fit into an Excel cell (32,767 characters):
#' writexl stops there, and the rest of the export would be missing (EN-15).
#' The CSV has the full text.
#' In: `table` (data.frame). Out: the same table, long texts end in " [...]".
#' @noRd
.fit_excel_cells <- function(table) {
  limit <- 32767L
  table[] <- lapply(table, function(column) {
    if (!is.character(column)) return(column)
    too_long <- !is.na(column) & nchar(column) > limit
    column[too_long] <- paste0(substr(column[too_long], 1L, limit - 6L), " [...]")
    column
  })
  table
}

#' A table without the characters that no Word file may hold: one in a code guideline or
#' a memo stopped the whole export (ST-97). The CSV has the text as it is.
#' In: `table` (data.frame). Out: the same table.
#' @noRd
.no_control_chars <- function(table) {
  is_text <- vapply(table, is.character, logical(1))
  table[is_text] <- lapply(table[is_text], .drop_control_chars)   # R/export_qdpx.R
  table
}

#' Word codebook: one entry per code, in code-tree order.
#' In: `docx` (officer document), `table` (codebook rows with label,
#' n_codings, depth, path, description, anchor, coding_rule, id),
#' `code_memos` (qda_memos(kind = "code")).
#' Out: the document with all entries added.
#' @noRd
.codebook_docx_entries <- function(docx, table, code_memos) {
  for (code_row in seq_len(nrow(table))) {
    title <- sprintf(.t("%s (%d Codings)"), table$label[code_row], table$n_codings[code_row])
    docx <- .codebook_docx_heading(docx, title, table$depth[code_row])
    if (table$depth[code_row] > 1L) {
      docx <- officer::body_add_par(docx, paste(.t("Pfad:"), gsub(" / ", " > ", table$path[code_row], fixed = TRUE)))
    }
    if (nzchar(table$description[code_row])) {
      docx <- officer::body_add_par(docx, paste(.t("Definition:"), table$description[code_row]))
    }
    if (nzchar(table$anchor[code_row])) {
      docx <- officer::body_add_par(docx, paste(.t("Ankerbeispiel:"), table$anchor[code_row]))
    }
    if (nzchar(table$coding_rule[code_row])) {
      docx <- officer::body_add_par(docx, paste(.t("Kodierregel:"), table$coding_rule[code_row]))
    }
    memos_of_code <- code_memos[!is.na(code_memos$code_id) & code_memos$code_id == table$id[code_row], , drop = FALSE]
    for (memo_row in seq_len(nrow(memos_of_code))) {
      memo_title <- memos_of_code$title[memo_row]
      prefix <- if (nzchar(memo_title)) paste0(memo_title, ": ") else ""
      docx <- officer::body_add_par(docx, paste0(prefix, memos_of_code$text_[memo_row]))
    }
  }
  docx
}

#' Heading of one codebook entry: code = heading 2, subcode = heading 3,
#' deeper levels = bold paragraph, indented and marked with an arrow.
#' In: `docx` (officer document), `title` (entry title), `depth` (1 = code).
#' Out: the document with the heading added.
#' @noRd
.codebook_docx_heading <- function(docx, title, depth) {
  if (depth <= 2L) {
    return(officer::body_add_par(docx, title, style = if (depth == 1L) "heading 2" else "heading 3"))
  }
  indented <- paste0(strrep("    ", depth - 3L), "\u21b3 ", title)
  officer::body_add_fpar(docx, officer::fpar(officer::ftext(indented, officer::fp_text(bold = TRUE))))
}

#' Static CSS from inst/report/ (report.css, view.css).
#' In: `file` (file name in inst/report), `sep` (joins the lines; "\n" for
#' the report, "" for qda_view()).
#' Out: one string; comment lines (a whole line in /* ... */) and blank lines
#' are left out, so the output is the same as when the CSS was written in R.
#' @noRd
.report_css <- function(file, sep = "\n") {
  lines <- readLines(system.file("report", file, package = "jellyqda"), encoding = "UTF-8", warn = FALSE)
  keep <- nzchar(trimws(lines)) & !grepl("^\\s*/\\*.*\\*/\\s*$", lines)
  paste(lines[keep], collapse = sep)
}

# --- standalone HTML report ---------------------------------------------------
# Print-ready on A4 (Ctrl+P in the browser): colours only appear in borders,
# lines and underlines, never as filled areas -- so the report looks complete
# even without the print option "background graphics".
# Sections: code system and frequencies (with share in %), case comparison,
# cases (R/report_cases.R), codebook (coding guideline), memos, coded
# passages, Mayring summary,
# documents with marks and margin column. UI language: .t() (R/i18n.R).
#' The standalone HTML report of the open project.
#' @param documents FALSE leaves out the documents section ("overview")
#' @param progress optional function(value 0..1, detail) for a progress bar
#' @return one HTML string (a complete page)
#' @noRd
.report_html <- function(documents = TRUE, progress = NULL) {
  # progress(value 0..1, detail): optional callback for a progress bar (the
  # app shows it in the report dialog, R/app_server_report.R)
  step <- function(value, detail) if (is.function(progress)) progress(value, detail)
  step(0.02, .t("Code-System und H\u00e4ufigkeiten"))
  con <- qda_con()
  escape <- .html_escape
  overall_stats <- qda_stats()$overall
  codes <- .code_tree(qda_codes())
  sources <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources ORDER BY id")
  memos <- qda_memos()
  codings <- qda_codings()
  project_name <- basename(project_path())
  num <- function(value, digits = 1) {
    if (.lang() == "de") {
      formatC(value, format = "f", digits = digits, big.mark = ".", decimal.mark = ",")
    } else {
      formatC(value, format = "f", digits = digits, big.mark = ",")
    }
  }
  path_label <- function(path) gsub(" / ", " \u203a ", path, fixed = TRUE)

  css <- paste(
    paste0("@page{size:A4;margin:16mm 15mm 18mm 15mm;",
           "@bottom-left{content:'jellyqda \\00b7 ", gsub("['\\\\\n]", "", project_name), "';font:8pt sans-serif;color:#666}",
           if (.lang() == "de") "@bottom-right{content:'Seite ' counter(page) ' von ' counter(pages);font:8pt sans-serif;color:#666}}"
           else "@bottom-right{content:'Page ' counter(page) ' of ' counter(pages);font:8pt sans-serif;color:#666}}"),
    .report_css("report.css"),
    sep = "\n")

  # 1 code system and frequencies ------------------------------------------------
  n_sources <- nrow(sources)
  # many or long document names: columns D1, D2 ... + legend (fits on A4)
  short_names <- n_sources > 4 || any(nchar(sources$name) > 16)
  doc_headers <- if (short_names) sprintf("D%d", seq_len(n_sources)) else escape(sub("\\.[A-Za-z0-9]+$", "", sources$name))
  own_counts <- matrix(0, nrow = nrow(codes), ncol = n_sources)
  if (nrow(codings) && nrow(codes) && n_sources) {
    for (coding_row in seq_len(nrow(codings))) {
      code_row <- match(codings$code_id[coding_row], codes$id)
      doc_col <- match(codings$source_id[coding_row], sources$id)
      if (!is.na(code_row) && !is.na(doc_col)) own_counts[code_row, doc_col] <- own_counts[code_row, doc_col] + 1
    }
  }
  counts <- own_counts
  for (code_row in seq_len(nrow(codes))) {
    if (codes$has_children[code_row])
      counts[code_row, ] <- colSums(own_counts[codes$id %in% .code_descendants(codes, codes$id[code_row]), ,
                                               drop = FALSE])
  }
  total_codings <- sum(own_counts)
  freq_html <- if (nrow(codes) == 0) .t("<p class=\"meta\">Noch keine Codes.</p>") else {
    rows <- vapply(seq_len(nrow(codes)), function(code_row) {
      is_sub <- codes$depth[code_row] > 1L
      row_sum <- sum(counts[code_row, ]); share <- if (total_codings > 0) 100 * row_sum / total_codings else 0
      sprintf('<tr class="%s" style="--c:%s"><td><span class="rc" style="padding-left:%dpx"><span class="sw%s"></span>%s</span></td>%s<td><b>%d</b></td><td><span class="pc">%s %%<span class="track">%s</span></span></td></tr>',
              if (is_sub) "" else "top", escape(codes$root_color[code_row]), (codes$depth[code_row] - 1L) * 14L,
              if (is_sub) " sub" else "", escape(codes$label[code_row]),
              paste0("<td>", ifelse(counts[code_row, ] > 0, as.integer(counts[code_row, ]), "\u2013"), "</td>", collapse = ""),
              as.integer(row_sum), num(share),
              if (row_sum > 0) sprintf('<span class="fill%s" style="width:%.1f%%"></span>', if (is_sub) " sub" else "", share) else "")
    }, character(1))
    is_top <- codes$depth == 1L
    column_sums <- if (n_sources) colSums(counts[is_top, , drop = FALSE]) else numeric()
    paste0('<table><thead><tr><th>Code</th>', paste0("<th>", doc_headers, "</th>", collapse = ""),
           .t('<th>Summe</th><th>Anteil</th></tr></thead><tbody>'), paste(rows, collapse = ""),
           sprintf(.t('<tr class="total"><td>Gesamt</td>%s<td>%d</td><td><span class="pc">%s %%<span class="track"></span></span></td></tr>'),
                   paste0("<td>", as.integer(column_sums), "</td>", collapse = ""), as.integer(total_codings),
                   num(if (total_codings > 0) 100 else 0)),
           "</tbody></table>",
           .t('<p class="legend">Anteil = Codings eines Codes an allen Codings. Codes z\u00e4hlen ihre Subcodes mit; '),
           .t('die Anteile der Codes auf oberster Ebene ergeben zusammen 100 %.'),
           if (short_names) paste0(.t(" Dokumente: "), paste(sprintf("D%d = %s", seq_len(n_sources), escape(sources$name)), collapse = "; "), ".") else "",
           "</p>")
  }

  # coding guideline: definition, anchor examples, coding rule, code memos ----
  code_memos <- memos[memos$kind == "code", , drop = FALSE]
  with_line_breaks <- function(text) gsub("\n", "<br>", escape(text), fixed = TRUE)
  guideline_of <- function(code_row) {
    blank <- function(value) is.null(value) || is.na(value) || !nzchar(trimws(value))
    memos_of_code <- code_memos[!is.na(code_memos$code_id) & code_memos$code_id == codes$id[code_row], , drop = FALSE]
    parts <- c(
      if (!blank(codes$description[code_row])) paste0(.t('<div class="gl"><span>Definition</span>'), with_line_breaks(codes$description[code_row]), "</div>"),
      if (!blank(codes$anchor[code_row])) paste0(.t('<div class="gl"><span>Ankerbeispiel</span>'), with_line_breaks(codes$anchor[code_row]), "</div>"),
      if (!blank(codes$coding_rule[code_row])) paste0(.t('<div class="gl"><span>Kodierregel</span>'), with_line_breaks(codes$coding_rule[code_row]), "</div>"),
      if (nrow(memos_of_code)) paste0('<div class="gl"><span>Memo</span>',
                                      paste0(ifelse(nzchar(memos_of_code$title), paste0("<b>", escape(memos_of_code$title), ":</b> "), ""), with_line_breaks(memos_of_code$text_), collapse = "<br>"),
                                      "</div>"))
    if (length(parts)) paste(parts, collapse = "") else "<span class=\"meta\">\u2013</span>"
  }
  codebook_html <- if (nrow(codes) == 0) "" else paste0(
    .t('<table class="cb"><thead><tr><th>Code</th><th style="text-align:left">Kodierleitfaden</th><th>n</th></tr></thead><tbody>'),
    paste(vapply(seq_len(nrow(codes)), function(code_row) {
      is_sub <- codes$depth[code_row] > 1L
      sprintf('<tr style="--c:%s"><td style="width:28%%"><span class="rc" style="padding-left:%dpx"><span class="sw%s"></span>%s</span></td><td style="text-align:left">%s</td><td>%d</td></tr>',
              escape(codes$root_color[code_row]), (codes$depth[code_row] - 1L) * 14L, if (is_sub) " sub" else "",
              if (is_sub) escape(codes$label[code_row]) else paste0("<b>", escape(codes$label[code_row]), "</b>"),
              guideline_of(code_row), codes$n_codings[code_row])
    }, character(1)), collapse = ""), "</tbody></table>")

  # case comparison: codes x values of each document variable ---------------------
  var_names <- sort(unique(unlist(lapply(sources$id, function(source_id) names(qda_source_vars(source_id))))))
  case_html <- if (length(var_names) == 0 || nrow(codes) == 0) "" else paste(vapply(var_names, function(var_name) {
    case_matrix <- qda_case_matrix(var_name)
    value_columns <- .case_matrix_value_columns(case_matrix)                  # audit A-10 / F-5
    groups <- value_columns$cols
    n_documents <- attr(case_matrix, "n_documents")
    rows <- vapply(seq_len(nrow(codes)), function(code_row) {
      is_sub <- codes$depth[code_row] > 1L
      sprintf('<tr class="%s" style="--c:%s"><td><span class="rc" style="padding-left:%dpx"><span class="sw%s"></span>%s</span></td>%s</tr>',
              if (is_sub) "" else "top", escape(codes$root_color[code_row]), (codes$depth[code_row] - 1L) * 14L, if (is_sub) " sub" else "",
              escape(codes$label[code_row]),
              paste0("<td>", vapply(groups, function(group) { count <- case_matrix[[group]][code_row]; if (count > 0) as.character(count) else "\u2013" }, character(1)),
                     "</td>", collapse = ""))
    }, character(1))
    paste0("<h3>", escape(var_name), "</h3><table><thead><tr><th>Code</th>",
           paste0("<th>", escape(value_columns$labels), "<br>(", n_documents[groups], .t(" Dok.)"), "</th>", collapse = ""),
           "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table>")
  }, character(1)), collapse = "\n")

  # cases (R/report_cases.R) -----------------------------------------------------
  cases_html <- .report_cases_html(codes, escape)

  # numbers of the codings per document (anchor in the text <-> margin column)
  coding_numbers <- if (nrow(codings)) stats::ave(seq_len(nrow(codings)), codings$source_id, FUN = seq_along)
                    else integer()
  names(coding_numbers) <- codings$id
  doc_numbers <- stats::setNames(seq_len(n_sources), sources$id)
  doc_tag <- function(source_id) if (short_names) sprintf("D%d", doc_numbers[[as.character(source_id)]]) else sources$name[sources$id == source_id]

  # summarising content analysis (Mayring): only when there are paraphrases ----
  mayring <- codings[nzchar(codings$paraphrase) | nzchar(codings$generalization), , drop = FALSE]
  mayring_html <- if (nrow(mayring) == 0) "" else {
    code_rows <- match(mayring$code_id, codes$id)
    paste0(.t('<p class="meta">Paraphrase \u2192 Generalisierung \u2192 Reduktion (Code). Nr. = Anker im Dokument (Abschnitt Dokumente).</p>'),
           .t('<table class="may"><thead><tr><th>Dokument \u00b7 Nr.</th><th style="text-align:left">Paraphrase</th>'),
           .t('<th style="text-align:left">Generalisierung</th><th style="text-align:left">Reduktion</th></tr></thead><tbody>'),
           paste(sprintf('<tr style="--c:%s"><td style="text-align:left">%s \u00b7 %d</td><td style="text-align:left">%s</td><td style="text-align:left">%s</td><td style="text-align:left"><span class="rc"><span class="sw%s"></span>%s</span></td></tr>',
                         escape(codes$root_color[code_rows]), escape(vapply(mayring$source_id, doc_tag, character(1))),
                         coding_numbers[as.character(mayring$id)],
                         escape(mayring$paraphrase), escape(mayring$generalization), ifelse(codes$depth[code_rows] > 1L, " sub", ""),
                         escape(path_label(codes$path[code_rows]))), collapse = ""),
           "</tbody></table>")
  }

  # 3 Memos (nach Art) --------------------------------------------------------
  memo_html <- if (nrow(memos) == 0) .t("<p class=\"meta\">Keine Memos.</p>") else {
    memo_groups <- c(project = .t("Projekt-Memos"), document = .t("Dokument-Memos"),
                     code = .t("Code-Memos"), passage = .t("Textstellen-Memos"))
    paste(vapply(names(memo_groups), function(memo_kind) {
      kind_memos <- memos[memos$kind == memo_kind, , drop = FALSE]
      if (nrow(kind_memos) == 0) return("")
      items <- vapply(seq_len(nrow(kind_memos)), function(memo_row) {
        reference <- switch(memo_kind,
                            document = escape(kind_memos$source[memo_row]),
                            code = paste("Code:", escape(kind_memos$code[memo_row])),
                            passage = sprintf(.t("%s, Zeichen %d\u2013%d: \u201e%s\u201c"), escape(kind_memos$source[memo_row]), kind_memos$start[memo_row], kind_memos$end[memo_row],
                                              escape(kind_memos$passage[memo_row])),
                            .t("Projekt"))
        sprintf('<div class="memo"><span class="ref">#%d \u00b7 %s \u00b7 %s</span>%s%s</div>',
                kind_memos$id[memo_row], escape(substr(kind_memos$created_at[memo_row], 1, 10)), reference,
                if (nzchar(kind_memos$title[memo_row])) paste0("<b>", escape(kind_memos$title[memo_row]), "</b><br>") else "",
                escape(kind_memos$text_[memo_row]))
      }, character(1))
      paste0("<h3>", memo_groups[[memo_kind]], " (", nrow(kind_memos), ")</h3>", paste(items, collapse = "\n"))
    }, character(1)), collapse = "\n")
  }

  # coded passages (in code-tree order) -------------------------------------------
  quote_html <- if (nrow(codings) == 0) .t("<p class=\"meta\">Noch keine Codings.</p>") else {
    paste(vapply(seq_len(nrow(codes)), function(code_row) {
      code_codings <- codings[codings$code_id == codes$id[code_row], , drop = FALSE]
      if (nrow(code_codings) == 0) return("")
      items <- vapply(seq_len(nrow(code_codings)), function(coding_row) {
        sprintf(.t('<div class="quote" style="--c:%s"><span class="ref">%s \u00b7 Nr. %d \u00b7 Zeichen %d\u2013%d</span><q>%s</q>%s%s</div>'),
                escape(codes$root_color[code_row]), escape(code_codings$source[coding_row]),
                coding_numbers[as.character(code_codings$id[coding_row])],
                code_codings$start[coding_row], code_codings$end[coding_row], escape(code_codings$text[coding_row]),
                if (nzchar(code_codings$memo[coding_row])) paste0(.t('<span class="cmt">Kommentar: '), escape(code_codings$memo[coding_row]), "</span>") else "",
                if (nzchar(code_codings$paraphrase[coding_row]) || nzchar(code_codings$generalization[coding_row])) {
                  paste0('<span class="cmt">', if (nzchar(code_codings$paraphrase[coding_row])) paste0(.t("Paraphrase: "), escape(code_codings$paraphrase[coding_row])) else "",
                         if (nzchar(code_codings$paraphrase[coding_row]) && nzchar(code_codings$generalization[coding_row])) " \u00b7 " else "",
                         if (nzchar(code_codings$generalization[coding_row])) paste0(.t("Generalisierung: "), escape(code_codings$generalization[coding_row])) else "", "</span>")
                } else "")
      }, character(1))
      sprintf('<h3 style="--c:%s"><span class="rc"><span class="sw%s"></span>%s (%d)</span></h3>%s',
              escape(codes$root_color[code_row]), if (codes$depth[code_row] > 1L) " sub" else "",
              escape(path_label(codes$path[code_row])), nrow(code_codings), paste(items, collapse = "\n"))
    }, character(1)), collapse = "\n")
  }

  # Documents with marks and margin column -----------------------------------
  # Per segment: the text on the left (codings underlined, a number at the
  # start of each coding), on the right the margin column with one card per
  # coding (code, comment, paraphrase) and passage memo, connected by a thread
  # in the colour of the code family. Cards are placed next to the segment in
  # which a coding starts -- so the reference stays clear across page breaks.
  step(0.12, .t("Grafiken und Intercoder"))
  # documents = FALSE ("overview"): the documents section is left out -- in
  # large projects it is by far the biggest and slowest part
  documents_html <- if (!isTRUE(documents)) "" else if (n_sources == 0) .t("<p class=\"meta\">Keine Dokumente.</p>") else paste(vapply(seq_len(n_sources), function(doc_index) {
    step(0.15 + 0.83 * (doc_index - 1) / n_sources, sprintf(.t("Dokument %d von %d: %s"), doc_index, n_sources, sources$name[doc_index]))
    meta <- .read_details(sources$meta_json[doc_index])
    doc_vars_html <- if (!is.null(meta$variables) && length(meta$variables) > 0) {
      paste0('<div class="meta">', escape(paste(names(meta$variables), unlist(meta$variables), sep = " = ", collapse = " \u00b7 ")), "</div>")
    } else ""
    paste0('<section class="doc"><h2>', if (short_names) sprintf("D%d \u00b7 ", doc_index) else "", escape(sources$name[doc_index]), "</h2>",
           '<div class="meta">', escape(sources$format[doc_index]), " \u00b7 ",
           nchar(.resolve_source(sources$id[doc_index])$frozen_text, type = "chars"), .t(" Zeichen</div>"),
           doc_vars_html,
           .report_doc_html(sources$id[doc_index], codes, codings[codings$source_id == sources$id[doc_index], , drop = FALSE],
                            coding_numbers, memos), "</section>")
  }, character(1)), collapse = "\n")

  ic_html <- .ic_report_html(escape, path_label)   # last intercoder check (R/report_intercoder.R)
  cooc_html <- .report_cooccurrence_section()             # graphics (R/report_visuals.R)
  portrait_html <- .report_portrait_section()

  section_no <- 0L
  section_heading <- function(title, style = "") { section_no <<- section_no + 1L; sprintf('<h2%s>%d %s</h2>', style, section_no, title) }
  paste0(
    "<!DOCTYPE html><html lang=\"", .lang(), "\"><head><meta charset=\"utf-8\">",
    "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
    if (nzchar(favicon <- .jq_favicon_uri())) sprintf("<link rel=\"icon\" type=\"image/svg+xml\" href=\"%s\">", favicon) else "",
    .t("<title>Bericht \u00b7 "), escape(project_name), "</title><style>", css, "</style></head><body>\n",
    .t('<div class="bar"><span>A4-Druckansicht \u00b7 Strg+P druckt oder speichert als PDF (keine Hintergrundgrafiken n\u00f6tig)</span>'),
    .t('<button type="button" onclick="window.print()">Drucken / PDF</button></div>\n'),
    '<article class="sheet">\n',
    .t("<h1>Bericht: "), escape(project_name), "</h1>\n",
    .t('<div class="meta">Qualitative Inhaltsanalyse \u00b7 erstellt am '), format(Sys.time(), if (.lang() == "de") "%d.%m.%Y, %H:%M" else "%Y-%m-%d, %H:%M"),
    .t(" mit jellyqda "), as.character(utils::packageVersion("jellyqda")), "</div>\n",
    '<div class="kpis"><span><b>', overall_stats$n_sources, .t("</b>Dokumente</span><span><b>"), overall_stats$n_codes,
    .t("</b>Codes</span><span><b>"), overall_stats$n_codings, .t("</b>Codings</span><span><b>"), overall_stats$n_memos,
    .t("</b>Memos</span><span><b>"), num(overall_stats$pct_coded), .t(" %</b>codiert</span></div>\n"),
    section_heading(.t("Code-System und H\u00e4ufigkeiten")), freq_html, "\n",
    if (nzchar(case_html)) paste0(section_heading(.t("Fallvergleich")),
                                  .t('<p class="meta">Codings je Gruppe von Dokumenten (Dokument-Variablen); Codes z\u00e4hlen ihre Subcodes mit.</p>'), case_html, "\n"),
    if (nzchar(cases_html)) paste0(section_heading(.t("F\u00e4lle")),
                                   .t('<p class="meta">F\u00e4lle mit ihren Dokumenten oder Textstellen und Fallvariablen; Codings z\u00e4hlen f\u00fcr einen Fall, wenn sie in seinen Textstellen liegen.</p>'), cases_html, "\n"),
    section_heading(.t("Codebuch (Kodierleitfaden)")), codebook_html, "\n",
    section_heading("Memos"), memo_html, "\n",
    section_heading(.t("Codierte Textstellen")), quote_html, "\n",
    if (nzchar(mayring_html)) paste0(section_heading(.t("Zusammenfassende Inhaltsanalyse (Mayring)")), mayring_html, "\n"),
    if (nzchar(cooc_html)) paste0(section_heading(.t("Code-\u00dcberschneidungen")), cooc_html, "\n"),
    if (nzchar(portrait_html)) paste0(section_heading(.t("Dokument-Portraits")), portrait_html, "\n"),
    if (nzchar(ic_html)) paste0(section_heading(.t("Intercoder-\u00dcbereinstimmung")), ic_html, "\n"),
    if (isTRUE(documents)) paste0(
      section_heading(.t("Dokumente mit Markierungen"), ' style="break-before:page"'),
      .t('<p class="meta">Im Text: Unterstreichung in der Farbe der Code-Familie (gestrichelt mit Etikett = Subcode, '),
      .t('gepunktet = mehrere Codings), davor die Nummer des Codings. Rechts am Rand: Code, Kommentar und Memos '),
      .t('zu den Codings, die in diesem Abschnitt beginnen.</p>'), documents_html, "\n")
    else sprintf(.t('<p class="meta">\u00dcbersicht ohne die %d Dokumente mit Markierungen. Den vollst\u00e4ndigen Bericht erstellst du \u00fcber \u201eBericht\u201c \u2192 \u201eVollst\u00e4ndig\u201c oder qda_export(\"report\", \"exports\").</p>'), n_sources),
    "</article></body></html>"
  )
}


#' One document for the report: segments as rows with a margin column.
#' @param source_id document id
#' @param codes code tree (.code_tree())
#' @param source_codings the codings of this document (qda_codings() rows)
#' @param coding_numbers number of every coding within its document, named by coding id
#' @param memos all memos (qda_memos())
#' @return HTML string <div class="rdoc">
#' @noRd
.report_doc_html <- function(source_id, codes, source_codings, coding_numbers, memos) {
  escape <- .html_escape
  source_row <- .resolve_source(source_id)
  text <- source_row$frozen_text
  layout <- .segment_layout(text, .segments_for(source_row))
  segments <- layout$segs
  all_codings <- .codings_of(source_row$id)
  passage_memos <- .passage_memos_of(source_row$id)
  dup_ids <- .dup_ids(all_codings)
  doc_memos <- memos[memos$kind == "passage" & !is.na(memos$source_id) & memos$source_id == source_row$id, , drop = FALSE]
  doc_memos <- doc_memos[order(doc_memos$start, doc_memos$id), , drop = FALSE]
  memo_numbers <- stats::setNames(seq_len(nrow(doc_memos)), doc_memos$id)
  anchors <- list(cod = coding_numbers[as.character(all_codings$id)], memo = memo_numbers)
  names(anchors$cod) <- all_codings$id
  segment_of <- function(position) {
    hit <- .segment_at(segments, position)
    if (!is.na(hit)) return(hit)
    hits <- which(segments$start >= position)                 # between two segments: the next one
    if (length(hits)) hits[1] else nrow(segments)
  }
  coding_segments <- if (nrow(source_codings)) vapply(source_codings$start, segment_of, integer(1)) else integer()
  memo_segments <- if (nrow(doc_memos)) vapply(doc_memos$start, segment_of, integer(1)) else integer()
  code_rows <- match(source_codings$code_id, codes$id)
  coding_card <- function(item) {
    code_row <- code_rows[item]
    sprintf('<div class="card" style="--c:%s"><span class="anc" style="--c:%s">%d</span><span class="rc"><span class="sw%s"></span><b>%s</b></span>%s%s</div>',
            escape(codes$root_color[code_row]), escape(codes$root_color[code_row]),
            coding_numbers[as.character(source_codings$id[item])],
            if (codes$depth[code_row] > 1L) " sub" else "", escape(gsub(" / ", " \u203a ", codes$path[code_row], fixed = TRUE)),
            if (nzchar(source_codings$memo[item])) paste0('<div class="cmt">', escape(source_codings$memo[item]), "</div>") else "",
            if (nzchar(source_codings$paraphrase[item])) paste0('<div class="cmt">P: ', escape(source_codings$paraphrase[item]), "</div>") else "")
  }
  memo_card <- function(item) {
    sprintf(.t('<div class="card mcard"><span class="anc memo">M%d</span><b>Memo</b>%s<div class="cmt">%s</div></div>'),
            memo_numbers[[as.character(doc_memos$id[item])]], if (nzchar(doc_memos$title[item])) paste0(": ", escape(doc_memos$title[item])) else "",
            escape(doc_memos$text_[item]))
  }
  rows <- vapply(seq_len(nrow(segments)), function(segment) {
    cards <- c(vapply(which(coding_segments == segment), coding_card, character(1)),
               vapply(which(memo_segments == segment), memo_card, character(1)))
    sprintf('<div class="rseg"><div class="rtext"><div class="segtext" data-seg="%d">%s</div></div><aside class="rmargin">%s</aside></div>',
            segment,
            .marked_html(text, segments$start[segment], segments$end[segment], all_codings, dup_ids, NULL, passage_memos,
                         anchors = anchors),
            paste(cards, collapse = ""))
  }, character(1))
  prefix_html <- if (nzchar(trimws(layout$prefix))) sprintf('<div class="rseg"><div class="rtext"><div class="segtext pre">%s</div></div><aside class="rmargin"></aside></div>', escape(layout$prefix)) else ""
  paste0('<div class="rdoc">', prefix_html, paste(rows, collapse = ""), "</div>")
}
