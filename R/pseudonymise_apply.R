# jellyqda :: pseudonymise_apply.R -- find the names of a key list and replace them
#
#   .name_pattern()     which spellings of a name count (line break, no-break
#                       space, hyphen, forms in file names)
#   .pseudo_apply()     the replacement itself, for texts and for names
#   .pseudo_document()  the text of a document and its name together
#
# Used by qda_import(), qda_import_survey() and the preview. Reading the key
# list: R/pseudonymise.R.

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
