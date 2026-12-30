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
# "Umfrage importieren" in the documents panel (R/app_server_survey.R).

#' Values that mean "no answer" in survey exports (SoSci Survey -9, SPSS-style
#' -99/-77/-66/-999, "N/A", "k. A.", ...): treated as empty cells in open
#' answers and variables. Compared case-insensitively after trimming.
#' @noRd
.survey_missing_default <- c("-9", "-66", "-77", "-99", "-999", "N/A", "NA", "k. A.", "k.A.", "keine Angabe",
                             "no answer", "not applicable", "nicht zutreffend")

#' Blank out "no answer" values.
#' @param values character vector
#' @param missing values that mean "no answer"
#' @return `values` with those entries replaced by ""
#' @noRd
.survey_blank <- function(values, missing) {
  if (length(missing)) values[tolower(trimws(values)) %in% tolower(trimws(missing))] <- ""
  values
}

#' Which character separates the columns of a delimited text: the candidate
#' that occurs equally often (and at least once) in every line of the first
#' ~50 KB, quoted fields removed -- so a header like "Was hat dich belastet,
#' und warum?" in a semicolon file does not count. Falls back to the most
#' frequent character in the first line.
#' @param sample_text the start of the file as text
#' @return one delimiter character
#' @noRd
.survey_delim <- function(sample_text) {
  candidates <- c(",", ";", "\t", "|")
  unquoted <- gsub("\"(?:[^\"]|\"\")*\"", "\"\"", sample_text, perl = TRUE)
  lines <- strsplit(unquoted, "\r\n|\n|\r")[[1]]
  if (nchar(sample_text) >= 50000 && length(lines) > 1) lines <- lines[-length(lines)]   # last line may be cut
  lines <- lines[nzchar(trimws(lines))]
  if (!length(lines)) return(",")
  counts <- vapply(candidates, function(delim) lengths(regmatches(lines, gregexpr(delim, lines, fixed = TRUE))),
                   numeric(length(lines)))
  counts <- matrix(counts, nrow = length(lines))
  consistent <- apply(counts, 2, function(per_line) per_line[1] > 0 && all(per_line == per_line[1]))
  if (any(consistent)) return(candidates[consistent][which.max(counts[1, consistent])])
  candidates[which.max(counts[1, ])]
}

#' Qualtrics exports have two extra header rows: the question texts and
#' {"ImportId": ...}. Drop them and use the question texts as column names.
#' @param survey data.frame of character columns
#' @return the same data.frame without the extra rows (unchanged if none)
#' @noRd
.survey_qualtrics <- function(survey) {
  if (nrow(survey) < 2) return(survey)
  is_import_row <- function(row) {
    values <- survey[row, ]
    values <- unlist(values[nzchar(unlist(values))])
    length(values) && mean(grepl("^\\{\"ImportId\"", values)) >= 0.5
  }
  import_row <- which(vapply(1:2, is_import_row, logical(1)))[1]
  if (is.na(import_row)) return(survey)
  if (import_row == 2) {
    labels <- unlist(survey[1, ]); has_label <- nzchar(labels)
    names(survey)[has_label] <- gsub("\\s+", " ", labels[has_label])
  }
  survey[-seq_len(import_row), , drop = FALSE]
}

#' Column names: trimmed, empty ones named "column 3", duplicates numbered
#' "question (2)" -- so every column can be chosen on its own.
#' @param column_names character vector
#' @return character vector of unique, non-empty names
#' @noRd
.survey_names <- function(column_names) {
  column_names <- enc2utf8(trimws(column_names))
  column_names[!nzchar(column_names) | is.na(column_names)] <-
    sprintf("column %d", which(!nzchar(column_names) | is.na(column_names)))
  for (duplicate in seq_along(column_names)[duplicated(column_names)]) {
    suffix <- 2L
    while (paste0(column_names[duplicate], " (", suffix, ")") %in% column_names) suffix <- suffix + 1L
    column_names[duplicate] <- paste0(column_names[duplicate], " (", suffix, ")")
  }
  column_names
}

#' Does the header line open a quotation mark that is never closed? Reading such
#' a file crashes R (readr / vroom 1.7.1). Pairs of quotation marks are taken
#' out first; one that is left over in the first line is the open one.
#' @param text the whole file as one text
#' @return TRUE or FALSE
#' @noRd
.survey_header_open <- function(text) {
  grepl("^\\s*[^\n]*\"", gsub("\"[^\"]*\"", "", text))
}

#' Read a survey file into a data frame of character columns.
#' @param file path
#' @param sheet Excel sheet
#' @param name original file name (for the extension)
#' @return data.frame, all columns character, NA as "", trimmed
#' @noRd
.read_survey <- function(file, sheet = 1, name = NULL) {
  extension <- tolower(tools::file_ext(name %||% file))
  if (extension %in% c("xlsx", "xls")) {
    if (!requireNamespace("readxl", quietly = TRUE)) {
      stop("Excel files need the package 'readxl': install.packages('readxl') -- or save the survey as CSV.",
           call. = FALSE)
    }
    survey <- as.data.frame(readxl::read_excel(file, sheet = sheet, col_types = "text", .name_repair = "minimal"),
                            stringsAsFactors = FALSE)
  } else if (extension %in% c("csv", "tsv", "txt")) {
    # converted to UTF-8 here, not by readr: a byte that does not exist in the
    # guessed encoding (damaged file) crashes R in readr / vroom 1.7.1
    bytes <- readBin(file, "raw", file.info(file)$size)
    encoding <- tryCatch(readr::guess_encoding(utils::head(bytes, 200000))$encoding[1], error = function(e) NA)
    encoding <- if (is.na(encoding) || !nzchar(encoding) || grepl("ASCII", encoding)) "UTF-8" else encoding
    text <- iconv(list(bytes), encoding, "UTF-8", sub = "?")
    text <- sub("^\ufeff", "", if (is.na(text)) "" else text)
    if (.survey_header_open(text)) {
      stop("The first line of the survey file is damaged: a quotation mark (\") is opened, but never closed. ",
           "Is the file complete? Export it again, or save it as Excel (.xlsx).", call. = FALSE)
    }
    delim <- if (extension == "tsv") "\t" else .survey_delim(substr(text, 1, 50000))
    survey <- as.data.frame(readr::read_delim(I(text), delim = delim, col_types = readr::cols(.default = "c"),
                                              na = c("", "NA"),
                                              trim_ws = TRUE, show_col_types = FALSE, name_repair = "minimal",
                                              progress = FALSE), stringsAsFactors = FALSE)
  } else if (extension %in% c("ods", "sav", "por", "dta", "json", "xml")) {
    stop(sprintf(paste("Unsupported survey format '.%s'. Save or export the survey as CSV or Excel (.xlsx)",
                       "-- in LibreOffice: File > Save As; in SPSS: File > Export."), extension), call. = FALSE)
  } else {
    stop(sprintf("Unsupported survey format '.%s'. Use CSV or Excel (.xlsx).", extension), call. = FALSE)
  }
  survey[] <- lapply(survey, function(column) { column <- enc2utf8(as.character(column))
  column[is.na(column)] <- ""; trimws(column) })
  names(survey) <- enc2utf8(trimws(names(survey)))
  survey <- .survey_qualtrics(survey)
  names(survey) <- .survey_names(names(survey))
  rownames(survey) <- NULL
  survey
}

#' The cleaned open answers of one respondent.
#' @param survey data.frame
#' @param text names of the open-answer columns
#' @param row row number of the respondent
#' @param missing "no answer" values
#' @return character vector, one cleaned answer per column ("" if none)
#' @noRd
.survey_answers <- function(survey, text, row, missing = .survey_missing_default) {
  .survey_clean(.survey_blank(vapply(text, function(column) survey[[column]][row], character(1)), missing))
}

#' Clean an answer: line breaks unified, no blank lines inside (a blank line
#' separates the answers), NFC as every import (R/import.R: .normalize_text)
#' -- applied BEFORE the positions of the answers are computed.
#' @param text character vector
#' @return cleaned character vector
#' @noRd
.survey_clean <- function(text) stringi::stri_trans_nfc(trimws(gsub("\n[ \t]*\n+", "\n", gsub("\r\n?", "\n", text))))

#' The text of one respondent's document: "question\nanswer" blocks separated
#' by a blank line (= one segment each), and where each answer starts and ends
#' (1-based, inclusive) -- for pre-coding by question. Answers must already be
#' cleaned (.survey_clean).
#' @param questions,answers character vectors of equal length
#' @return list(body = document text, a_start, a_end = positions of the answers)
#' @noRd
.survey_doc <- function(questions, answers) {
  question_lines <- .question_line(questions)
  blocks <- paste0(question_lines, "\n", answers)
  body <- paste(blocks, collapse = "\n\n"); Encoding(body) <- "UTF-8"
  starts <- cumsum(c(1L, nchar(blocks[-length(blocks)]) + 2L))
  answer_start <- starts + nchar(question_lines) + 1L
  list(body = body, a_start = answer_start, a_end = answer_start + nchar(answers) - 1L)
}

#' Which people of a survey file are probably in the project already, from another
#' file: a newer export of the same survey has another checksum, so nobody in it
#' counts as known, and everybody would be added a second time (F-18). Two
#' different surveys can both have the ids 1, 2, 3, so this is a guess; the user
#' decides. Row numbers say even less: there a question must be the same, too.
#' In: `ids` (as in the file), `shown_ids` (names replaced), `sha256` (of the
#' file), `questions` (NULL if the ids come from a column). Out: TRUE/FALSE per id.
#' @noRd
.survey_known_people <- function(ids, shown_ids, sha256, questions = NULL) {
  sources <- DBI::dbGetQuery(qda_con(), "SELECT frozen_text, meta_json FROM sources WHERE format = 'survey'")
  details <- lapply(sources$meta_json, .read_details)
  from_other_file <- vapply(details, function(detail) {
    !is.null(detail$respondent) && !identical(detail$survey_sha256, sha256)
  }, logical(1))
  if (length(questions)) {
    question_lines <- paste0(.question_line(questions), "\n")
    from_other_file <- from_other_file & vapply(.mark_utf8(sources$frozen_text), function(text) {
      any(vapply(question_lines, grepl, logical(1), x = text, fixed = TRUE))
    }, logical(1))
  }
  known_ids <- vapply(details[from_other_file], function(detail) detail$respondent, character(1))
  ids %in% known_ids | shown_ids %in% known_ids
}

#' The code of one survey question: an existing one or a new one. Long
#' questions have a shortened label, so different questions can share it
#' (the second one then gets the label "... (2)"). Whether an existing code
#' belongs to the question is seen from the text: the line above its codings.
#' In: `label` (shortened question), `question` (full text), `parent_id`,
#' `used_ids` (codes of the other questions of this import). Out: the code id.
#' @noRd
.question_code <- function(label, question, parent_id, used_ids) {
  siblings <- DBI::dbGetQuery(qda_con(), "SELECT id, label FROM codes WHERE parent_id = ?",
                              params = list(parent_id))
  siblings$label <- .mark_utf8(siblings$label)
  candidate <- label <- .clean_code_label(label); counter <- 1L   # as qda_code_add() stores it
  # .is_label(): a project from before 0.11.0.9029 can hold the label with "u" + two dots
  while (any(same <- .is_label(siblings$label, candidate))) {
    code_id <- siblings$id[same][1]
    if (!code_id %in% used_ids && .code_has_question(code_id, question)) return(code_id)
    counter <- counter + 1L
    candidate <- sprintf("%s (%d)", label, counter)
  }
  qda_code_add(candidate, parent = parent_id)$id
}

#' TRUE if a code has no codings yet, or if `question` is the line above at
#' least one of them (the way .survey_doc() writes the documents).
#' @noRd
.code_has_question <- function(code_id, question) {
  codings <- DBI::dbGetQuery(qda_con(), "SELECT source_id, start FROM codings WHERE code_id = ?",
                             params = list(code_id))
  if (nrow(codings) == 0) return(TRUE)
  line <- paste0("\n", .question_line(question), "\n")
  from <- pmax(1L, codings$start - nchar(line) + 1L)
  above <- paste0("\n", .passages(codings$source_id, from, codings$start - 1L))
  any(endsWith(above, line))
}

#' A question as one line, as it stands in the document.
#' @noRd
.question_line <- function(question) stringi::stri_trans_nfc(gsub("\\s+", " ", question))

#' Guess the role of every column: "id", "text" (open answers), "variable"
#' or "ignore". "No answer" values (`missing`) count as empty.
#' @param survey data.frame from .read_survey()
#' @return data.frame per column: column, answers, distinct, mean_chars,
#'   max_chars, example, role
#' @noRd
.survey_roles <- function(survey, missing = .survey_missing_default) {
  n_rows <- nrow(survey)
  date_pattern <- "^(\\d{4}[-/.]\\d{1,2}[-/.]\\d{1,2}|\\d{1,2}[./]\\d{1,2}[./]\\d{2,4})([ T]\\d{1,2}:\\d{2}.*)?$"
  column_info <- lapply(names(survey), function(column) {
    values <- survey[[column]]
    answered <- .survey_blank(values[nzchar(values)], missing); answered <- answered[nzchar(answered)]
    data.frame(column = column, answers = length(answered), distinct = length(unique(answered)),
               mean_chars = if (length(answered)) mean(nchar(answered)) else 0,
               max_chars = if (length(answered)) max(nchar(answered)) else 0,
               dates = length(answered) > 0 && mean(grepl(date_pattern, answered)) >= 0.8,
               example = if (length(answered)) substr(answered[which.max(nchar(answered))], 1, 80) else "",
               stringsAsFactors = FALSE)
  })
  column_info <- do.call(rbind, column_info)
  roles <- rep("ignore", nrow(column_info))
  # stringi, not grepl(ignore.case = TRUE): on a computer set to Turkish, I and i are
  # different letters, and "ResponseId" was not found (ST-103)
  id_name <- stringi::stri_detect_regex(
    column_info$column, case_insensitive = TRUE,
    "^(id|respondent|respondent[ _]?id|case|caseid|lfdn|response[ _]?id|participant|teilnehmer\\w*|fall|nr)$")
  unique_full <- column_info$answers == n_rows & column_info$distinct == n_rows & n_rows > 0
  id_column <- which(id_name & unique_full)[1]
  if (!is.na(id_column)) roles[id_column] <- "id"
  # open answers: long texts, mostly different from each other (a long
  # category label with 3 values stays a variable; an optional comment
  # field answered by only a few people is still text); dates never
  is_long <- column_info$mean_chars >= 25 | column_info$max_chars >= 80
  is_text <- is_long & !column_info$dates &
    (column_info$distinct > 3 | (column_info$answers > 0 & column_info$distinct >= 0.6 * column_info$answers)) &
    column_info$distinct > 0.3 * column_info$answers & roles == "ignore"
  roles[is_text] <- "text"
  # variables: 2 to 30 different values, but not one per respondent (time
  # stamps, IP addresses, e-mail ... are left out); an id-like column with
  # gaps or doubles is no variable either
  per_row <- column_info$distinct == column_info$answers & column_info$answers > 3
  is_variable <- roles == "ignore" & column_info$distinct >= 2 & column_info$distinct <= 30 & !per_row &
    !column_info$dates & !id_name
  roles[is_variable] <- "variable"
  column_info$role <- roles
  column_info$dates <- NULL
  column_info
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
  .check_path(file, argument = "file"); .check_string(name, "name", null_ok = TRUE)
  survey <- .read_survey(file, sheet, name)
  roles <- .survey_roles(survey, missing)
  result <- tibble::tibble(column = roles$column, role = roles$role, answers = as.integer(roles$answers),
                           distinct = as.integer(roles$distinct), mean_chars = round(roles$mean_chars, 1),
                           example = roles$example)
  attr(result, "rows") <- nrow(survey)
  result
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
#'   answers, the questions, the ids, the variables and the file name are
#'   replaced before the text is frozen; the survey file is then not copied to
#'   `originals/`.
#' @param skip_known_ids Logical; leave out people whose id is in the project
#'   already, from another survey file. For a newer export of the same survey:
#'   it holds everybody from the first one again, and only the new people are
#'   added. Texts and variables of the others stay as they are. Needs the column
#'   `id`; people without an id are always imported. Leave it `FALSE` for a
#'   different survey that uses the same ids (e.g. 1, 2, 3).
#' @return Invisibly, a tibble of the new documents (`id`, `name`, `format`,
#'   `chars`, `status`), like [qda_import()]. Attribute `"skipped"`: number
#'   of respondents without answers or already imported. A warning says when
#'   a survey file that is in the project already adds documents again, or when
#'   ids are in the project from another survey file.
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
                              missing = .survey_missing_default, skip_known_ids = FALSE) {
  con <- qda_con()
  .check_path(file, argument = "file"); .check_string(name, "name", null_ok = TRUE)
  if (!is.null(id) && length(id) != 1) stop("`id` must be the name of one column.", call. = FALSE)
  .check_flag(code_questions, "code_questions"); .check_flag(skip_known_ids, "skip_known_ids")
  key <- .import_key(pseudonyms)   # R/pseudonymise.R
  pseudonymise <- function(texts, in_file_name = FALSE) {
    if (length(key)) .pseudo_apply(texts, key, in_file_name)$text else texts
  }
  n_pseudo <- 0L
  file <- normalizePath(file, mustWork = TRUE)
  file_name <- basename(name %||% file)
  survey <- .read_survey(file, sheet, file_name)
  roles <- .survey_roles(survey, missing)
  if (is.null(text)) text <- roles$column[roles$role == "text"]
  if (is.null(vars)) vars <- roles$column[roles$role == "variable"]
  if (is.null(id)) id <- roles$column[roles$role == "id"][1]
  text <- as.character(text); vars <- as.character(vars)
  unknown_columns <- setdiff(c(text, vars, stats::na.omit(id)), names(survey))
  if (length(unknown_columns))
    stop(sprintf("Column(s) not in the survey: %s", paste(unknown_columns, collapse = ", ")), call. = FALSE)
  if (length(text) == 0) stop("No column with open answers: give `text`.", call. = FALSE)
  has_id_column <- !is.na(id %||% NA) && nzchar(id %||% "")
  respondent_ids <- if (has_id_column) survey[[id]] else sprintf("%03d", seq_len(nrow(survey)))
  # a row number is no id: in another file, somebody else can stand in that row
  own_id <- has_id_column & nzchar(respondent_ids)
  if (isTRUE(skip_known_ids) && !has_id_column)
    stop(.t("Bekannte Personen lassen sich nur mit einer ID-Spalte \u00fcberspringen: Eine Zeilennummer sagt nicht, wer es ist."), call. = FALSE)
  respondent_ids[!nzchar(respondent_ids)] <- sprintf("row%03d", which(!nzchar(respondent_ids)))
  prefix <- prefix %||% sub("\\.[A-Za-z0-9]+$", "", file_name)
  # from here on only the replaced names: file name, questions and variable
  # names are stored in the project too
  file_name <- pseudonymise(file_name, in_file_name = TRUE)
  questions <- pseudonymise(text)
  var_names <- make.unique(pseudonymise(vars), sep = " ")
  # ids are written like file names ("anna_schmidt")
  shown_ids <- pseudonymise(respondent_ids, in_file_name = TRUE)
  sha256 <- digest::digest(file, algo = "sha256", file = TRUE)
  known_respondents <- vapply(DBI::dbGetQuery(con, "SELECT meta_json FROM sources")$meta_json,
                              function(meta_json) {
                                meta <- .read_details(meta_json)
                                if (is.null(meta$survey_sha256)) "" else paste(meta$survey_sha256, meta$respondent)
                              },
                              character(1))
  file_known <- any(startsWith(known_respondents, paste0(sha256, " ")))
  # the same people from another file, e.g. an older export (F-18)
  in_other_survey <- .survey_known_people(respondent_ids, shown_ids, sha256,
                                          if (!has_id_column) unique(c(text, questions)))
  repeated <- 0L   # how many of them are added again
  # original survey file, once
  originals_dir <- file.path(project_dir(), "originals")
  dir.create(originals_dir, recursive = TRUE, showWarnings = FALSE)
  # the same file was imported before: its original, if that is still there
  original_path <- if (!length(key)) .survey_original(sha256)
  original_copied <- FALSE
  if (!length(key) && is.null(original_path)) {
    original_name <- .unique_name(file_name, list.files(originals_dir))
    original_copied <- .copy_file(file, file.path(originals_dir, original_name))
    if (original_copied) original_path <- file.path("originals", original_name)
  }
  taken_names <- DBI::dbGetQuery(con, "SELECT name FROM sources")$name
  rows <- list(); skipped <- 0L; known <- 0L; answer_blocks <- list()
  # documents, codes and codings are one step: importing again would skip
  # documents that are there already, and their answers would stay uncoded
  tryCatch(.in_one_step({
    for (row in seq_len(nrow(survey))) {
      # also by the id as it stands in the file: imported before without a key
      # list, the person is in the project under the real name (ST-28)
      if (any(paste(sha256, c(shown_ids[row], respondent_ids[row])) %in% known_respondents)) {
        skipped <- skipped + 1L; known <- known + 1L
        next
      }
      if (in_other_survey[row] && own_id[row] && isTRUE(skip_known_ids)) { skipped <- skipped + 1L; next }
      answers <- .survey_answers(survey, text, row, missing)
      if (length(key)) {
        pseudonymised <- .pseudo_apply(answers, key)
        answers <- pseudonymised$text; n_pseudo <- n_pseudo + sum(pseudonymised$counts)
      }
      answered <- nzchar(answers)
      if (!any(answered)) { skipped <- skipped + 1L; next }
      repeated <- repeated + in_other_survey[row]
      document <- .survey_doc(questions[answered], answers[answered])
      body <- document$body; answer_start <- document$a_start; answer_end <- document$a_end
      doc_name <- .clean_code_label(pseudonymise(paste0(prefix, "_", respondent_ids[row]), in_file_name = TRUE))
      doc_name <- .unique_name(doc_name, taken_names)
      taken_names <- c(taken_names, doc_name)
      doc_vars <- if (length(vars))
        stats::setNames(as.list(vapply(vars, function(column) survey[[column]][row], character(1))), var_names)
      else list()
      doc_vars <- lapply(doc_vars, .survey_blank, missing)
      doc_vars <- lapply(doc_vars[nzchar(unlist(doc_vars))], pseudonymise)
      meta <- list(file = doc_name, original = original_path,
                   survey = file_name, survey_sha256 = sha256, respondent = shown_ids[row], format = "survey",
                   imported_at = .now(), variables = doc_vars,
                   pseudonymised = if (length(key)) TRUE else NULL)
      DBI::dbExecute(con, "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, ?, ?, ?)",
                     params = list(doc_name, "survey", body, as.character(.to_json(meta))))
      source_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      answer_blocks[[length(answer_blocks) + 1]] <- data.frame(sid = source_id, question = text[answered],
                                                               start = answer_start, end = answer_end,
                                                               stringsAsFactors = FALSE)
      rows[[length(rows) + 1]] <- tibble::tibble(id = as.integer(source_id), name = doc_name, format = "survey",
                                                 chars = nchar(body, type = "chars"), status = "ok")
    }
    result <- if (length(rows)) do.call(rbind, rows) else
      tibble::tibble(id = integer(), name = character(), format = character(), chars = integer(), status = character())
    log_event("import", list(survey = file_name, documents = nrow(result), skipped = skipped,
                             questions = length(text), variables = length(vars),
                             pseudonymised = if (length(key)) n_pseudo else NULL,
                             desc = sprintf(.t("Umfrage importiert: %s (%d Dokumente, %d offene Fragen)"),
                                            file_name, nrow(result), length(text))))
    # optional: one code per question, every answer coded with it (one undo step)
    if (isTRUE(code_questions) && length(answer_blocks)) {
      answer_table <- do.call(rbind, answer_blocks)
      parent_label <- .t("Fragen")
      code_tree <- .code_categories()
      parent_id <- code_tree$id[code_tree$label == parent_label & code_tree$depth == 1L][1]
      if (is.na(parent_id)) parent_id <- qda_code_add(parent_label)$id
      question_label <- function(question) {
        question <- gsub("\\s+", " ", pseudonymise(question))
        if (nchar(question) > 60) paste0(substr(question, 1, 59), "\u2026") else question
      }
      question_code_ids <- integer()   # question -> code id
      for (question in unique(answer_table$question)) {
        full_question <- questions[match(question, text)]
        question_code_ids[[question]] <- .question_code(question_label(question), full_question,
                                                        parent_id, used_ids = question_code_ids)
      }
      new_ids <- integer(nrow(answer_table))
      for (answer_row in seq_len(nrow(answer_table))) {
        DBI::dbExecute(con, "INSERT INTO codings (source_id, code_id, start, end, memo) VALUES (?, ?, ?, ?, '')",
                       params = list(answer_table$sid[answer_row],
                                     as.integer(question_code_ids[[answer_table$question[answer_row]]]),
                                     as.integer(answer_table$start[answer_row]),
                                     as.integer(answer_table$end[answer_row])))
        new_ids[answer_row] <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      }
      log_event("coding_add", list(survey = file_name, by_question = TRUE, n = length(new_ids)),
                changes = list(.change_record("codings", .snapshot_rows("codings", integer()),
                                              .snapshot_rows("codings", new_ids))),
                desc = sprintf(.t("Antworten nach Frage codiert: %d Stellen"), length(new_ids)))
    }
  }), error = function(error) {
    if (original_copied) unlink(file.path(originals_dir, original_name), expand = FALSE)
    stop(error)
  })
  if (original_copied && nrow(result) == 0) unlink(file.path(originals_dir, original_name), expand = FALSE)
  if (!length(key) && is.null(original_path) && nrow(result) > 0) .warn_no_original(file_name)   # R/import.R
  if (skipped > 0) {
    message(sprintf(.t("%d Zeile(n) \u00fcbersprungen: ohne Antwort oder schon importiert (deren Text bleibt, wie er ist)."),
                    skipped))
  }
  if (length(key)) .warn_not_pseudonymised(known)   # R/pseudonymise.R
  # the same file, but new people: another id column, or before with a key list
  # and now without. They cannot be recognised, so say it (ST-28)
  again <- if (file_known) nrow(result) else 0L
  if (again > 0) warning(.survey_again_text(again), call. = FALSE)
  if (repeated > 0 && again == 0) warning(.survey_repeated_text(repeated), call. = FALSE)
  attr(result, "skipped") <- skipped
  attr(result, "known") <- known
  attr(result, "again") <- again
  attr(result, "repeated") <- if (again == 0) repeated else 0L
  invisible(result)
}

#' The original of a survey file that is in the project already. In: `sha256` (of the
#' file). Out: its path relative to the project folder, NULL if there is none:
#' not imported yet, imported with a key list, not copied or deleted (ST-104).
#' @noRd
.survey_original <- function(sha256) {
  details <- lapply(DBI::dbGetQuery(qda_con(), "SELECT meta_json FROM sources")$meta_json, .read_details)
  same_file <- Filter(function(detail) identical(as.list(detail)$survey_sha256, sha256), details)
  originals <- unlist(lapply(same_file, function(detail) detail$original))
  originals <- file.path("originals", basename(as.character(originals[!is.na(originals)])))
  originals <- originals[file.exists(file.path(project_dir(), originals))]
  if (length(originals)) originals[1] else NULL
}

#' The message when a survey file that is in the project already adds documents
#' again. In: `n` (number of new documents).
#' @noRd
.survey_again_text <- function(n) {
  sprintf(.t("Diese Umfrage war schon im Projekt, und es sind %d neue Dokument(e) dazugekommen. Bitte pr\u00fcfe, ob Personen jetzt doppelt vorkommen (andere ID-Spalte oder andere Zuordnungsliste als beim ersten Mal). Dokumente lassen sich nicht l\u00f6schen: Hilfe bietet ein Backup oder ein neues Projekt."),
          n)
}

#' The message when people were added whose ids are in the project from another
#' survey file. In: `n` (number of new documents).
#' @noRd
.survey_repeated_text <- function(n) {
  sprintf(.t("%d Person(en) haben eine ID, die es im Projekt schon aus einer anderen Umfrage-Datei gibt. War das ein neuerer Export derselben Umfrage, sind sie jetzt doppelt im Projekt. Dann hilft ein Backup von vorher; importiere danach noch einmal und \u00fcberspringe die schon vorhandenen Personen (in R: skip_known_ids = TRUE)."),
          n)
}
