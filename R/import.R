# jellyqda :: import.R -- qda_import(): txt/md/docx/pdf -> UTF-8 frozen text
# SHA-256 dedup (same content is never imported twice), originals copied to
# originals/ under the display name (names= arg, e.g. real upload names),
# broken PDFs import with a warning. Text is FROZEN here and never re-read.
# Optional pseudonymisation before freezing: R/pseudonymise.R.

# Import engine --------------------------------------------------------------
# txt / md / docx / pdf are first-class formats; everything is normalized to
# UTF-8 and FROZEN into sources.frozen_text at import time. The text is never
# re-extracted afterwards, so offsets stay stable (concept section 4).

#' Import text files into the active project (text gets frozen)
#'
#' Reads `.txt`, `.md`, `.docx` and `.pdf` files, normalizes them to UTF-8 and
#' stores the text permanently in the `sources` table (`frozen_text`). The
#' original file is copied unchanged into `originals/` next to the project
#' file. Files whose content hash was already imported are skipped, so text is
#' extracted exactly once per file.
#'
#' A *different* file with a name that is already taken (e.g.
#' `a/interview.txt` and `b/interview.txt`) is imported under a unique name
#' such as `interview (2).txt`, so no original is ever overwritten and every
#' source can still be addressed by its name.
#'
#' PDFs without a usable text layer are imported with a warning (the original
#' remains the source of truth; consider manual OCR, e.g. tesseract).
#'
#' @param files Character vector of file paths.
#' @param copy_originals Logical; copy the original files into `originals/`.
#' @param names Optional character vector of display names (one per file) --
#'   e.g. the original file names when importing uploads whose temp paths are
#'   meaningless (`0.pdf`, ...). Defaults to `basename(files)`.
#' @param segments How the new documents are divided into segments:
#'   `"blankline"` (paragraphs, default), `"speaker"` (one segment per
#'   speaker turn, e.g. `"[00:01:12] P: ..."`) or `"line"`. Can be changed
#'   later with [qda_segments_set()]; see also [qda_segment_split()].
#' @param pseudonyms Optional key list for pseudonymisation (see
#'   [qda_pseudonyms()]): names of people, places, organisations ... are
#'   replaced in the text -- and in the document name -- BEFORE the text is
#'   frozen. The key list itself is not stored in the project, and the
#'   original files are not copied to `originals/` (they contain the real
#'   names). Check the list first with [qda_pseudonymise_preview()].
#' @return A tibble with one row per input file: `id`, `name`, `format`,
#'   `chars`, `status`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' files <- system.file("extdata", c("interview_01.txt", "interview_02.md", "interview_03.docx"),
#'                      package = "jellyqda")
#' qda_import(files)
#' qda_import(system.file("extdata", "fieldnotes.pdf", package = "jellyqda"),
#'            segments = "line")                  # one segment per line
#' qda_sources()
#' f <- file.path(tempdir(), "interview_anna.txt")
#' writeLines(c("I: Anna, how did you start?", "Anna: In Hamburg, with Ben."), f)
#' qda_import(f, pseudonyms = c("Anna" = "[Person A]", "Hamburg" = "[City 1]", "Ben" = "[Person B]"))
#' qda_sources()$name[5]           # the name is pseudonymised too
#' qda_close()
qda_import <- function(files, copy_originals = TRUE, names = NULL,
                       segments = c("blankline", "speaker", "line"), pseudonyms = NULL) {
  segments <- match.arg(segments)
  .check_flag(copy_originals, "copy_originals")
  key <- .import_key(pseudonyms)   # R/pseudonymise.R
  if (length(key) && isTRUE(copy_originals)) {
    copy_originals <- FALSE
    message("Pseudonymised import: the original files are not copied to originals/ (they contain the real names).")
  }
  con <- qda_con()
  files <- normalizePath(as.character(files), mustWork = TRUE)
  rows <- list()
  for (file_no in seq_along(files)) {
    file <- files[file_no]
    display_name <- if (!is.null(names) && file_no <= length(names) && !is.na(names[file_no]) &&
                        nzchar(names[file_no])) {
      basename(names[file_no])  # display name (original upload name), path-safe
    } else {
      basename(file)
    }
    file_format <- tolower(tools::file_ext(file))
    if (!file_format %in% c("txt", "md", "docx", "pdf")) {
      stop(sprintf("Unsupported format '.%s' (%s). Supported: txt, md, docx, pdf.",
                   file_format, basename(file)), call. = FALSE)
    }
    sha256 <- digest::digest(file, algo = "sha256", file = TRUE)
    known <- vapply(
      DBI::dbGetQuery(con, "SELECT meta_json FROM sources")$meta_json,
      function(meta_json) isTRUE(.read_details(meta_json)$sha256 == sha256),
      logical(1)
    )
    if (any(known)) {
      rows[[length(rows) + 1]] <- tibble::tibble(
        id = NA_integer_, name = display_name, format = file_format,
        chars = NA_integer_,
        status = "already imported -- text stays frozen, skipped"
      )
      next
    }
    extracted <- switch(file_format,
                        txt = , md = .read_text_file(file),
                        docx = .read_docx_file(file),
                        pdf = .read_pdf_file(file)
    )
    text <- .normalize_text(extracted$text)
    n_pseudo <- NA_integer_
    if (length(key)) {
      pseudonymised <- .pseudo_document(text, display_name, key)
      text <- pseudonymised$text; display_name <- pseudonymised$name; n_pseudo <- sum(pseudonymised$counts)
    }
    has_warning <- isTRUE(extracted$warn)
    if (has_warning && file_format == "pdf") {   # a damaged .docx has already warned (.read_docx_file)
      # nothing is copied for a pseudonymised document (EN-8)
      kept <- if (isTRUE(copy_originals)) " Original kept in originals/;" else " The original is not copied to originals/;"
      warning(sprintf(
        "'%s': PDF has no usable text layer (only %d chars extracted).%s consider manual OCR (tesseract) and re-import.",
        display_name, nchar(text, type = "chars"), kept), call. = FALSE)
    }
    # a different file with the same name (e.g. a/interview.txt and
    # b/interview.txt) gets a unique name "interview (2).txt": otherwise its
    # original would overwrite the first one in originals/ and the name would
    # no longer identify the source
    originals_dir <- file.path(project_dir(), "originals")
    taken_names <- DBI::dbGetQuery(con, "SELECT name FROM sources")$name
    if (isTRUE(copy_originals)) taken_names <- c(taken_names, list.files(originals_dir))
    display_name <- .unique_name(.clean_code_label(display_name), taken_names)   # NFC (EN-37), R/codes.R
    original_path <- NA_character_
    if (isTRUE(copy_originals)) {
      dir.create(originals_dir, recursive = TRUE, showWarnings = FALSE)
      if (.copy_file(file, file.path(originals_dir, display_name))) {
        original_path <- file.path("originals", display_name)
      } else {
        .warn_no_original(display_name)
      }
    }
    meta <- list(
      file = display_name, original = original_path, sha256 = sha256,
      encoding = extracted$encoding, pages = extracted$pages,
      format = file_format, imported_at = .now(),
      pseudonymised = if (!is.na(n_pseudo)) TRUE else NULL
    )
    tryCatch(.in_one_step({
      DBI::dbExecute(
        con,
        "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, ?, ?, ?)",
        params = list(display_name, file_format, text, .to_json(meta))
      )
      source_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      log_event("import", list(
        source_id = source_id, file = display_name, format = file_format,
        chars = nchar(text, type = "chars"), sha256 = sha256, warning = has_warning,
        pseudonymised = if (!is.na(n_pseudo)) n_pseudo else NULL      # only the number, never the names
      ))
    }), error = function(error) {
      # not in the project: no original left behind either
      if (!is.na(original_path)) unlink(file.path(project_dir(), original_path), expand = FALSE)
      stop(error)
    })
    rows[[length(rows) + 1]] <- tibble::tibble(
      id = source_id, name = display_name, format = file_format,
      chars = nchar(text, type = "chars"),
      status = if (has_warning) "imported with warning (broken text layer?)"
               else if (!is.na(n_pseudo)) sprintf("ok, pseudonymised (%d replacements)", n_pseudo) else "ok"
    )
  }
  if (length(rows) == 0) {
    return(tibble::tibble(id = integer(), name = character(), format = character(),
                          chars = integer(), status = character()))
  }
  result <- do.call(rbind, rows)
  if (length(key)) .warn_not_pseudonymised(sum(is.na(result$id)))   # R/pseudonymise.R
  # segmentation rule for the NEW documents only (skipped re-imports keep
  # their segments); blank lines = automatic, nothing to store
  if (segments != "blankline") {
    for (source_id in result$id[!is.na(result$id)]) qda_segments_set(source_id, segments)
  }
  result
}

#' Say that an original is not in originals/, and so not in the backups (ST-100, ST-104).
#' The warning has a class of its own: the app shows it (R/app_server_documents.R,
#' R/app_server_survey.R). In: `name` (of the file).
#' @noRd
.warn_no_original <- function(name) {
  warning(warningCondition(sprintf(.t("Das Original konnte nicht nach originals/ kopiert werden: %s. Ist die Festplatte voll oder der Ordner schreibgesch\u00fctzt?"),
                                   name), class = "jellyqda_no_original"))
}

#' `name`, or "stem (2).ext", "stem (3).ext", ... if `name` is in `taken`
#' (compared case-insensitively, as on Windows and macOS file systems, and by
#' the same letters: "\u00fc" can be one character or two, EN-37).
#' @noRd
.unique_name <- function(name, taken) {
  compared <- function(names) tolower(.clean_code_label(names))   # R/codes.R
  taken <- compared(taken)
  if (!compared(name) %in% taken) return(name)
  extension <- tools::file_ext(name)
  stem <- if (nzchar(extension)) substr(name, 1, nchar(name) - nchar(extension) - 1) else name
  counter <- 2L
  repeat {
    candidate <- paste0(stem, " (", counter, ")", if (nzchar(extension)) paste0(".", extension) else "")
    if (!compared(candidate) %in% taken) return(candidate)
    counter <- counter + 1L
  }
}

#' Read a txt/md file as raw bytes, detect the encoding, convert to UTF-8.
#' A byte order mark is not part of the text: UTF-16 files (LE/BE) are
#' decoded by their BOM, a UTF-8 BOM is dropped -- otherwise it would become
#' character 1 of the frozen text and shift every exported position.
#' @param path file path
#' @return list(text, encoding, pages = NA)
#' @noRd
.read_text_file <- function(path) {
  bytes <- readBin(path, what = "raw", n = file.info(path)$size)
  if (length(bytes) == 0) return(list(text = "", encoding = "UTF-8", pages = NA_integer_))
  if (length(bytes) >= 2 &&
      (identical(bytes[1:2], as.raw(c(0xff, 0xfe))) || identical(bytes[1:2], as.raw(c(0xfe, 0xff))))) {
    encoding <- if (bytes[1] == as.raw(0xff)) "UTF-16LE" else "UTF-16BE"
    text <- iconv(list(bytes[-(1:2)]), from = encoding, to = "UTF-8")
    if (!is.na(text)) return(list(text = text, encoding = encoding, pages = NA_integer_))
  }
  if (length(bytes) >= 3 && identical(bytes[1:3], as.raw(c(0xef, 0xbb, 0xbf)))) bytes <- bytes[-(1:3)]
  if (length(bytes) == 0) return(list(text = "", encoding = "UTF-8", pages = NA_integer_))
  if (stringi::stri_enc_isutf8(bytes)) {
    return(list(text = rawToChar(bytes), encoding = "UTF-8", pages = NA_integer_))
  }
  guess <- readr::guess_encoding(bytes, n_max = 5000)
  encoding <- guess$encoding[which.max(guess$confidence)]
  chars <- tryCatch(rawToChar(bytes), error = function(e) rawToChar(bytes[bytes != as.raw(0)]))
  text <- tryCatch(iconv(chars, from = encoding, to = "UTF-8"), error = function(e) NA_character_)
  if (is.na(text)) text <- chars
  list(text = text, encoding = encoding, pages = NA_integer_)
}

#' Extract paragraph text from a .docx via officer.
#' @param path file path
#' @return list(text, encoding, pages = NA); `warn = TRUE` if the file is unreadable
#' @noRd
.read_docx_file <- function(path) {
  # a damaged or fake .docx (not a Word ZIP) is handled like a broken PDF:
  # imported with a warning instead of an internal zip/xml error (ST-5)
  paragraphs <- tryCatch(suppressWarnings(officer::docx_summary(officer::read_docx(path))),
                         error = function(e) NULL)
  if (is.null(paragraphs)) {
    warning(sprintf("'%s': not a readable Word file (.docx); is it damaged or another format?",
                    basename(path)), call. = FALSE)
    return(list(text = "", encoding = "UTF-8", pages = NA_integer_, warn = TRUE))
  }
  text <- paste(paragraphs$text[!is.na(paragraphs$text) & nzchar(paragraphs$text)], collapse = "\n\n")
  list(text = text, encoding = "UTF-8", pages = NA_integer_)
}

#' Extract text from a PDF via pdftools; flag broken text layers.
#' @param path file path
#' @return list(text, encoding, pages = number of pages, warn = TRUE if almost no text)
#' @noRd
.read_pdf_file <- function(path) {
  pages <- tryCatch(
    pdftools::pdf_text(path),
    error = function(e) {
      warning(sprintf("'%s': PDF could not be read (%s).", basename(path), conditionMessage(e)),
              call. = FALSE)
      character(0)
    }
  )
  text <- paste(pages, collapse = "\n\n")
  list(text = text, encoding = "UTF-8", pages = length(pages),
       warn = nchar(trimws(text), type = "chars") < 10)
}

#' Normalize extracted text: line endings, Unicode NFC, no leading byte order
#' mark, no trailing blanks. Offsets always refer to this normalized, frozen text.
#' @param text character vector
#' @return normalized character vector, marked as UTF-8
#' @noRd
.normalize_text <- function(text) {
  # stringi works in UTF-8 whatever the locale; base sub() with a non-ASCII
  # pattern fails in a C/POSIX locale ("input string 1 is invalid")
  text <- stringi::stri_replace_first_regex(text, "^\\x{FEFF}", "")
  text <- gsub("\r\n?", "\n", text)
  text <- stringi::stri_trans_nfc(text)
  text <- sub("[ \t\n]+$", "", text)
  Encoding(text) <- "UTF-8"
  text
}
