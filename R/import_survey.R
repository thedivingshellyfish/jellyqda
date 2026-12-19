# jellyqda :: import_survey.R -- survey import (open answers from online
# surveys: SoSci Survey, LimeSurvey, Qualtrics, ... exported as CSV or Excel)
#
#   qda_survey_columns()  look at a survey file: which column is the ID,
#                         which hold open answers, which are variables
#   qda_import_survey()   one document per respondent: every open answer a
#                         segment ("question" line + answer), chosen columns
#                         as document variables, optionally pre-coded by
#                         question (one code per question)
#
# The text of each document is frozen like every import (R/import.R); the
# survey file is copied once into originals/. Excel needs the package
# 'readxl' (suggested, not required); CSV works always. The app: dialog
# "Fragebogen importieren" in the documents panel (R/app_server_survey.R).

#' Values that mean "no answer" in survey exports (SoSci Survey -9, SPSS-style
#' -99/-77/-66/-999, "N/A", "k. A.", ...): treated as empty cells in open
#' answers and variables. Compared case-insensitively after trimming.
#' @noRd
.survey_missing_default <- c("-9", "-66", "-77", "-99", "-999", "N/A", "NA", "k. A.", "k.A.", "keine Angabe",
                             "no answer", "not applicable", "nicht zutreffend")

#' Blank out "no answer" values.
#' @noRd
.survey_blank <- function(x, missing) {
  if (length(missing)) x[tolower(trimws(x)) %in% tolower(trimws(missing))] <- ""
  x
}

#' Which character separates the columns of a delimited text: the candidate
#' that occurs equally often (and at least once) in every line of the first
#' ~50 KB, quoted fields removed -- so a header like "Was hat dich belastet,
#' und warum?" in a semicolon file does not count. Falls back to the most
#' frequent character in the first line.
#' @noRd
.survey_delim <- function(txt) {
  cand <- c(",", ";", "\t", "|")
  unq <- gsub("\"(?:[^\"]|\"\")*\"", "\"\"", txt, perl = TRUE)
  lines <- strsplit(unq, "\r\n|\n|\r")[[1]]
  if (nchar(txt) >= 50000 && length(lines) > 1) lines <- lines[-length(lines)]   # last line may be cut
  lines <- lines[nzchar(trimws(lines))]
  if (!length(lines)) return(",")
  counts <- vapply(cand, function(ch) lengths(regmatches(lines, gregexpr(ch, lines, fixed = TRUE))), numeric(length(lines)))
  counts <- matrix(counts, nrow = length(lines))
  ok <- apply(counts, 2, function(k) k[1] > 0 && all(k == k[1]))
  if (any(ok)) return(cand[ok][which.max(counts[1, ok])])
  cand[which.max(counts[1, ])]
}

#' Qualtrics exports have two extra header rows: the question texts and
#' {"ImportId": ...}. Drop them and use the question texts as column names.
#' @noRd
.survey_qualtrics <- function(df) {
  if (nrow(df) < 2) return(df)
  is_imp <- function(i) { x <- df[i, ]; x <- unlist(x[nzchar(unlist(x))]); length(x) && mean(grepl("^\\{\"ImportId\"", x)) >= 0.5 }
  r <- which(vapply(1:2, is_imp, logical(1)))[1]
  if (is.na(r)) return(df)
  if (r == 2) {
    lab <- unlist(df[1, ]); use <- nzchar(lab)
    names(df)[use] <- gsub("\\s+", " ", lab[use])
  }
  df[-seq_len(r), , drop = FALSE]
}

#' Column names: trimmed, empty ones named "column 3", duplicates numbered
#' "question (2)" -- so every column can be chosen on its own.
#' @noRd
.survey_names <- function(nm) {
  nm <- enc2utf8(trimws(nm))
  nm[!nzchar(nm) | is.na(nm)] <- sprintf("column %d", which(!nzchar(nm) | is.na(nm)))
  for (i in seq_along(nm)[duplicated(nm)]) {
    k <- 2L
    while (paste0(nm[i], " (", k, ")") %in% nm) k <- k + 1L
    nm[i] <- paste0(nm[i], " (", k, ")")
  }
  nm
}

#' Read a survey file into a data frame of character columns.
#' @noRd
.read_survey <- function(file, sheet = 1, name = NULL) {
  ext <- tolower(tools::file_ext(name %||% file))
  if (ext %in% c("xlsx", "xls")) {
    if (!requireNamespace("readxl", quietly = TRUE)) {
      stop("Excel files need the package 'readxl': install.packages('readxl') -- or save the survey as CSV.", call. = FALSE)
    }
    df <- as.data.frame(readxl::read_excel(file, sheet = sheet, col_types = "text", .name_repair = "minimal"),
                        stringsAsFactors = FALSE)
  } else if (ext %in% c("csv", "tsv", "txt")) {
    raw <- readBin(file, "raw", min(file.info(file)$size, 200000))
    enc <- tryCatch(readr::guess_encoding(raw)$encoding[1], error = function(e) NA)
    enc <- if (is.na(enc) || !nzchar(enc) || grepl("ASCII", enc)) "UTF-8" else enc
    head <- rawToChar(raw[seq_len(min(length(raw), 50000))])
    head <- iconv(head, enc, "UTF-8", sub = "?")
    head <- sub("^\ufeff", "", if (is.na(head)) "" else head)
    delim <- if (ext == "tsv") "\t" else .survey_delim(head)
    df <- as.data.frame(readr::read_delim(file, delim = delim, col_types = readr::cols(.default = "c"),
                                          locale = readr::locale(encoding = enc), na = c("", "NA"),
                                          trim_ws = TRUE, show_col_types = FALSE, name_repair = "minimal",
                                          progress = FALSE), stringsAsFactors = FALSE)
  } else if (ext %in% c("ods", "sav", "por", "dta", "json", "xml")) {
    stop(sprintf(paste("Unsupported survey format '.%s'. Save or export the survey as CSV or Excel (.xlsx)",
                       "-- in LibreOffice: File > Save As; in SPSS: File > Export."), ext), call. = FALSE)
  } else {
    stop(sprintf("Unsupported survey format '.%s'. Use CSV or Excel (.xlsx).", ext), call. = FALSE)
  }
  df[] <- lapply(df, function(x) { x <- enc2utf8(as.character(x)); x[is.na(x)] <- ""; trimws(x) })
  names(df) <- enc2utf8(trimws(names(df)))
  df <- .survey_qualtrics(df)
  names(df) <- .survey_names(names(df))
  rownames(df) <- NULL
  df
}

#' The cleaned open answers of respondent i.
#' @noRd
.survey_answers <- function(df, text, i, missing = .survey_missing_default) {
  .survey_clean(.survey_blank(vapply(text, function(cl) df[[cl]][i], character(1)), missing))
}

#' Clean an answer: line breaks unified, no blank lines inside (a blank line
#' separates the answers), NFC as every import (R/import.R: .normalize_text)
#' -- applied BEFORE the positions of the answers are computed.
#' @noRd
.survey_clean <- function(x) stringi::stri_trans_nfc(trimws(gsub("\n[ \t]*\n+", "\n", gsub("\r\n?", "\n", x))))

#' The text of one respondent's document: "question\nanswer" blocks separated
#' by a blank line (= one segment each), and where each answer starts and ends
#' (1-based, inclusive) -- for pre-coding by question. Answers must already be
#' cleaned (.survey_clean).
#' @noRd
.survey_doc <- function(questions, answers) {
  q <- stringi::stri_trans_nfc(gsub("\\s+", " ", questions))
  blocks <- paste0(q, "\n", answers)
  body <- paste(blocks, collapse = "\n\n"); Encoding(body) <- "UTF-8"
  starts <- cumsum(c(1L, nchar(blocks[-length(blocks)]) + 2L))
  a_start <- starts + nchar(q) + 1L
  list(body = body, a_start = a_start, a_end = a_start + nchar(answers) - 1L)
}

#' Guess the role of every column: "id", "text" (open answers), "variable"
#' or "ignore". "No answer" values (`missing`) count as empty.
#' @noRd
.survey_roles <- function(df, missing = .survey_missing_default) {
  n <- nrow(df)
  when <- "^(\\d{4}[-/.]\\d{1,2}[-/.]\\d{1,2}|\\d{1,2}[./]\\d{1,2}[./]\\d{2,4})([ T]\\d{1,2}:\\d{2}.*)?$"
  info <- lapply(names(df), function(nm) {
    x <- df[[nm]]; ne <- .survey_blank(x[nzchar(x)], missing); ne <- ne[nzchar(ne)]
    data.frame(column = nm, answers = length(ne), distinct = length(unique(ne)),
               mean_chars = if (length(ne)) mean(nchar(ne)) else 0,
               max_chars = if (length(ne)) max(nchar(ne)) else 0,
               dates = length(ne) > 0 && mean(grepl(when, ne)) >= 0.8,
               example = if (length(ne)) substr(ne[which.max(nchar(ne))], 1, 80) else "",
               stringsAsFactors = FALSE)
  })
  info <- do.call(rbind, info)
  role <- rep("ignore", nrow(info))
  id_name <- grepl("^(id|respondent|respondent[ _]?id|case|caseid|lfdn|response[ _]?id|participant|teilnehmer\\w*|fall|nr)$",
                   info$column, ignore.case = TRUE)
  unique_full <- info$answers == n & info$distinct == n & n > 0
  id <- which(id_name & unique_full)[1]
  if (!is.na(id)) role[id] <- "id"
  # open answers: long texts, mostly different from each other (a long
  # category label with 3 values stays a variable; an optional comment
  # field answered by only a few people is still text); dates never
  long <- info$mean_chars >= 25 | info$max_chars >= 80
  text <- long & !info$dates & (info$distinct > 3 | (info$answers > 0 & info$distinct >= 0.6 * info$answers)) &
    info$distinct > 0.3 * info$answers & role == "ignore"
  role[text] <- "text"
  # variables: 2 to 30 different values, but not one per respondent (time
  # stamps, IP addresses, e-mail ... are left out); an id-like column with
  # gaps or doubles is no variable either
  per_row <- info$distinct == info$answers & info$answers > 3
  var <- role == "ignore" & info$distinct >= 2 & info$distinct <= 30 & !per_row & !info$dates & !id_name
  role[var] <- "variable"
  info$role <- role
  info$dates <- NULL
  info
}

#' Look at a survey file before importing it
#'
#' Reads a survey export (CSV, TSV or Excel) and suggests a role for every
#' column: the respondent **id**, columns with **open answers** (`"text"`),
#' columns to keep as document **variables** (few distinct values, e.g. age
#' group or field of study) and columns to **ignore** (time stamps, IP
#' addresses, ...). Pass the suggestions -- or your own choice -- to
#' [qda_import_survey()].
#'
#' The separator of a CSV file (comma, semicolon, tab) and its encoding
#' (UTF-8, Windows "ANSI") are recognised. Qualtrics exports with their two
#' extra header rows are read with the question texts as column names;
#' columns with the same name are numbered (`"question (2)"`).
#'
#' @param file Path to a `.csv` / `.tsv` (comma, semicolon or tab
#'   separated) or `.xlsx` / `.xls` file (needs the package 'readxl').
#'   LibreOffice `.ods` and SPSS `.sav`: save as CSV or `.xlsx` first.
#' @param sheet Excel sheet (number or name).
#' @param name File name to show (e.g. the original name of an upload).
#' @param missing Values that mean "no answer" and count as empty cells,
#'   e.g. SoSci Survey's `-9` or `"k. A."` (compared case-insensitively).
#'   `character()` keeps every value.
#' @return A tibble, one row per column: `column`, `role`, `answers`
#'   (non-empty cells), `distinct`, `mean_chars`, `example`. Attribute
#'   `"rows"`: number of respondents.
#' @export
#' @examples
#' f <- system.file("extdata", "survey_demo.csv", package = "jellyqda")
#' qda_survey_columns(f)
qda_survey_columns <- function(file, sheet = 1, name = NULL, missing = .survey_missing_default) {
  df <- .read_survey(file, sheet, name)
  r <- .survey_roles(df, missing)
  out <- tibble::tibble(column = r$column, role = r$role, answers = as.integer(r$answers),
                        distinct = as.integer(r$distinct), mean_chars = round(r$mean_chars, 1),
                        example = r$example)
  attr(out, "rows") <- nrow(df)
  out
}

#' Import open answers from a survey (CSV or Excel)
#'
#' Turns a survey export (SoSci Survey, LimeSurvey, Qualtrics, Google Forms
#' ... saved as CSV or Excel) into documents: **one document per
#' respondent**, in it every **open answer** as its own segment (the
#' question as the first line, the answer below), and chosen columns as
#' **document variables** -- ready for coding, case comparison and queries
#' by group. With `code_questions = TRUE` every answer is already coded with
#' a code for its question (all below one code "Fragen" / "Questions"), so
#' you can filter and compare by question right away.
#'
#' Empty answers and "no answer" values (`missing`, e.g. `-9`, `"k. A."`) are
#' left out; respondents without any open answer are
#' skipped. Importing the same file again skips respondents already
#' imported. The survey file is copied to `originals/`.
#'
#' @param file Path to a `.csv` or `.xlsx` file.
#' @param text Columns with open answers. Default: as suggested by
#'   [qda_survey_columns()].
#' @param vars Columns to store as document variables. Default: as
#'   suggested.
#' @param id Column with the respondent id; default as suggested, otherwise
#'   the row number.
#' @param sheet Excel sheet.
#' @param missing Values that mean "no answer" (see [qda_survey_columns()]):
#'   left out like empty answers.
#' @param code_questions Logical; code every answer with a code for its
#'   question.
#' @param prefix Start of the document names (default: the file name), e.g.
#'   `"survey"` gives `survey_017`.
#' @param name File name to use for `originals/` and the default prefix (e.g.
#'   the original name of an upload).
#' @param pseudonyms Optional key list (see [qda_pseudonyms()]): names in the
#'   answers, the ids and the variable values are replaced before the text is
#'   frozen; the survey file is then not copied to `originals/`.
#' @return Invisibly, a tibble of the new documents (`id`, `name`, `format`,
#'   `chars`, `status`), like [qda_import()]. Attribute `"skipped"`: number
#'   of respondents without answers or already imported.
#' @seealso [qda_survey_columns()]
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "survey.jellyqda"))
#' f <- system.file("extdata", "survey_demo.csv", package = "jellyqda")
#' qda_survey_columns(f)
#' qda_import_survey(f, code_questions = TRUE)
#' qda_sources()[, c("name", "segments")]
#' qda_source_vars(1)
#' qda_close()
qda_import_survey <- function(file, text = NULL, vars = NULL, id = NULL, sheet = 1,
                              code_questions = FALSE, prefix = NULL, name = NULL, pseudonyms = NULL,
                              missing = .survey_missing_default) {
  con <- qda_con()
  key <- if (!is.null(pseudonyms)) qda_pseudonyms(pseudonyms) else NULL   # R/pseudonymise.R
  pz <- function(x) if (length(key)) .pseudo_apply(x, key)$text else x
  n_pseudo <- 0L
  file <- normalizePath(file, mustWork = TRUE)
  fname <- basename(name %||% file)
  df <- .read_survey(file, sheet, fname)
  roles <- .survey_roles(df, missing)
  if (is.null(text)) text <- roles$column[roles$role == "text"]
  if (is.null(vars)) vars <- roles$column[roles$role == "variable"]
  if (is.null(id)) id <- roles$column[roles$role == "id"][1]
  text <- as.character(text); vars <- as.character(vars)
  bad <- setdiff(c(text, vars, stats::na.omit(id)), names(df))
  if (length(bad)) stop(sprintf("Column(s) not in the survey: %s", paste(bad, collapse = ", ")), call. = FALSE)
  if (length(text) == 0) stop("No column with open answers: give `text`.", call. = FALSE)
  ids <- if (!is.na(id %||% NA) && nzchar(id %||% "")) df[[id]] else sprintf("%03d", seq_len(nrow(df)))
  ids[!nzchar(ids)] <- sprintf("row%03d", which(!nzchar(ids)))
  prefix <- prefix %||% sub("\\.[A-Za-z0-9]+$", "", fname)
  sha <- digest::digest(file, algo = "sha256", file = TRUE)
  known <- vapply(DBI::dbGetQuery(con, "SELECT meta_json FROM sources")$meta_json,
                  function(m) { x <- jsonlite::fromJSON(m); if (is.null(x$survey_sha256)) "" else paste(x$survey_sha256, x$respondent) },
                  character(1))
  # original survey file, once
  odir <- file.path(project_dir(), "originals"); dir.create(odir, recursive = TRUE, showWarnings = FALSE)
  orig <- .unique_name(fname, list.files(odir))
  if (!length(key) && !any(grepl(sha, known, fixed = TRUE))) file.copy(file, file.path(odir, orig))
  taken <- DBI::dbGetQuery(con, "SELECT name FROM sources")$name
  rows <- list(); skipped <- 0L; answer_pos <- list()
  DBI::dbWithTransaction(con, {
    for (i in seq_len(nrow(df))) {
      if (paste(sha, pz(ids[i])) %in% known) { skipped <- skipped + 1L; next }
      ans <- .survey_answers(df, text, i, missing)
      if (length(key)) { ps <- .pseudo_apply(ans, key); ans <- ps$text; n_pseudo <- n_pseudo + sum(ps$counts) }
      has <- nzchar(ans)
      if (!any(has)) { skipped <- skipped + 1L; next }
      d <- .survey_doc(text[has], ans[has])
      body <- d$body; a_start <- d$a_start; a_end <- d$a_end
      nm <- .unique_name(pz(paste0(prefix, "_", ids[i])), taken); taken <- c(taken, nm)
      v <- if (length(vars)) stats::setNames(as.list(vapply(vars, function(cl) df[[cl]][i], character(1))), vars) else list()
      v <- lapply(v, .survey_blank, missing)
      v <- lapply(v[nzchar(unlist(v))], pz)
      meta <- list(file = nm, original = if (length(key)) NULL else file.path("originals", orig), survey = fname,
                   survey_sha256 = sha, respondent = pz(ids[i]), format = "survey", imported_at = .now(), variables = v,
                   pseudonymised = if (length(key)) TRUE else NULL)
      DBI::dbExecute(con, "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, ?, ?, ?)",
                     params = list(nm, "survey", body, as.character(.to_json(meta))))
      sid <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      answer_pos[[length(answer_pos) + 1]] <- data.frame(sid = sid, question = text[has], start = a_start, end = a_end,
                                                         stringsAsFactors = FALSE)
      rows[[length(rows) + 1]] <- tibble::tibble(id = as.integer(sid), name = nm, format = "survey",
                                                 chars = nchar(body, type = "chars"), status = "ok")
    }
  })
  out <- if (length(rows)) do.call(rbind, rows) else
    tibble::tibble(id = integer(), name = character(), format = character(), chars = integer(), status = character())
  log_event("import", list(survey = fname, documents = nrow(out), skipped = skipped,
                           questions = length(text), variables = length(vars),
                           pseudonymised = if (length(key)) n_pseudo else NULL,
                           desc = sprintf(.t("Fragebogen importiert: %s (%d Dokumente, %d offene Fragen)"),
                                          fname, nrow(out), length(text))))
  # optional: one code per question, every answer coded with it (one undo step)
  if (isTRUE(code_questions) && length(answer_pos)) {
    ap <- do.call(rbind, answer_pos)
    parent_label <- .t("Fragen")
    tr <- .code_categories()
    pid <- tr$id[tr$label == parent_label & tr$depth == 1L][1]
    if (is.na(pid)) pid <- qda_code_add(parent_label)$id
    qlab <- function(x) { x <- gsub("\\s+", " ", x); if (nchar(x) > 60) paste0(substr(x, 1, 59), "\u2026") else x }
    cids <- vapply(unique(ap$question), function(qq) {
      lab <- qlab(qq)
      ex <- DBI::dbGetQuery(con, "SELECT id FROM codes WHERE label = ? AND parent_id = ?", params = list(lab, pid))$id
      if (length(ex)) ex[1] else qda_code_add(lab, parent = pid)$id
    }, numeric(1))
    cids <- stats::setNames(cids, unique(ap$question))
    new_ids <- integer(nrow(ap))
    DBI::dbWithTransaction(con, {
      for (k in seq_len(nrow(ap))) {
        DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, '')",
                       params = list(ap$sid[k], as.integer(cids[[ap$question[k]]]), as.integer(ap$start[k]), as.integer(ap$end[k])))
        new_ids[k] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      }
    })
    log_event("coding_add", list(survey = fname, by_question = TRUE, n = length(new_ids)),
              changes = list(.change_record("codings", .snapshot_rows("codings", integer()),
                                            .snapshot_rows("codings", new_ids))),
              desc = sprintf(.t("Antworten nach Frage codiert: %d Stellen"), length(new_ids)))
  }
  attr(out, "skipped") <- skipped
  invisible(out)
}
