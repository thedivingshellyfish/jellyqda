# jellyqda :: pseudonymise.R -- replace names while importing
#
#   qda_pseudonyms()            read a key list (CSV / Excel / "A = B" lines /
#                               named vector) into original -> replacement
#   qda_pseudonymise_preview()  how often each name would be replaced, per
#                               file, without importing anything
#   .pseudo_apply()             the replacement itself (used by qda_import()
#                               and qda_import_survey(), argument pseudonyms)
#
# The text of a document is frozen at import and can never be changed
# afterwards (offsets must stay stable). So pseudonymisation has to happen
# BEFORE the text is frozen -- that is what this file is for.
# What is NOT stored anywhere in the project: the key list, the original
# names, the original file (originals/ is skipped for pseudonymised
# imports). The audit trail only records how many replacements were made.
# Keep your key list in a separate, safe place.

#' Read a key list for pseudonymisation
#'
#' A key list says which real names (people, places, organisations ...) are
#' replaced by which placeholder. It can be
#' * a CSV, TSV or Excel file with two columns: original, replacement (a
#'   header line is fine),
#' * text lines like `"Anna Schmidt = [Person A]"`,
#' * a named character vector `c("Anna Schmidt" = "[Person A]")`.
#'
#' Longer names are replaced first, so "Anna Schmidt" wins over "Anna".
#' A file that does not exist or a line without `=` is an error. Save a CSV
#' as UTF-8 if you can; other files are read as Windows-1252, with a warning.
#'
#' @param x The key list (see above).
#' @param whole_word Logical; only replace whole words (default `TRUE`, so
#'   "Ina" does not hit "Martina").
#' @param ignore_case Logical; also replace "ANNA" and "anna" (default
#'   `FALSE`).
#' @return A named character vector (names = originals) with the matching
#'   options as attributes; pass it to `qda_import(pseudonyms = ...)`.
#' @seealso [qda_import()], [qda_pseudonymise_preview()]
#' @export
#' @examples
#' key <- qda_pseudonyms(c("Anna Schmidt = [Person A]", "Hamburg = [City 1]", "Anna = [Person A]"))
#' key
#' f <- file.path(tempdir(), "key.csv")
#' writeLines(c("original,replacement", "Anna Schmidt,[Person A]"), f)
#' qda_pseudonyms(f)
qda_pseudonyms <- function(x, whole_word = TRUE, ignore_case = FALSE) {
  if (!is.null(attr(x, "jq_pseudonyms"))) return(x)
  key <- if (!is.null(names(x)) && all(nzchar(names(x)))) {
    stats::setNames(as.character(x), names(x))
  } else if (length(x) == 1 && file.exists(x)) {
    .read_key_file(x)
  } else {
    lines <- trimws(unlist(strsplit(as.character(x), "\n", fixed = TRUE)))
    lines <- lines[nzchar(lines)]
    # a line that cannot be read stops here (also the path of a file that does
    # not exist): leaving it out would import a real name in plain text
    unreadable <- lines[!.is_key_line(lines)]
    # a path can contain "=" itself ("C:/a=b/key.csv"): not a name either
    if (length(x) == 1 && length(lines) == 1 && grepl("\\.(csv|tsv|txt|xlsx|xls)$", lines, ignore.case = TRUE)) {
      unreadable <- lines
    }
    if (length(unreadable)) {
      stop(sprintf(.t("Zuordnungsliste: \u201e%s\u201c ist weder eine vorhandene Datei noch eine Zeile \u201eOriginal = Ersatz\u201c."),
                   unreadable[1]), call. = FALSE)
    }
    key_value_pairs <- regmatches(lines, regexpr("=", lines, fixed = TRUE), invert = TRUE)
    stats::setNames(trimws(vapply(key_value_pairs, `[`, character(1), 2)),
                    trimws(vapply(key_value_pairs, `[`, character(1), 1)))
  }
  key <- key[nzchar(names(key))]
  names(key) <- stringi::stri_trans_nfc(names(key)); key[] <- stringi::stri_trans_nfc(key)
  key <- key[!duplicated(names(key))]
  key <- key[order(-nchar(names(key)), names(key))]          # longest first
  structure(key, jq_pseudonyms = TRUE, whole_word = isTRUE(whole_word), ignore_case = isTRUE(ignore_case))
}

#' Which lines have the form "Original = Replacement"? In: `lines`. Out: logical.
#' @noRd
.is_key_line <- function(lines) grepl("^\\s*[^=\\s][^=]*=", lines, perl = TRUE)

#' Read a key list from a CSV, TSV or Excel file.
#' In: `path`. Out: named character vector (original -> replacement).
#' @noRd
.read_key_file <- function(path) {
  extension <- tolower(tools::file_ext(path))
  key_table <- if (extension %in% c("xlsx", "xls")) {
    if (!requireNamespace("readxl", quietly = TRUE))
      stop("Reading Excel files needs the package 'readxl'.", call. = FALSE)
    as.data.frame(readxl::read_excel(path, col_names = FALSE, col_types = "text"))
  } else {
    text <- .read_key_text(path)
    separator <- if (extension == "tsv") "\t" else if (grepl("^[^\n]*;", text)) ";" else ","
    utils::read.delim(text = text, sep = separator, header = FALSE, colClasses = "character",
                      encoding = "UTF-8", quote = "\"", strip.white = TRUE)
  }
  if (ncol(key_table) < 2) stop("The key list needs two columns: original, replacement.", call. = FALSE)
  key_table[] <- lapply(key_table, function(column) .mark_utf8(as.character(column)))
  key_table <- key_table[!is.na(key_table[[1]]) & nzchar(key_table[[1]]), , drop = FALSE]
  headings <- c("original", "name", "real", "klarname", "von", "from")
  if (nrow(key_table) && tolower(key_table[[1]][1]) %in% headings) key_table <- key_table[-1, , drop = FALSE]
  stats::setNames(ifelse(is.na(key_table[[2]]), "", key_table[[2]]), key_table[[1]])
}

#' The text of a key list file in UTF-8, without byte order mark. Excel often
#' saves CSV files as Windows-1252. The encoding is not guessed from the few
#' letters of a short list: a wrong guess would leave real names in the
#' project. So everything that is not Unicode is read as Windows-1252, and a
#' warning shows a name to check.
#' In: `path`. Out: one string.
#' @noRd
.read_key_text <- function(path) {
  bytes <- readBin(path, "raw", file.info(path)$size)
  has_utf16_mark <- length(bytes) >= 2 &&
    (all(bytes[1:2] == as.raw(c(0xff, 0xfe))) || all(bytes[1:2] == as.raw(c(0xfe, 0xff))))
  is_unicode <- has_utf16_mark || stringi::stri_enc_isutf8(bytes)
  # five bytes do not exist in Windows-1252 (the file has another encoding,
  # e.g. an old DOS one). Checked here: iconv() reports them on Linux, but on
  # Windows it turns them into invisible characters, and the name would not match.
  undefined_bytes <- as.raw(c(0x81, 0x8d, 0x8f, 0x90, 0x9d))
  text <- if (is_unicode) {
    .read_text_file(path)$text
  } else if (any(bytes %in% undefined_bytes)) {
    NA_character_
  } else {
    iconv(list(bytes), "windows-1252", "UTF-8")
  }
  if (is.na(text)) {
    stop(.t("Die Zuordnungsliste ist nicht lesbar. Speichere sie als \u201eCSV UTF-8\u201c oder als Excel-Datei (.xlsx)."),
         call. = FALSE)
  }
  text <- gsub("\r\n?", "\n", .mark_utf8(text))
  if (!is_unicode) {
    lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
    warning(sprintf(.t("Die Zuordnungsliste ist nicht in UTF-8 gespeichert und wurde als Windows-1252 gelesen. Stimmen die Umlaute? %s"),
                    grep("[^ -~\t]", lines, value = TRUE, perl = TRUE)[1]), call. = FALSE)
  }
  text
}

#' The key list for an import. A list that was given but holds no names is an
#' error: the import would otherwise store the real names.
#' In: `pseudonyms` (as in qda_import(); NULL = no pseudonymisation).
#' Out: the key list of qda_pseudonyms(), or NULL.
#' @noRd
.import_key <- function(pseudonyms) {
  if (is.null(pseudonyms)) return(NULL)
  key <- qda_pseudonyms(pseudonyms)
  if (length(key) == 0) {
    stop(.t("Die Zuordnungsliste ist leer: Es wurde nichts importiert."), call. = FALSE)
  }
  key
}

#' Replace every original of `key` in `text` (vectorised over text).
#' Two passes via placeholders, so a replacement is never replaced again.
#' @return list(text, counts = named integer per original, summed over text)
#' @noRd
.pseudo_apply <- function(text, key) {
  counts <- stats::setNames(integer(length(key)), names(key))
  if (length(key) == 0) return(list(text = text, counts = counts))
  # the names of the key list are NFC; file names from a Mac often hold
  # "u" + two dots instead of one letter and would not match
  text <- stringi::stri_trans_nfc(text)
  escape_regex <- function(literal) gsub("([.\\\\|()\\[\\]{}^$*+?])", "\\\\\\1", literal, perl = TRUE)
  before <- if (isTRUE(attr(key, "whole_word"))) "(?<![\\p{L}\\p{N}])" else ""
  after <- if (isTRUE(attr(key, "whole_word"))) "(?![\\p{L}\\p{N}])" else ""
  flags <- if (isTRUE(attr(key, "ignore_case"))) "(?i)" else ""
  for (entry in seq_along(key)) {
    pattern <- paste0(flags, before, escape_regex(names(key)[entry]), after)
    matches <- gregexpr(pattern, text, perl = TRUE)
    counts[entry] <- sum(vapply(matches, function(match_positions) sum(match_positions > 0), integer(1)))
    if (counts[entry] > 0) text <- gsub(pattern, sprintf("\001%d\002", entry), text, perl = TRUE)
  }
  for (entry in seq_along(key)) text <- gsub(sprintf("\001%d\002", entry), key[[entry]], text, fixed = TRUE)
  list(text = text, counts = counts)
}

#' Preview a pseudonymisation
#'
#' Reads the files like [qda_import()] would and counts how often each name
#' of the key list would be replaced -- nothing is imported. Use it to check
#' the key list: a name with 0 hits is perhaps spelled differently in the
#' transcript.
#'
#' @param files Paths of `.txt`, `.md`, `.docx` or `.pdf` files.
#' @param pseudonyms Key list, see [qda_pseudonyms()].
#' @return A tibble: `file`, `original`, `replacement`, `n` (replacements).
#' @export
#' @examples
#' f <- file.path(tempdir(), "interview_anna.txt")
#' writeLines(c("I: Anna, how did you start?", "Anna: In Hamburg, with Ben."), f)
#' qda_pseudonymise_preview(f, c("Anna" = "[Person A]", "Hamburg" = "[City 1]", "Ben" = "[Person B]"))
qda_pseudonymise_preview <- function(files, pseudonyms) {
  key <- qda_pseudonyms(pseudonyms)
  rows <- lapply(normalizePath(as.character(files), mustWork = TRUE), function(file) {
    file_format <- tolower(tools::file_ext(file))
    extracted <- switch(file_format, txt = , md = .read_text_file(file), docx = .read_docx_file(file),
                        pdf = .read_pdf_file(file),
                        stop(sprintf("Unsupported format '.%s' (%s).", file_format, basename(file)), call. = FALSE))
    applied <- .pseudo_apply(c(.normalize_text(extracted$text), basename(file)), key)
    tibble::tibble(file = basename(file), original = names(key), replacement = unname(key), n = unname(applied$counts))
  })
  do.call(rbind, rows)
}
