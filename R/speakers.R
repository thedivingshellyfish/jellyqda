# jellyqda :: speakers.R -- who speaks in a segment of a transcript?
#
# Used by qda_cases_from_speakers() (cases_build.R). The first line of a segment decides:
#
#   "B1: ..."            a label, one word before the colon    .speaker_of()
#   "Mr Smith: ..."      looks like a speaker, but no label    .unknown_speaker_of()
#   "And he said: ..."   neither: the turn before goes on
#
# In doubt it is an unknown speaker: a paragraph that is in no case, with a warning, can be
# assigned by hand; one in the wrong case would not be noticed (VALIDITY.md, Settled decisions).
#
# A little longer than the 120 lines of code we aim at (READABILITY.md, RC-3): the word lists and
# the rules that use them are read together.

# a time in a transcript: "00:03:10", "1:02.5", "00:03:10-5"
.CLOCK <- "[0-9]{1,3}:[0-9]{2}(?::[0-9]{2})?(?:[.,-][0-9]+)?"

# "Person with hat:", "mr smith:": after these words somebody speaks, however the rest is written
.SPEAKER_ROLES <- paste0(
  "^(?:person|sprecher|speaker|interviewer|interviewende|interviewee|befragte|teilnehmer|participant|respondent|",
  "moderator|moderation|proband|stimme|voice|unbekannte?|unknown|gast|guest|publikum|audience|zwischenruf|",
  "herr|frau|mann|woman|hr|fr|mr|mrs|ms|miss|dr|prof)(?:in|r|n)?[.]?$")

# small words inside a name or between two speakers: "Frau von Berg", "Dr. med. Wolf", "B1 and B2"
.WORDS_IN_NAMES <- c("von", "vom", "van", "zu", "zum", "zur", "der", "den", "de", "del", "della", "di", "da", "dos",
                     "du", "la", "le", "ten", "ter", "el", "al", "bin", "ibn", "med.", "phil.",
                     "und", "and", "oder", "or")

# a sentence begins like this, no label
.SENTENCE_STARTS <- c("und", "oder", "aber", "also", "dann", "da", "denn", "weil", "wenn", "dass", "ob", "wie", "was",
                      "warum", "so", "ja", "nein", "nur", "auch", "noch", "zum", "zur", "im", "am", "in", "auf", "ich",
                      "du", "er", "es", "sie", "wir", "ihr", "man", "and", "or", "but", "then", "because", "if", "when",
                      "that", "what", "how", "why", "yes", "no", "i", "you", "he", "she", "it", "we", "they", "for",
                      "to", "on", "at", "my", "this")
.NO_SPEAKERS <- c("zum beispiel", "das hei\u00dft", "z.b.", "z. b.", "d.h.", "d. h.", "u.a.", "p.s.", "e.g.", "i.e.",
                  "v.a.", "u.u.", "m.e.", "s.o.", "s.u.", "i.d.r.", "u.s.w.", "a.m.", "p.m.", "usw.", "etc.",
                  "bzw.", "bspw.", "vgl.", "ggf.", "evtl.", "ca.", "sog.", "vs.", "cf.")

#' The line of a segment that can hold the label: the first one with a letter in it, or "?:"
#' ("[00:00:05]" can stand alone in the line above).
#' @param texts character vector of segment texts
#' @return character vector of the same length, without spaces at the start
#' @noRd
.label_line <- function(texts) {
  # "?:" alone in its line is a speaker, "(?)" is not (ST-107)
  nobody_knows <- "(?![^\\p{L}\r\n]*[?][^\\p{L}\r\n]*:[ \t]*[\r\n])"
  texts <- sub(paste0("^(?:", nobody_knows, "[^\\p{L}\r\n]*[\r\n]+)+"), "", texts, perl = TRUE)
  sub("^[ \t]+", "", sub("(?s)[\r\n].*$", "", texts, perl = TRUE))
}

#' Speaker label at the start of each segment text ("[00:01:12] B2: ..." -> "B2").
#' @param texts character vector of segment texts
#' @return character vector of the same length: the label, or NA if none
#' @noRd
.speaker_of <- function(texts) {
  line <- .label_line(texts)
  matches <- regmatches(line, regexec(
    paste0("^(\\[?[0-9]{1,2}:[0-9]{2}(:[0-9]{2})?([.,][0-9]+)?\\]?[ \t]*)?",
           "(\\p{L}[\\p{L}\\p{N}_-]{0,24}):([ \t]|$)"), line, perl = TRUE))
  vapply(matches, function(match) if (length(match)) match[5] else NA_character_, character(1))
}

#' What stands before the colon at the start of a line: "**B2 (laughs):** Yes" -> "**B2 (laughs)".
#' The colon of a time ("10:30"), of "Interviewer:in" and of a web address does not count.
#' @param lines character vector, one line each
#' @return character vector of the same length, NA if there is no such colon near the start
#' @noRd
.before_colon <- function(lines) {
  # spaces that do not break the line and signs without a width, e.g. from Word; a wide colon
  lines <- gsub("[\u00a0\u2007\u2009\u202f]", " ", substr(lines, 1, 200), perl = TRUE)
  lines <- gsub("\uff1a", ":", gsub("[\u200b\u2060\ufeff]", "", lines, perl = TRUE), fixed = TRUE)
  first_group <- function(pattern) stringi::stri_match_first_regex(lines, pattern)[, 2]
  before <- first_group("^[ \\t]*(.{1,80}?)[ \\t]*:(?![\\p{Ll}\\p{N}/:])")
  # no space after the colon: "B2:yes", "B2:20 years", "I:yes", "B2?:yes", "??:yes" (ST-110)
  short <- first_group(paste0("^[ \\t]*([^\\p{L}\"\u201e\u201c\u201d\u00bb\u00ab]{0,40}",
                              "(?:\\p{L}{1,3}\\p{N}{1,3}[?)\\]]{0,3}|[?][?)\\]]{0,3}|\\p{Lu}(?=:\\p{L}))):"))
  ifelse(is.na(short), before, short)
}

#' The words alone, without times, numbers of paragraphs, brackets and asterisks:
#' "#00:03:10-5# [Person B]" -> "Person B", "Interviewer*in" -> "Interviewerin".
#' @param before from .before_colon()
#' @return character vector of the same length, "" if no word is left
#' @noRd
.bare_words <- function(before) {
  words <- gsub(.CLOCK, " ", before, perl = TRUE)
  words <- sub("^[^\\p{L}\\p{N}\"\u201e\u201c\u201d\u00bb\u00ab]+", "", words, perl = TRUE)
  words <- sub("^[0-9]+[.)]*[^\\p{L}\\p{N}]+(?=\\p{L})", "", words, perl = TRUE)          # "12) B2"
  words <- gsub("(?<=\\p{L})[*:/_\u00b7](?=\\p{Ll})", "", words, perl = TRUE)              # "Interviewer/in"
  words <- gsub("(?<=\\p{L})[(](\\p{Ll}{1,5})[)]", "\\1", words, perl = TRUE)              # "Interviewer(in)"
  words <- sub("(?<=.)[ \t]*[(\\[{<][^()\\[\\]{}<>]*[)\\]}>][ \t]*$", "", words, perl = TRUE)   # "B2 (laughs)"
  trimws(sub("[^\\p{L}\\p{M}\\p{N}.]+$", "", words, perl = TRUE))
}

#' What stands before the colon at the start of a segment and looks like a speaker, but is
#' no label of one word (A-23, EN-73, ST-106). It does if
#'   * it is one word written in another way: "[B2]:", "Interviewer*in:", "B2:Yes", "int.:" (EN-78),
#'   * all words are written like a name: "Mr Smith:", "Frau von Berg:", "B1/B2:",
#'   * it begins with a label or a role: "B2 laughs:", "person with hat:",
#'   * it ends with a role, also with a number behind it, or is a short word with a number:
#'     "female voice:", "female voice 2:", "tn 3:" (A-29, A-32),
#'   * it is only question marks: "??:", nobody knows who speaks (A-27), or
#'   * the same few words open two segments or more: a label comes again, the beginning of
#'     a sentence hardly ever does.
#' @param texts character vector of segment texts, all of the document
#' @return character vector of the same length: these words, or NA if none
#' @noRd
.unknown_speaker_of <- function(texts) {
  label <- .speaker_of(texts)
  before <- .before_colon(.label_line(texts))
  before[!is.na(label)] <- NA_character_
  open <- which(!is.na(before))
  words <- gsub("(?<=\\p{N})[?]+(?=[ \t/&+,;])", "", .bare_words(before[open]), perl = TRUE)   # "B1? B2" (ST-110)
  small <- tolower(words)
  labels <- setdiff(tolower(label[!is.na(label)]), .SENTENCE_STARTS)
  tokens <- strsplit(words, "[ \t/&+,;]+", perl = TRUE)
  like_a_name <- vapply(tokens, function(token) {
    capital <- grepl("^(?:\\p{L}['\u2019])?\\p{Lu}|^\\p{L}?\\p{N}{1,3}[.]?$", token, perl = TRUE)
    length(token) > 0 && length(token) <= 8 && capital[1] && all(capital | token %in% .WORDS_IN_NAMES)
  }, logical(1))
  like_a_name <- like_a_name | vapply(tokens, function(token) {   # "? or B2": the question mark is gone here
    label <- grepl("^\\p{L}{1,3}\\p{N}{1,3}$", token, perl = TRUE)
    any(label) && all(label | token %in% .WORDS_IN_NAMES)
  }, logical(1))
  known_start <- vapply(tokens, function(token) {
    first <- tolower(token[1])
    length(token) > 0 && length(token) <= 5 &&
      (first %in% labels || grepl("^\\p{L}{1,3}\\p{N}{1,3}$", first, perl = TRUE) ||
         grepl(.SPEAKER_ROLES, first, perl = TRUE))
  }, logical(1))
  known_end <- vapply(tokens, function(token) {
    if (length(token) > 2 && grepl("^(?:[0-9]{1,3}|\\p{Lu})$", token[length(token)], perl = TRUE)) {
      token <- token[-length(token)]   # "female respondent 2", "erste Person B" (A-32)
    }
    first <- tolower(token[1]); last <- tolower(token[length(token)])
    length(token) %in% 2:4 && !first %in% .SENTENCE_STARTS &&
      (grepl(.SPEAKER_ROLES, last, perl = TRUE) ||
         last == "man" && first %in% c("a", "another", "one", "the") ||   # not the German "sagt man:"
         length(token) == 2 && grepl("^\\p{L}{1,3}$", token[1], perl = TRUE) && grepl("^[0-9]{1,3}$", last))
  }, logical(1))
  # "int.", "n.n."
  one_word <- grepl("^(?:[\\p{L}\\p{M}\\p{N}_-]+[.]?|(?:\\p{L}{1,3}[.]){2,4})$", words, perl = TRUE)
  sentence <- grepl("[!?\"\u201e\u201c\u201d\u00bb\u00ab]", words, perl = TRUE) | small %in% .NO_SPEAKERS
  first_word <- sub("[ \t].*$", "", small)
  comes_again <- nchar(words) %in% 1:40 & !first_word %in% .SENTENCE_STARTS &
    small %in% small[duplicated(small)]
  # without the time only brackets, asterisks and at least one question mark are left
  nobody_knows <- grepl("^[][(){}<>*_# \t]*[?][][(){}<>*_#? \t]*$", gsub(.CLOCK, "", before[open], perl = TRUE))
  unclear <- nobody_knows | !sentence & (one_word | like_a_name | known_start | known_end | comes_again)
  before[open[!unclear]] <- NA_character_
  before
}

#' Who speaks in each segment? A turn can have several paragraphs, and only the first one
#' has the label: the ones after it belong to the same speaker, until the next label (A-22).
#' Words that look like a speaker but are no label end the turn, too: what somebody else
#' says must not go to the speaker before.
#' @param texts character vector of segment texts, in the order of the document
#' @return data.frame, one row per text: `speaker` (label) and `unknown` (the words that are
#'   no label); both NA before the first turn
#' @noRd
.turns_of <- function(texts) {
  speaker <- .speaker_of(texts)
  unknown <- .unknown_speaker_of(texts)
  # Transcript with time stamps: "Project: ..." above the first one is a heading (A-24), unless
  # the same label speaks later. Below it, a label without a time stamp counts: in many
  # transcripts only some turns have one.
  stamped <- which(grepl(.SPEAKER_TIMESTAMP_PATTERN, .label_line(texts), perl = TRUE))
  if (length(stamped) >= 2) {
    above <- seq_along(texts) < stamped[1]
    heading <- above & !is.na(speaker) & !speaker %in% speaker[!above]
    unknown[heading] <- speaker[heading]; speaker[heading] <- NA_character_
  }
  opens_turn <- !is.na(speaker) | !is.na(unknown)
  turn <- cumsum(opens_turn) + 1L
  data.frame(speaker = c(NA_character_, speaker[opens_turn])[turn],
             unknown = c(NA_character_, unknown[opens_turn])[turn])
}

#' Does somebody else speak further down in a segment, in a line without an empty line above
#' it? Only the start of a segment counts for the cases, so this is worth a warning (EN-77).
#' @param texts character vector of segment texts, in the order of the document
#' @param turns from .turns_of(texts)
#' @return character vector of the same length: everybody who speaks there ("B1, Mr Smith"),
#'   NA if it is one person or the segment is in no case anyway. Before the first turn nobody
#'   has the segment: there one label counts, too, if it is surely one (ST-108), and with it
#'   every label below it (ST-109)
#' @noRd
.speakers_within <- function(texts, turns) {
  lines <- strsplit(texts, "[\r\n]+", perl = TRUE)
  segment <- rep(seq_along(texts), lengths(lines)); lines <- unlist(lines)
  label <- .speaker_of(lines)
  # with time stamps, "Topic: ..." without one is no speaker, as in the rule for speaker turns,
  # unless it comes again or has a number ("B1:")
  stamped <- grepl(.SPEAKER_TIMESTAMP_PATTERN, lines, perl = TRUE)
  if (sum(stamped) >= 2) {
    sure <- label %in% c(turns$speaker, label[duplicated(label)]) | grepl("[0-9]", label)
    label[!stamped & !sure] <- NA_character_
  }
  who <- ifelse(is.na(label), .unknown_speaker_of(lines), label)
  who_by_segment <- unname(split(who, factor(segment, levels = seq_along(texts))))
  vapply(seq_along(texts), function(k) {
    found <- unique(stats::na.omit(c(turns$speaker[k], who_by_segment[[k]])))
    if (is.na(turns$speaker[k])) {   # "Date: ..." in a heading is no speaker
      sure <- found %in% turns$speaker |
        grepl("^(?:\\p{L}{1,3}[0-9]{1,3}\\b.*|\\p{Lu})$", .bare_words(found), perl = TRUE)
      found <- found[cumsum(sure) > 0]
      return(if (length(found) && is.na(turns$unknown[k])) paste(found, collapse = ", ") else NA_character_)
    }
    if (length(found) > 1 && is.na(turns$unknown[k])) paste(found, collapse = ", ") else NA_character_
  }, character(1))
}

#' Say which paragraphs are in no case because their speaker is not clear. The warning has a
#' class of its own: the app shows it (R/app_server_cases.R).
#' @param unknown the words before the colon, one per paragraph
#' @noRd
.warn_unknown_speakers <- function(unknown) {
  words <- unique(unknown)
  shown <- paste0(paste(utils::head(words, 5), collapse = "; "), if (length(words) > 5) " \u2026")
  warning(warningCondition(
    sprintf(.t("In keinem Fall: %d Absatz/Abs\u00e4tze nach \u201e%s\u201c. Ein K\u00fcrzel ist ein einzelnes Wort vor dem Doppelpunkt, z. B. \u201eB1:\u201c. Ordne diese Stellen bitte selbst zu."),
            length(unknown), shown), class = "jellyqda_unknown_speaker"))
}

#' Say which segments hold more than one speaker (EN-77). Has a class of its own, too.
#' @param within one text per segment, e.g. "Seg 3 (B1, Mr Smith)"
#' @noRd
.warn_speakers_within <- function(within) {
  shown <- paste0(paste(utils::head(within, 5), collapse = "; "), if (length(within) > 5) " \u2026")
  warning(warningCondition(
    sprintf(.t("Mehrere Personen in einem Segment, %d-mal: %s. Nur das K\u00fcrzel am Anfang z\u00e4hlt, das ganze Segment geht an diese Person, oder an niemanden, wenn sie das Interview f\u00fchrt. Teil diese Segmente und leg die F\u00e4lle dann noch einmal an: jellyqda nennt dann, was noch im falschen Fall steht."),
            length(within), shown), class = "jellyqda_speakers_within"))
}

#' Say which segments before the first turn hold a speaker, but not at their start, so that
#' they are in no case (ST-108). The app shows it like the paragraphs of unknown speakers.
#' @param within one text per segment, e.g. "Seg 1 (B1)"
#' @noRd
.warn_label_not_first <- function(within) {
  shown <- paste0(paste(utils::head(within, 5), collapse = "; "), if (length(within) > 5) " \u2026")
  warning(warningCondition(
    sprintf(.t("In keinem Fall: %s. Das K\u00fcrzel steht dort nicht am Anfang des Segments. Teil diese Segmente vor dem K\u00fcrzel und leg die F\u00e4lle dann noch einmal an."),
            shown), class = "jellyqda_unknown_speaker"))
}

#' Which passages were in a case before and hold words of somebody else, e.g. as the segment was
#' split since? Nothing is taken out of a case by itself, so this is worth a warning (EN-82).
#' A passage that is exactly the paragraph of an unknown speaker was assigned by hand: not named.
#' @param members data.frame: case (name), source_id, start, end, text
#' @param spoken data.frame, one row per segment: source_id, start, end, case (the case that
#'   gets it; "" for the interviewer, NA if it is not clear who speaks)
#' @return character vector, one text per passage, e.g. "B1 (\u201eB1: Yes. B2: No.\u201c)"
#' @noRd
.left_from_before <- function(members, spoken) {
  wrong <- vapply(seq_len(nrow(members)), function(row) {
    member <- members[row, ]
    inside <- which(spoken$source_id == member$source_id & spoken$start <= member$end & spoken$end >= member$start)
    own <- spoken$case[inside] %in% member$case
    # a segment with several speakers that is not split yet has a warning of its own (EN-77)
    any(!own & !is.na(spoken$case[inside])) || (any(own) && !all(own))
  }, logical(1))
  sprintf("%s (\u201e%s\u201c)", members$case[wrong], .shorten(members$text[wrong], 60, squish = TRUE))
}

#' Say which passages hold words of somebody else (EN-82). The app shows it like several
#' speakers in one segment.
#' @param left from .left_from_before()
#' @noRd
.warn_left_from_before <- function(left) {
  shown <- paste0(paste(utils::head(left, 5), collapse = "; "), if (length(left) > 5) " \u2026")
  warning(warningCondition(
    sprintf(.t("Im Fall sind noch Worte von jemand anderem, %d-mal: %s. Diese Stellen waren schon vorher zugeordnet, ein neuer Klick nimmt nichts heraus. Nimm sie mit \u00d7 aus dem Fall (in R: qda_case_unassign()), wenn sie nicht dazugeh\u00f6ren."),
            length(left), shown), class = "jellyqda_speakers_within"))
}
