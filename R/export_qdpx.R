# jellyqda :: export_qdpx.R -- qda_export_qdpx(): the whole project as a
# REFI-QDA project file (.qdpx), the exchange format of MAXQDA, ATLAS.ti,
# NVivo, QualCoder, Quirkos, ... (QDA-XML project 1.0, 2019).
#
# A .qdpx file is a ZIP archive with
#   project.qde      XML: users, code book, variables, sources, notes
#   sources/<GUID>.txt   the frozen text of every document (UTF-8)
# Mapping jellyqda -> REFI-QDA:
#   codes (tree, colour)            -> CodeBook/Codes/Code (nested)
#   coding guideline                -> Code/Description (definition, anchor
#                                      examples, coding rule)
#   documents                       -> Sources/TextSource (plainTextPath)
#   codings (+ comment, Mayring)    -> PlainTextSelection + Coding;
#                                      comment/paraphrase -> Description
#   passage memos                   -> PlainTextSelection with Description
#                                      only (read as annotation by QualCoder)
#   document / code / project memos -> Notes/Note + NoteRef, and (since
#                                      0.11.0) also at the end of the
#                                      Description of the document, code or
#                                      project: QualCoder (and other programs)
#                                      only read memos there. jellyqda-converter
#                                      recognises the copies and drops them.
#   document variables              -> Variables + VariableValue (text)
#   cases (cases.R)                 -> Cases/Case with SourceRef (whole
#                                      documents) or SelectionRef to a
#                                      PlainTextSelection (passages) and the
#                                      case variables as VariableValue
# Positions: REFI counts characters from 0, end exclusive; jellyqda from 1,
# end inclusive -> startPosition = start - 1, endPosition = end.
# Segments, summaries (summary grid) and the audit trail have no place in
# REFI-QDA and are not exported. GUIDs are derived from the project and the
# row ids, so exporting twice gives the same GUIDs.

#' Deterministic GUID (UUID version 4 layout) from a key.
#' In: the parts of the key (pasted with "|"; vectors give one GUID each).
#' Out: GUID strings, the same for the same key on every export; none if a
#' part is empty. A GUID (globally unique identifier) is the id REFI-QDA
#' uses to link elements.
#' @noRd
.qdpx_guid <- function(...) {
  # no ids -> no GUIDs: paste() would turn an empty vector into one key and
  # write a reference to nothing (e.g. <SelectionRef> of a case without
  # passages)
  if (any(lengths(list(...)) == 0L)) return(character())
  # the MD5 hash (32 hex digits) of the key, cut into the 8-4-4-4-12 layout
  hash <- vapply(paste("jellyqda", ..., sep = "|"), digest::digest, character(1),
              algo = "md5", serialize = FALSE, USE.NAMES = FALSE)
  sprintf("%s-%s-4%s-%s%s-%s", substr(hash, 1, 8), substr(hash, 9, 12), substr(hash, 14, 16),
          c("8", "9", "a", "b")[strtoi(substr(hash, 17, 17), 16L) %% 4 + 1], substr(hash, 18, 20),
          substr(hash, 21, 32))
}

#' Take out the characters that no XML file may hold (REFI-QDA, Word, SVG): one of
#' them makes the whole file invalid (F-24, ST-97). They come with text from PDF files
#' or the clipboard. In: `text` (NA stays NA). Out: the same text without them.
#' @noRd
.drop_control_chars <- function(text) {
  text <- gsub("[\x01-\x08\x0B\x0C\x0E-\x1F]", "", enc2utf8(as.character(text)), perl = TRUE)
  gsub("[\uFFFE\uFFFF]", "", text, perl = TRUE)
}

#' Escape text for XML (and drop characters XML 1.0 does not allow).
#' In: `text` (any vector). Out: character vector, safe inside XML text and
#' attribute values.
#' @noRd
.xml_escape <- function(text) {
  text <- .drop_control_chars(text)
  text <- gsub("&", "&amp;", text, fixed = TRUE)
  text <- gsub("<", "&lt;", text, fixed = TRUE)
  text <- gsub(">", "&gt;", text, fixed = TRUE)
  gsub("\"", "&quot;", text, fixed = TRUE)
}

#' Time stamp in xsd:dateTime format.
#' In: `timestamp` (a stored time stamp or NULL / NA / "").
#' Out: `timestamp` if it already has the form "2024-01-31T12:00:00Z",
#' otherwise the current time.
#' @noRd
.xml_timestamp <- function(timestamp = NULL) {
  if (is.null(timestamp) || is.na(timestamp) || !nzchar(timestamp)) return(.now())
  if (grepl("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$", timestamp)) timestamp else .now()
}

#' Export the project as REFI-QDA project file (.qdpx)
#'
#' Writes the whole project -- documents, code system with colours and
#' coding guideline, codings with comments, memos, document variables and cases --
#' into one `.qdpx` file in the REFI-QDA exchange format. MAXQDA, ATLAS.ti,
#' NVivo, QualCoder and other programs can import it, so a jellyqda project
#' can be continued elsewhere, shared with colleagues who use other software,
#' or archived in an open format. Tested so far with QualCoder (automatic
#' round trip in jellyqda-converter); not yet with real imports into MAXQDA,
#' ATLAS.ti or NVivo.
#'
#' Document, code and project memos are written twice: as notes linked to
#' the document, code or project (the standard way of REFI-QDA) and as text
#' at the end of its description, because QualCoder only reads memos there.
#' In QualCoder they appear in the memo of the file, code or project;
#' jellyqda-converter recognises the copies and does not import them twice.
#'
#' Not part of the format and therefore not exported: segments, the summary
#' grid and the audit trail. Mayring paraphrases and generalisations are
#' added to the comment of their coding. Positions follow the standard
#' (characters counted from 0, end exclusive).
#'
#' @param path File to write (`.qdpx` is added if missing). There is no default;
#'   the app writes `exports/<project>_<time>.qdpx` next to the project file.
#' @param user Name of the user shown in the other program.
#' @return Invisibly, the path of the written file.
#' @references REFI-QDA Standard, project exchange (QDA-XML project 1.0,
#'   2019): <https://www.qdasoftware.org/>
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code(1, "Career path", segment = 3, memo = "first job")
#' f <- qda_export_qdpx(file.path(tempdir(), "example.qdpx"))
#' zip::zip_list(f)$filename
#' qda_close()
qda_export_qdpx <- function(path, user = NULL) {
  .need_path(missing(path), 'qda_export_qdpx("project.qdpx")')
  con <- qda_con()
  .check_path(path)
  project_name <- sub("\\.jellyqda$", "", basename(project_path()), ignore.case = TRUE)
  if (!grepl("\\.qdpx$", path, ignore.case = TRUE)) path <- paste0(path, ".qdpx")
  # guid(): the GUID of an element of this project, e.g. guid("code", 3)
  guid <- function(...) .qdpx_guid(project_name, ...)
  user <- if (is.null(user)) project_name else as.character(user)
  user_guid <- guid("user")
  now <- .now()
  escape <- .xml_escape
  attr_user <- sprintf('creatingUser="%s"', user_guid)

  source_rows <- DBI::dbGetQuery(con, "SELECT id, name, frozen_text, meta_json FROM sources ORDER BY id")
  source_rows$frozen_text <- .mark_utf8(source_rows$frozen_text)
  source_rows$name <- .mark_utf8(source_rows$name)
  codes <- DBI::dbGetQuery(con,
    "SELECT id, label, parent_id, color, description, anchor, coding_rule FROM codes ORDER BY id")
  for (column in c("label", "description", "anchor", "coding_rule")) codes[[column]] <- .mark_utf8(codes[[column]])
  codings <- DBI::dbGetQuery(con,
    "SELECT id, source_id, code_id, start, end, memo, paraphrase, generalization FROM codings ORDER BY source_id, start, id")
  memos <- DBI::dbGetQuery(con,
    "SELECT id, kind, title, text_, source_id, code_id, start, end, created_at FROM memos ORDER BY id")
  for (column in c("memo", "paraphrase", "generalization")) {
    codings[[column]] <- .mark_utf8(ifelse(is.na(codings[[column]]), "", codings[[column]]))
  }
  memos$text_ <- .mark_utf8(memos$text_)
  memos$title <- .mark_utf8(ifelse(is.na(memos$title), "", memos$title))
  # has_text(): TRUE where a value is there and not only spaces (vectorised)
  has_text <- function(x) !is.na(x) & nzchar(trimws(x))

  # --- code book (nested) -------------------------------------------------------
  memo_guid <- function(memo_id) guid("memo", memo_id)
  # memos as text for a <Description>: "title: text" (or just the text),
  # separated by a blank line -- the same form jellyqda-converter recognises
  memo_text <- function(ids) {
    memo_rows <- memos[match(ids, memos$id), , drop = FALSE]
    if (!nrow(memo_rows)) return(character())
    paste(ifelse(has_text(memo_rows$title), paste0(memo_rows$title, ": ", memo_rows$text_), memo_rows$text_),
          collapse = "\n\n")
  }
  # code_xml(): the <Code> element of code `id` with all its subcodes inside
  # (it calls itself for each subcode); `indent` = nesting depth for spaces
  code_xml <- function(id, indent) {
    code_row <- codes[codes$id == id, ]
    description_parts <- c(if (has_text(code_row$description)) code_row$description,
                           if (has_text(code_row$anchor)) paste0(.t("Ankerbeispiele: "), code_row$anchor),
                           if (has_text(code_row$coding_rule)) paste0(.t("Kodierregel: "), code_row$coding_rule))
    code_memo_ids <- memos$id[memos$kind == "code" & !is.na(memos$code_id) & memos$code_id == id]
    description_parts <- c(description_parts, memo_text(code_memo_ids))    # code memos also after the guideline
    color_attribute <- if (grepl("^#[0-9A-Fa-f]{6}$", code_row$color %||% "")) {
      sprintf(' color="%s"', toupper(code_row$color))
    } else ""
    child_ids <- codes$id[!is.na(codes$parent_id) & codes$parent_id == id]
    indent_spaces <- strrep("  ", indent)
    paste0(indent_spaces,
           sprintf('<Code guid="%s" name="%s" isCodable="true"%s>', guid("code", id), escape(code_row$label),
                   color_attribute),
           if (length(description_parts)) {
             sprintf("<Description>%s</Description>", escape(paste(description_parts, collapse = "\n\n")))
           } else "",
           paste(sprintf('<NoteRef targetGUID="%s"/>', vapply(code_memo_ids, memo_guid, character(1))), collapse = ""),
           if (length(child_ids)) {
             paste0("\n", paste(vapply(child_ids, code_xml, character(1), indent = indent + 1), collapse = "\n"),
                    "\n", indent_spaces)
           } else "",
           "</Code>")
  }
  # top-level codes (also codes whose parent no longer exists)
  top_code_ids <- codes$id[is.na(codes$parent_id) | !codes$parent_id %in% codes$id]
  codebook <- if (length(top_code_ids)) paste0("<CodeBook><Codes>\n",
    paste(vapply(top_code_ids, code_xml, character(1), indent = 1), collapse = "\n"), "\n</Codes></CodeBook>\n") else ""

  # --- variables ------------------------------------------------------------------
  # the variables of each document: a named character vector (name -> value)
  variables_per_source <- lapply(source_rows$meta_json, function(meta_json) {
    meta <- .read_details(meta_json)
    variables <- meta$variables %||% list()
    if (length(variables)) unlist(variables) else character()
  })
  cases <- qda_cases()
  case_variables <- .all_case_vars()
  case_members <- DBI::dbGetQuery(con,
    "SELECT id, case_id, source_id, start, end FROM case_members ORDER BY case_id, source_id, start")
  # document and case variables share one list of variables
  var_names <- sort(unique(c(unlist(lapply(variables_per_source, names)), unlist(lapply(case_variables, names)))))
  variables_xml <- if (length(var_names)) paste0("<Variables>\n", paste(sprintf(
    '  <Variable guid="%s" name="%s" typeOfVariable="Text"/>', guid("var", var_names), escape(var_names)),
    collapse = "\n"), "\n</Variables>\n") else ""

  # --- sources --------------------------------------------------------------------
  # the files of the archive are written to a temporary folder first, then zipped
  temp_dir <- tempfile("qdpx")
  dir.create(file.path(temp_dir, "sources"), recursive = TRUE)
  on.exit(unlink(temp_dir, recursive = TRUE), add = TRUE)
  # source_xml: one <TextSource> element per document, with its codings,
  # passage memos, case passages, memos and variables
  source_xml <- vapply(seq_len(nrow(source_rows)), function(i) {
    source_id <- source_rows$id[i]
    source_guid <- guid("source", source_id)
    # Texts frozen by older versions may start with a byte order mark
    # (U+FEFF). Readers drop it, so write the text without it and count
    # positions from the character after it.
    bom_length <- as.integer(startsWith(source_rows$frozen_text[i], "\uFEFF"))
    refi_start <- function(position) pmax(0L, as.integer(position) - 1L - bom_length)   # jellyqda start -> REFI start
    refi_end <- function(position) pmax(0L, as.integer(position) - bom_length)          # jellyqda end   -> REFI end
    writeBin(charToRaw(enc2utf8(substring(source_rows$frozen_text[i], 1L + bom_length))),
             file.path(temp_dir, "sources", paste0(source_guid, ".txt")))
    source_codings <- codings[codings$source_id == source_id, , drop = FALSE]
    selection_xml <- vapply(seq_len(nrow(source_codings)), function(j) {
      coding <- source_codings[j, ]
      description_parts <- c(if (has_text(coding$memo)) coding$memo,
                             if (has_text(coding$paraphrase)) paste0(.t("Paraphrase: "), coding$paraphrase),
                             if (has_text(coding$generalization)) {
                               paste0(.t("Generalisierung: "), coding$generalization)
                             })
      sprintf('  <PlainTextSelection guid="%s" startPosition="%d" endPosition="%d" %s creationDateTime="%s">%s<Coding guid="%s" %s creationDateTime="%s"><CodeRef targetGUID="%s"/></Coding></PlainTextSelection>',
              guid("selection", coding$id), refi_start(coding$start), refi_end(coding$end), attr_user, now,
              if (length(description_parts)) {
                sprintf("<Description>%s</Description>", escape(paste(description_parts, collapse = "\n")))
              } else "",
              guid("coding", coding$id), attr_user, now, guid("code", coding$code_id))
    }, character(1))
    passage_memos <- memos[memos$kind == "passage" & !is.na(memos$source_id) & memos$source_id == source_id &
                             !is.na(memos$start), , drop = FALSE]
    # passage memos as selections with a description (an "annotation")
    annotation_xml <- vapply(seq_len(nrow(passage_memos)), function(j) {
      note_text <- if (has_text(passage_memos$title[j])) {
        paste0(passage_memos$title[j], ": ", passage_memos$text_[j])
      } else passage_memos$text_[j]
      sprintf('  <PlainTextSelection guid="%s" startPosition="%d" endPosition="%d" %s creationDateTime="%s"><Description>%s</Description><NoteRef targetGUID="%s"/></PlainTextSelection>',
              guid("passage", passage_memos$id[j]), refi_start(passage_memos$start[j]), refi_end(passage_memos$end[j]),
              attr_user, .xml_timestamp(passage_memos$created_at[j]), escape(note_text), memo_guid(passage_memos$id[j]))
    }, character(1))
    # passages that belong to a case: plain selections, referenced by the case
    case_parts <- case_members[case_members$source_id == source_id & !is.na(case_members$start), , drop = FALSE]
    case_part_xml <- vapply(seq_len(nrow(case_parts)), function(j) {
      sprintf('  <PlainTextSelection guid="%s" startPosition="%d" endPosition="%d" %s creationDateTime="%s"/>',
              guid("casepart", case_parts$id[j]), refi_start(case_parts$start[j]), refi_end(case_parts$end[j]),
              attr_user, now)
    }, character(1))
    annotation_xml <- c(annotation_xml, case_part_xml)
    document_memo_ids <- memos$id[memos$kind == "document" & !is.na(memos$source_id) &
                                    memos$source_id == source_id]
    variables <- variables_per_source[[i]]
    variable_values_xml <- if (length(variables)) {
      paste(sprintf('  <VariableValue><VariableRef targetGUID="%s"/><TextValue>%s</TextValue></VariableValue>',
                    guid("var", names(variables)), escape(variables)), collapse = "\n")
    } else ""
    document_memo_text <- memo_text(document_memo_ids)   # document memos also as Description
    paste0(sprintf('<TextSource guid="%s" name="%s" plainTextPath="internal://%s.txt" %s creationDateTime="%s">\n',
                   source_guid, escape(source_rows$name[i]), source_guid, attr_user, now),
           if (length(document_memo_text)) {
             sprintf("  <Description>%s</Description>\n", escape(document_memo_text))
           } else "",
           paste(c(selection_xml, annotation_xml), collapse = "\n"),
           if (length(c(selection_xml, annotation_xml))) "\n" else "",
           paste(sprintf('  <NoteRef targetGUID="%s"/>\n', vapply(document_memo_ids, memo_guid, character(1))),
                 collapse = ""),
           if (nzchar(variable_values_xml)) paste0(variable_values_xml, "\n") else "",
           "</TextSource>")
  }, character(1))
  sources_xml <- if (nrow(source_rows)) {
    paste0("<Sources>\n", paste(source_xml, collapse = "\n"), "\n</Sources>\n")
  } else ""

  # --- cases ----------------------------------------------------------------------
  # one <Case> per case: whole documents as SourceRef, passages as SelectionRef
  case_xml <- vapply(seq_len(nrow(cases)), function(i) {
    case_id <- cases$id[i]
    members_of_case <- case_members[case_members$case_id == case_id, , drop = FALSE]
    variables <- case_variables[[as.character(case_id)]] %||% character()
    paste0(sprintf('  <Case guid="%s" name="%s">', guid("case", case_id), escape(cases$name[i])),
           if (nzchar(cases$description[i] %||% "")) {
             sprintf("<Description>%s</Description>", escape(cases$description[i]))
           } else "",
           if (length(variables)) {
             paste(sprintf('<VariableValue><VariableRef targetGUID="%s"/><TextValue>%s</TextValue></VariableValue>',
                           guid("var", names(variables)), escape(variables)), collapse = "")
           } else "",
           paste(sprintf('<SourceRef targetGUID="%s"/>',
                         guid("source", unique(members_of_case$source_id[is.na(members_of_case$start)]))),
                 collapse = ""),
           paste(sprintf('<SelectionRef targetGUID="%s"/>',
                         guid("casepart", members_of_case$id[!is.na(members_of_case$start)])), collapse = ""),
           "</Case>")
  }, character(1))
  cases_xml <- if (nrow(cases)) paste0("<Cases>\n", paste(case_xml, collapse = "\n"), "\n</Cases>\n") else ""

  # --- notes (all memos; passage memos are also annotations above) -----------------
  # the name of a memo without a title: its kind
  memo_kind_labels <- c(passage = .t("Textstellen-Memo"), document = .t("Dokument-Memo"),
                        code = .t("Code-Memo"), project = .t("Projekt-Memo"))
  notes_xml <- if (nrow(memos)) paste0("<Notes>\n", paste(vapply(seq_len(nrow(memos)), function(j) {
    memo <- memos[j, ]
    note_name <- if (has_text(memo$title)) memo$title else unname(memo_kind_labels[memo$kind] %||% "Memo")
    sprintf('  <Note guid="%s" name="%s" %s creationDateTime="%s"><PlainTextContent>%s</PlainTextContent></Note>',
            memo_guid(memo$id), escape(note_name), attr_user, .xml_timestamp(memo$created_at), escape(memo$text_))
  }, character(1)), collapse = "\n"), "\n</Notes>\n") else ""
  project_memo_ids <- memos$id[memos$kind == "project"]

  xml <- paste0(
    '<?xml version="1.0" encoding="utf-8"?>\n',
    sprintf('<Project xmlns="urn:QDA-XML:project:1.0" name="%s" origin="jellyqda %s" creatingUserGUID="%s" creationDateTime="%s">\n',
            escape(project_name), as.character(utils::packageVersion("jellyqda")), user_guid, now),
    sprintf('<Users><User guid="%s" name="%s"/></Users>\n', user_guid, escape(user)),
    codebook, variables_xml, cases_xml, sources_xml, notes_xml,
    # project memos also after the export line of the project description
    sprintf("<Description>%s</Description>\n",
            escape(paste(c(sprintf(.t("Exportiert aus jellyqda (%s) am %s."), basename(project_path()), now),
                           memo_text(project_memo_ids)), collapse = "\n\n"))),
    paste(sprintf('<NoteRef targetGUID="%s"/>\n', vapply(project_memo_ids, memo_guid, character(1))), collapse = ""),
    "</Project>\n")
  writeBin(charToRaw(enc2utf8(xml)), file.path(temp_dir, "project.qde"))
  path <- .full_path(path)   # zip::zip() works from the folder that is deleted at the end (ST-38)
  # under another name first: on a full disk an older, good file stays (ST-100)
  unfinished <- paste0(path, ".part")
  on.exit(unlink(unfinished, expand = FALSE), add = TRUE)
  zip::zip(unfinished, files = c("project.qde", "sources"), root = temp_dir, recurse = TRUE)
  if (!file.rename(unfinished, path)) stop("The file could not be written: ", path, call. = FALSE)
  log_event("export", list(what = "qdpx", files = basename(path), sources = nrow(source_rows),
                           codings = nrow(codings)))
  invisible(path)
}
