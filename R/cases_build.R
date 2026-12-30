# jellyqda :: cases_build.R -- build many cases at once
#
#   qda_cases_from_speakers()  group interview: one case per speaker, with
#                              all turns of that speaker
#   qda_cases_from_variable()  one case per value of a document variable,
#                              e.g. several interviews of the same person
#
# Both create missing cases, add the members and set a case variable; all of
# it is ONE undo step ("cases_build"). Existing cases with the same name are
# extended, not duplicated. Single cases: cases.R.

#' Speaker label at the start of each segment text ("[00:01:12] B2: ..." -> "B2").
#' @param texts character vector of segment texts
#' @return character vector of the same length: the label, or NA if none
#' @noRd
.speaker_of <- function(texts) {
  matches <- regmatches(texts, regexec(
    paste0("^[ \t\r\n]*(\\[?[0-9]{1,2}:[0-9]{2}(:[0-9]{2})?([.,][0-9]+)?\\]?[ \t]*)?",
           "(\\p{L}[\\p{L}\\p{N}_-]{0,24}):([ \t]|$)"), texts, perl = TRUE))
  vapply(matches, function(match) if (length(match)) match[5] else NA_character_, character(1))
}

#' What stands before the colon at the start of a segment and looks like a speaker, but is
#' no label of one word: "Mr Smith: ...", "B 1: ...", "B2 (laughs): ...", "B1/B2: ...".
#' @param texts character vector of segment texts
#' @return character vector of the same length: these words, or NA if none
#' @noRd
.unknown_speaker_of <- function(texts) {
  word <- "(?:\\p{Lu}[\\p{L}\\p{N}_-]{0,24}[.]?|\\p{L}?\\p{N}{1,3})"
  between <- "(?:[ \t]*[/&+,][ \t]*|[ \t]+(?:und|and)[ \t]+|[ \t]+)"
  matches <- regmatches(texts, regexec(
    paste0("^[ \t\r\n]*(?:\\[?[0-9]{1,2}:[0-9]{2}(?::[0-9]{2})?(?:[.,][0-9]+)?\\]?[ \t]*)?",
           "(", word, "(?:", between, word, "){0,3}(?:[ \t]*[(\\[][^()\\[\\]\n]{0,40}[)\\]])?)[ \t]*:(?:[ \t]|$)"),
    texts, perl = TRUE))
  found <- vapply(matches, function(match) if (length(match)) match[2] else NA_character_, character(1))
  ifelse(is.na(.speaker_of(texts)), found, NA_character_)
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
  opens_turn <- !is.na(speaker) | !is.na(unknown)
  turn <- cumsum(opens_turn) + 1L
  data.frame(speaker = c(NA_character_, speaker[opens_turn])[turn],
             unknown = c(NA_character_, unknown[opens_turn])[turn])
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

#' Write a set of new members (and missing cases) as one undo step.
#' @param plan data.frame: case (name), source_id, start, end (NA = whole document)
#' @param vars named list: case name -> named character of case variables to set
#' @param desc description of the undo step
#' @return invisibly, the rows of [qda_cases()] for all cases in the plan
#' @noRd
.cases_build <- function(plan, vars = list(), desc = "") {
  con <- qda_con()
  if (nrow(plan) == 0) return(invisible(qda_cases()[0, ]))
  existing <- DBI::dbGetQuery(con, "SELECT id, name FROM cases")
  existing$name <- .mark_utf8(existing$name)
  # the name as the project has it, or as a new case gets it (EN-37)
  stored_name <- function(name) {
    found <- existing$name[.is_label(existing$name, name)]
    if (length(found)) found[1] else .clean_code_label(name)
  }
  stored_names <- function(names) vapply(names, stored_name, character(1), USE.NAMES = FALSE)
  plan$case <- stored_names(plan$case)
  names(vars) <- stored_names(names(vars) %||% character())
  case_names <- unique(plan$case)
  touched_ids <- existing$id[existing$name %in% case_names]
  before_cases <- .snapshot_rows("cases", touched_ids)
  before_ids <- DBI::dbGetQuery(con, "SELECT id FROM case_members")$id
  range_key <- function(from, to) paste(ifelse(is.na(from), "-", from), ifelse(is.na(to), "-", to))
  .in_one_step({
    for (case_name in case_names) {
      case_id <- existing$id[existing$name == case_name]
      if (length(case_id) == 0) {
        DBI::dbExecute(con, "INSERT INTO cases (name, description, meta_json) VALUES (?, '', '{}')",
                       params = list(case_name))
        case_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
      }
      case_plan <- plan[plan$case == case_name, , drop = FALSE]
      members <- DBI::dbGetQuery(con, "SELECT source_id, start, end FROM case_members WHERE case_id = ?",
                                 params = list(case_id))
      is_new <- !paste(case_plan$source_id, range_key(case_plan$start, case_plan$end)) %in%
        paste(members$source_id, range_key(members$start, members$end))
      case_plan <- case_plan[is_new, , drop = FALSE]
      for (row in seq_len(nrow(case_plan))) {
        DBI::dbExecute(con, "INSERT INTO case_members (case_id, source_id, start, end) VALUES (?, ?, ?, ?)",
                       params = list(case_id, case_plan$source_id[row], case_plan$start[row], case_plan$end[row]))
      }
      case_vars <- vars[[case_name]]
      if (length(case_vars)) {
        meta_json <- DBI::dbGetQuery(con, "SELECT meta_json FROM cases WHERE id = ?", params = list(case_id))$meta_json
        meta <- .details_to_change(meta_json, case_name)
        if (is.null(meta$variables)) meta$variables <- list()
        for (var_name in names(case_vars)) meta$variables[[var_name]] <- unname(case_vars[[var_name]])
        DBI::dbExecute(con, "UPDATE cases SET meta_json = ? WHERE id = ?", params = list(.to_json(meta), case_id))
      }
    }
    cases_after <- DBI::dbGetQuery(con, "SELECT id, name FROM cases")
    case_ids <- cases_after$id[.mark_utf8(cases_after$name) %in% case_names]
    new_members <- setdiff(DBI::dbGetQuery(con, "SELECT id FROM case_members")$id, before_ids)
    log_event("cases_build", list(cases = length(case_ids), members = length(new_members)),
              changes = list(.change_record("cases", before_cases, .snapshot_rows("cases", case_ids)),
                             .change_record("case_members", .snapshot_rows("case_members", integer()),
                                            .snapshot_rows("case_members", new_members))),
              desc = desc)
  })
  result <- qda_cases()
  invisible(result[result$id %in% case_ids, ])
}

#' One case per speaker of a group interview
#'
#' For group interviews and focus groups: every speaker label found at the
#' start of a segment (`"B1: ..."`, `"[00:03:10] Anna: ..."`) becomes a case
#' that contains all turns of this speaker. Paragraphs without a label belong
#' to the speaker before them, until the next label. A label is one word:
#' paragraphs after e.g. `"Mr Smith: ..."` or `"B1 (laughs): ..."` are left
#' out with a warning, as it is not clear who speaks. Segment the document by speaker
#' turns first ([qda_segments_set()] with `"speaker"`, or import with
#' `segments = "speaker"`). Interviewer labels are left out. The case variable
#' `document` records where the speaker comes from.
#'
#' @param source Document (id or name) -- or several.
#' @param exclude Speaker labels that are not cases (interviewer, moderator).
#' @param prefix If `TRUE` (default) the case name starts with the document
#'   name (`"group_1 - B1"`), so that `B1` of two groups are different cases.
#'   With `FALSE` the label alone is the name -- then the same person can
#'   collect turns from several documents.
#' @return Invisibly, the touched cases (see [qda_cases()]).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' f <- file.path(tempdir(), "group.txt")
#' writeLines(c("I: How do you organise the shifts?", "B1: We plan them together.",
#'              "B2: Mostly the manager does it.", "B1: But we can swap."), f)
#' qda_import(f, segments = "speaker")
#' qda_cases_from_speakers(1)
#' qda_cases()
#' qda_close()
qda_cases_from_speakers <- function(source,
                                    exclude = c("I", "Int", "Interviewer", "Interviewerin", "Moderation", "Mod", "M"),
                                    prefix = TRUE) {
  plan <- list(); unknown <- character()
  for (source_arg in source) {
    source_row <- .resolve_source(source_arg)
    segments <- .segments_for(source_row)
    if (nrow(segments) == 0) next
    turns <- .turns_of(.substring_or_empty(source_row$frozen_text, segments$start, segments$end))
    speakers <- turns$speaker
    unknown <- c(unknown, turns$unknown[!is.na(turns$unknown)])
    keep <- !is.na(speakers) & !tolower(speakers) %in% tolower(exclude)
    if (!any(keep)) next
    doc_name <- sub("\\.[A-Za-z0-9]+$", "", .mark_utf8(source_row$name))
    plan[[length(plan) + 1]] <- data.frame(case = if (isTRUE(prefix)) paste(doc_name, "-", speakers[keep])
                                                  else speakers[keep],
                                           source_id = source_row$id, start = segments$start[keep],
                                           end = segments$end[keep], doc = .mark_utf8(source_row$name),
                                           stringsAsFactors = FALSE)
  }
  plan <- do.call(rbind, plan)
  if (is.null(plan)) {
    stop("No speaker labels found. Segment the document by speaker turns first ",
         "(qda_segments_set(source, \"speaker\")).", call. = FALSE)
  }
  # where each speaker comes from (a variable, so it can be compared)
  vars <- lapply(stats::setNames(unique(plan$case), unique(plan$case)),
                 function(case_name) c(document = paste(unique(plan$doc[plan$case == case_name]), collapse = ", ")))
  cases <- .cases_build(plan[, c("case", "source_id", "start", "end")], vars = vars,
                        desc = sprintf(.t("F\u00e4lle aus Sprecher*innen: %d"), length(unique(plan$case))))
  if (length(unknown)) .warn_unknown_speakers(unknown)
  invisible(cases)
}

#' One case per value of a document variable
#'
#' For several documents per case: give the documents a variable that names
#' the case (e.g. `person = "P07"` on both interviews of P07), then this
#' function creates one case per value and assigns the documents as a whole.
#' The variable is also set on the case, so `qda_case_matrix(by = key,
#' unit = "case")` works right away.
#'
#' @param key Name of the document variable.
#' @return Invisibly, the touched cases (see [qda_cases()]).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md", "interview_03.docx"),
#'                        package = "jellyqda"))
#' qda_source_set_var(1, "person", "P1"); qda_source_set_var(2, "person", "P1")
#' qda_source_set_var(3, "person", "P2")
#' qda_cases_from_variable("person")
#' qda_cases()
#' qda_close()
qda_cases_from_variable <- function(key) {
  .check_string(key, "key")
  source_vars <- .all_source_vars()
  values <- vapply(source_vars, function(value) {
    unname(value[.variable_key(key, as.list(value))] %||% NA_character_)   # EN-40, ST-66
  }, character(1))
  values <- values[!.no_value(values)]
  if (length(values) == 0) stop(sprintf("No document has the variable '%s'.", key), call. = FALSE)
  plan <- data.frame(case = unname(values), source_id = as.integer(names(values)),
                     start = NA_integer_, end = NA_integer_,
                     stringsAsFactors = FALSE)
  vars <- lapply(stats::setNames(unique(plan$case), unique(plan$case)), function(value) stats::setNames(value, key))
  .cases_build(plan, vars = vars, desc = sprintf(.t("F\u00e4lle aus Variable %s: %d"), key, length(vars)))
}
