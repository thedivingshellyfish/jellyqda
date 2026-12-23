# jellyqda :: pseudonymise.R -- replace names while importing
#
#   qda_pseudonyms()            read a key list (CSV / Excel / "A = B" lines /
#                               named vector) into original -> replacement
#   qda_pseudonymise_preview()  how often each name would be replaced, per
#                               file, without importing anything
#   .pseudo_apply()             the replacement itself (used by qda_import()
#                               and qda_import_survey(), argument pseudonyms);
#                               .name_pattern() says which spellings count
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
#' A name is also found when it runs over a line break, is divided by a hyphen
#' at the end of a line or holds a no-break space. In file names it is found as
#' "Anna_Schmidt", "anna-schmidt" or "AnnaSchmidt" as well, whatever
#' `ignore_case` says. Other spellings need a line of their own.
#'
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

#' Characters nobody sees: soft hyphen, zero-width characters, byte order mark.
#' For use inside [...] of a stringi pattern.
#' @noRd
.INVISIBLE_CHARACTERS <- "\\u00AD\\u200B-\\u200D\\u2060\\uFEFF"

#' The regular expression that finds one name in the ways files write it:
#' over a line break (PDF), divided by a hyphen at the end of a line, with
#' no-break or double spaces (Word), with typographic apostrophes and hyphens.
#' In a file name also "Anna_Schmidt", "anna-schmidt" and "AnnaSchmidt".
#' In: `name` as in the key list; `whole_word`, `ignore_case`; `in_file_name`.
#' Out: one pattern for stringi.
#' @noRd
.name_pattern <- function(name, whole_word, ignore_case, in_file_name = FALSE) {
  space <- sprintf("[\\s\\p{Z}_%s]", .INVISIBLE_CHARACTERS)
  cleaned <- stringi::stri_replace_all_regex(name, sprintf("[%s]", .INVISIBLE_CHARACTERS), "")
  cleaned <- stringi::stri_trim_both(stringi::stri_replace_all_regex(cleaned, "[\\s\\p{Z}_]+", " "))
  if (!nzchar(cleaned)) cleaned <- name          # only signs such as "_": taken as they are
  characters <- stringi::stri_sub(cleaned, seq_len(nchar(cleaned)), length = 1)
  is_letter <- stringi::stri_detect_regex(characters, "\\p{L}")
  is_hyphen <- characters %in% c("-", "\u2010", "\u2011", "\u2013")
  pieces <- stringi::stri_replace_all_regex(characters, "([^\\p{L}\\p{N}\\p{M}])", "\\\\$1")
  pieces[characters == " "] <- if (in_file_name) "[\\s\\p{Z}_.\\-]*" else paste0(space, "+")
  pieces[is_hyphen] <- if (in_file_name) "[\\s\\p{Z}_.\\-\u2010\u2011\u2013]*" else "[\\-\u2010\u2011\u2013]\\s*"
  pieces[characters %in% c("'", "\u2019", "\u2018", "\u02BC", "`", "\u00B4")] <- "['\u2019\u2018\u02BC`\u00B4]"
  # between two letters: invisible characters, or a hyphen at the end of a line
  line_break <- sprintf("(?:[\\-\u2010\\u00AD][ \\t]*\\n\\s*|[%s])*", .INVISIBLE_CHARACTERS)
  before_letter <- which(is_letter[-length(is_letter)] & is_letter[-1])
  pieces[before_letter] <- paste0(pieces[before_letter], line_break)
  # whole words: in a file name a digit next to a letter is a border too ("Anna2.txt")
  border <- function(letter_at_edge) if (in_file_name && letter_at_edge) "\\p{L}" else "[\\p{L}\\p{N}]"
  paste0(if (ignore_case || in_file_name) "(?i)",
         if (whole_word) sprintf("(?<!%s)", border(is_letter[1])),
         paste(pieces, collapse = ""),
         if (whole_word) sprintf("(?!%s)", border(is_letter[length(is_letter)])))
}

#' Replace every original of `key` in `text` (vectorised over text).
#' Two passes via placeholders, so a replacement is never replaced again.
#' In: `text`; `key` from qda_pseudonyms(); `in_file_name` = `text` holds file
#' or document names (more ways of writing a name, upper/lower case ignored,
#' the file extension stays).
#' @return list(text, counts = named integer per original, summed over text)
#' @noRd
.pseudo_apply <- function(text, key, in_file_name = FALSE) {
  counts <- stats::setNames(integer(length(key)), names(key))
  if (length(key) == 0) return(list(text = text, counts = counts))
  # the names of the key list are NFC; file names from a Mac often hold
  # "u" + two dots instead of one letter and would not match
  text <- stringi::stri_trans_nfc(text)
  extension <- ""
  if (in_file_name) {
    extension <- stringi::stri_extract_first_regex(text, "(?i)\\.(txt|md|docx|pdf|csv|tsv|xlsx|xls)$")
    extension[is.na(extension)] <- ""
    text <- stringi::stri_sub(text, 1, nchar(text) - nchar(extension))
  }
  # one private-use character per entry: no other entry can match it (a
  # number such as "\0012\002" was hit by an entry "2")
  placeholder <- function(entry) intToUtf8(0xF0000L + entry)
  for (entry in seq_along(key)) {
    pattern <- .name_pattern(names(key)[entry], isTRUE(attr(key, "whole_word")),
                             isTRUE(attr(key, "ignore_case")), in_file_name)
    counts[entry] <- sum(stringi::stri_count_regex(text, pattern), na.rm = TRUE)
    if (counts[entry] > 0) text <- .replace_name(text, pattern, placeholder(entry))
  }
  for (entry in which(counts > 0)) {
    text <- stringi::stri_replace_all_fixed(text, placeholder(entry), key[[entry]])
  }
  list(text = if (in_file_name) paste0(text, extension) else text, counts = counts)
}

#' Replace all hits of `pattern` by `replacement`. Where a name runs over an
#' empty line (page break of a PDF, or two speakers), the empty line stays with
#' the replacement on both sides: no name is left, and no paragraphs are joined.
#' In: `text` (vector), one pattern, one replacement. Out: the texts.
#' @noRd
.replace_name <- function(text, pattern, replacement) {
  empty_line <- "[^\\S\\n]*\\n\\s*\\n\\s*"
  has_empty_line <- vapply(stringi::stri_extract_all_regex(text, pattern), function(hits) {
    any(stringi::stri_detect_regex(hits, empty_line), na.rm = TRUE)
  }, logical(1))
  for (i in which(has_empty_line)) {
    hits <- stringi::stri_extract_all_regex(text[i], pattern)[[1]]
    gap <- stringi::stri_extract_first_regex(hits, empty_line)
    new <- ifelse(is.na(gap), replacement, paste0(replacement, gap, replacement))
    outside <- stringi::stri_split_regex(text[i], pattern)[[1]]
    text[i] <- paste0(outside, c(new, ""), collapse = "")
  }
  text[!has_empty_line] <- stringi::stri_replace_all_regex(text[!has_empty_line], pattern, replacement)
  text
}

#' Replace the names in the text of a document and in its name.
#' Out: list(text, name, counts = named integer per original, both together).
#' @noRd
.pseudo_document <- function(text, name, key) {
  in_text <- .pseudo_apply(text, key)
  in_name <- .pseudo_apply(name, key, in_file_name = TRUE)
  list(text = in_text$text, name = in_name$text, counts = in_text$counts + in_name$counts)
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
    applied <- .pseudo_document(.normalize_text(extracted$text), basename(file), key)
    tibble::tibble(file = basename(file), original = names(key), replacement = unname(key), n = unname(applied$counts))
  })
  do.call(rbind, rows)
}
