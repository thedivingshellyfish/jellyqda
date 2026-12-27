# jellyqda :: utils.R -- internal state & helpers shared by all files
# .jellyqda_env (active project), project_path()/project_dir(), qda_con(),
# .resolve_source/code/coding(), argument checks (.check_*), .to_json(),
# .from_json(), .read_details() (JSON in the project file),
# .or() / .text_or_empty() (missing value -> default), .now(),
# .frozen_texts() / .passages() (text cache), interval helpers
# (.union_length(), .union_ranges(), .coded_chars_*()), code tree helpers
# (.code_tree(), .code_paths(), .code_descendants()), .writable_dir(),
# log_event() (writes events + auto-snapshot).
# Longer than ~120 lines: these small helpers are used everywhere; splitting
# them is planned (see READABILITY.md).

# Internal state and helpers -------------------------------------------------

# The state of the open project (connection, path, caches); one per R session
.jellyqda_env <- new.env(parent = emptyenv())

# Default code colours (Okabe-Ito palette, readable with colour blindness)
.PALETTE <- c("#E69F00", "#56B4E9", "#009E73", "#F0E442",
              "#0072B2", "#D55E00", "#CC79A7", "#999999")

# a %||% b: `a`, or `b` if `a` is NULL (a common R idiom)
`%||%` <- function(a, b) if (is.null(a)) b else a

#' A value, or `default` when it is NULL, empty or NA.
#' @param value a single value or NULL
#' @param default what to return instead
#' @return `value` or `default`
#' @noRd
.or <- function(value, default) if (is.null(value) || length(value) == 0 || is.na(value)) default else value

#' A value as text, or "" when it is NULL, empty or NA.
#' @param value a single value or NULL
#' @return a single string
#' @noRd
.text_or_empty <- function(value) as.character(.or(value, ""))

# The current time as text in UTC, e.g. "2026-12-19T14:03:00Z"
.now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

# A list as JSON text ("{}" for an empty list); single values without brackets
.to_json <- function(x) {
  if (length(x) == 0) return("{}")
  jsonlite::toJSON(x, auto_unbox = TRUE)
}

#' Read JSON text from the project file. Never jsonlite::fromJSON() for this:
#' it takes text that is not JSON for a file path or a web address and opens
#' it, so a prepared project file could make jellyqda go online.
#' In: `json` (text), `simplifyVector` as in fromJSON(). Out: the value; stops
#' if the text is not JSON.
#' @noRd
.from_json <- function(json, simplifyVector = TRUE) {
  jsonlite::parse_json(as.character(json), simplifyVector = simplifyVector)
}

#' Read the details (meta_json) of a document or a case.
#' In: `json` (NULL or NA: no details). Out: a list, or NULL if the text is
#' damaged. Damaged details of one document must not stop the project (EN-5,
#' ST-31): NULL$variables is NULL too, so readers need no extra check.
#' @noRd
.read_details <- function(json) {
  if (is.null(json) || is.na(json)) return(list())
  details <- tryCatch(.from_json(json), error = function(error) NULL)
  if (!is.list(details)) return(NULL)
  # a list of things, e.g. [1, "a"] or [{"a": 1}] (read as a table), holds no details (ST-36)
  if (is.data.frame(details) || (length(details) && is.null(names(details)))) return(NULL)
  # JSON, but not what jellyqda writes there: damaged too (ST-36, EN-28)
  is_text <- function(value) is.null(value) || (is.character(value) && length(value) == 1L)
  texts <- c("imported_at", "respondent", "survey_sha256")
  variables <- details$variables
  if (all(vapply(details[intersect(texts, names(details))], is_text, logical(1))) &&
        (is.null(variables) || is.list(variables))) {
    if (!is.null(names(variables))) details$variables <- .clean_variables(variables)
    details
  }
}

#' Names and values of variables as NFC, like texts and names: a survey from a Mac
#' can hold "\u00fc" as "u" and two dots, and the same value counted as two (EN-40).
#' Two names that would become one stay as they are, so that no value is lost.
#' In, out: a named list.
#' @noRd
.clean_variables <- function(variables) {
  variables[] <- lapply(variables, function(value) if (is.character(value)) .clean_code_label(value) else value)
  clean_names <- .clean_code_label(names(variables))   # R/codes.R
  if (!anyDuplicated(clean_names)) names(variables) <- clean_names
  variables
}

#' The name under which a variable stands in `variables`: exactly as given if it is
#' there (an old project can hold both spellings), otherwise as NFC (EN-40).
#' In: `key`, `variables` (from .read_details()). Out: the name.
#' @noRd
.variable_key <- function(key, variables) {
  key <- as.character(key)
  if (key %in% names(variables)) key else .clean_code_label(key)
}

#' The same before a change: stops if the details are damaged, because saving
#' would replace what is left of them. In: `name` (of the document or case).
#' @noRd
.details_to_change <- function(json, name) {
  details <- .read_details(json)
  if (is.null(details)) {
    stop(sprintf(.t("Die Angaben zu '%s' sind besch\u00e4digt. Damit nichts verloren geht, werden sie nicht ge\u00e4ndert."),
                 name), call. = FALSE)
  }
  details
}

#' Names of the documents and cases with damaged details.
#' @noRd
.damaged_details <- function() {
  rows <- DBI::dbGetQuery(qda_con(), "SELECT name, meta_json FROM sources UNION ALL SELECT name, meta_json FROM cases")
  damaged <- vapply(rows$meta_json, function(json) is.null(.read_details(json)), logical(1))
  .mark_utf8(rows$name[damaged])
}

#' The message about them for console and app. In: `names` (.damaged_details()).
#' @noRd
.damaged_text <- function(names) {
  sprintf(.t("Angaben besch\u00e4digt: %s. Texte, Codes und Codings sind nicht betroffen, aber Variablen und Importangaben dazu fehlen. Ein \u00e4lteres Backup kann helfen."),
          paste(names, collapse = ", "))
}

#' TRUE if a project is open and its database connection still works.
#' @noRd
qda_is_open <- function() {
  !is.null(.jellyqda_env$con) && DBI::dbIsValid(.jellyqda_env$con)
}

#' The database connection of the open project.
#' Out: the DBI connection. Stops with a clear message if no project is open
#' or if its file is gone.
#' @noRd
qda_con <- function() {
  if (!qda_is_open()) {
    stop("No jellyqda project is open. Call qda_open(path) first.", call. = FALSE)
  }
  # stress test ST-20 / audit F-6: the file was deleted, moved or replaced
  # by another file while open (file manager, cloud sync). SQLite would go
  # on reading and then fail with "attempt to write a readonly database";
  # say what happened instead. The open connection still reads everything:
  # qda_rescue() saves it. "shiny.silent.error": in the app this stops only the
  # action, not the whole session; the app shows its own dialog (ST-54).
  if (.project_gone()) {
    stop(structure(class = c("jellyqda_project_gone", "shiny.silent.error", "error", "condition"),
                   list(message = sprintf(.t("Die Projektdatei wurde gel\u00f6scht, verschoben oder durch eine andere Datei ersetzt: %s. \u00c4nderungen werden nicht mehr gespeichert. qda_rescue(\"neu.jellyqda\") sichert das offene Projekt in eine neue Datei."),
                                          .jellyqda_env$path),
                        call = NULL)))
  }
  .jellyqda_env$con
}

#' TRUE if a project is open but its file is no longer there (ST-20) or
#' is another file now (audit F-6).
#' @noRd
.project_gone <- function() {
  path <- .jellyqda_env$path
  if (is.null(.jellyqda_env$con) || is.null(path)) return(FALSE)
  !file.exists(path) || .project_replaced()
}

#' Identity of a file: device and inode, or NULL where the file system
#' gives none. Cloud sync often puts a new version in place by renaming it
#' over the old path: same name, other inode. SQLite then refuses to write
#' ("attempt to write a readonly database"), and file.exists() alone does
#' not notice (audit F-6).
#' In: `path`. Out: c(device, inode) as numbers, or NULL.
#' @noRd
.file_id <- function(path) {
  info <- tryCatch(fs::file_info(path, fail = FALSE, follow = TRUE), error = function(error) NULL)
  if (is.null(info) || nrow(info) != 1L || is.na(info$inode) || info$inode == 0) return(NULL)
  c(as.numeric(info$device_id), as.numeric(info$inode))
}

#' TRUE if `path` is the file of the open project, also under another spelling
#' (case-insensitive file systems on macOS and Windows, links): the paths are
#' compared first, then device and inode (audit F-8). Every function that
#' takes another project file asks here.
#' In: `path`, normalised with normalizePath(); the file may be missing.
#' @noRd
.is_open_project <- function(path) {
  if (identical(path, normalizePath(project_path(), mustWork = FALSE))) return(TRUE)
  file_id <- if (file.exists(path)) .file_id(path)
  !is.null(file_id) && identical(file_id, .file_id(project_path()))
}

#' TRUE if the open project's path now holds another file. Checks at most
#' every half second (qda_con() calls it on every database access); once
#' replaced, stays replaced until the next qda_open().
#' @noRd
.project_replaced <- function() {
  state <- .jellyqda_env
  if (isTRUE(state$replaced)) return(TRUE)
  if (is.null(state$file_id)) return(FALSE)
  now <- as.numeric(Sys.time())
  if (!is.null(state$file_id_checked) && now - state$file_id_checked < 0.5) return(FALSE)
  state$file_id_checked <- now
  current_id <- .file_id(state$path)
  state$replaced <- !is.null(current_id) && !identical(current_id, state$file_id)
  state$replaced
}

#' The path of the open project file (NULL if none is open).
#' @noRd
project_path <- function() .jellyqda_env$path

#' The folder of the open project file.
#' @noRd
project_dir <- function() dirname(.jellyqda_env$path)

#' TRUE if `dir` exists (it is created if needed) and a file can be written
#' there; the test file is removed again.
#' @noRd
.writable_dir <- function(dir) {
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(dir)) return(FALSE)
  test_file <- tempfile("wtest", dir)
  on.exit(unlink(test_file, expand = FALSE), add = TRUE)   # also after an error: a full disk left it there (ST-100)
  ok <- tryCatch({ writeLines("x", test_file); TRUE }, error = function(error) FALSE)
  ok
}

#' Copy one file, whole or not at all. On a full disk file.copy() leaves the part that
#' fitted: a cut-off original stayed in originals/ and took the last space, so nothing
#' else could be saved (ST-100).
#' In: `from`, `to` (a file that is not there yet), `copy` (for the tests).
#' Out: TRUE if the copy is complete.
#' @noRd
.copy_file <- function(from, to, copy = file.copy) {
  if (file.exists(to)) return(FALSE)
  copied <- suppressWarnings(copy(from, to, overwrite = FALSE))
  complete <- isTRUE(copied) && identical(file.size(to), file.size(from))
  if (!complete) unlink(to, expand = FALSE)
  complete
}

#' Write the open project into a new file, whole or not at all: what fitted on a full
#' disk is removed (ST-100). In: `con`, `path` (not there yet). Out: invisible NULL.
#' @noRd
.vacuum_into <- function(con, path) {
  tryCatch(DBI::dbExecute(con, "VACUUM INTO ?", params = list(path)), error = function(error) {
    unlink(path, expand = FALSE)
    if (.is_disk_full(error)) {   # R/open.R; the project itself is saved
      stop(sprintf(.t("Kein Platz mehr auf dem Datentr\u00e4ger: %s wurde nicht geschrieben."), path), call. = FALSE)
    }
    .stop_cannot_write(error, path)
  })
  invisible(NULL)
}

#' A full path, also for a file that does not exist yet. normalizePath() leaves a
#' relative path to a missing file as it is on Linux and macOS (Windows makes it
#' a full one); after setwd() it means another place. The folder exists, or is
#' created here, so its own path can always be found.
#' In: `path` (a file). Out: the full path.
#' @noRd
.full_path <- function(path) {
  path <- path.expand(path)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  normalizePath(file.path(normalizePath(dirname(path), mustWork = FALSE), basename(path)), mustWork = FALSE)
}

#' The folder for exports of the app, next to the project file.
#' @noRd
.export_dir <- function() file.path(project_dir(), "exports")

#' The folder for backups nobody gave a folder for in the call (automatic ones,
#' before a merge): `backup_dir` of qda_open(), in the running app its own one.
#' Out: a path, or NULL: no backup without being told where (EN-51).
#' @noRd
.backup_folder <- function() {
  .jellyqda_env$backup_dir %||% if (isTRUE(.jellyqda_env$in_app)) default_backup_dir()
}

#' The folder for backups in the app: `backup_dir` of qda_open(), or its own one.
#' @noRd
.app_backup_dir <- function() {
  qda_con()   # stops if the project is gone: no folder beside a deleted one
  .jellyqda_env$backup_dir %||% default_backup_dir()
}

#' The file for the REFI-QDA export of the app. The folder is created.
#' @noRd
.app_qdpx_file <- function() {
  qda_con()   # stops if the project is gone: its deleted folder must not come back
  dir.create(.export_dir(), showWarnings = FALSE, recursive = TRUE)
  file.path(.export_dir(), sprintf("%s_%s.qdpx", sub("\\.jellyqda$", "", basename(project_path()), ignore.case = TRUE),
                                   format(Sys.time(), "%Y%m%d-%H%M%S")))
}

#' The folder for backups of the app. It is created if it is not there.
#' @noRd
default_backup_dir <- function() {
  # backups live OUTSIDE the project folder when possible (concept section 7);
  # if the parent is not writable (e.g. project directly in $HOME), fall back
  # to a backups folder next to the project file
  project_folder <- dirname(project_path())
  # a project in R's session temp folder (examples, tests), or one folder
  # below it: keep the backups inside the project folder -- "outside" would
  # be the system temp folder, where nothing may be left behind (CRAN)
  temp_folder <- normalizePath(tempdir(), mustWork = FALSE)
  if (normalizePath(project_folder, mustWork = FALSE) == temp_folder ||
      normalizePath(dirname(project_folder), mustWork = FALSE) == temp_folder) {
    return(file.path(project_folder, "jellyqda-backups"))
  }
  outside <- normalizePath(file.path(project_folder, "..", "jellyqda-backups"), mustWork = FALSE)
  if (.writable_dir(outside)) return(outside)
  file.path(project_folder, "jellyqda-backups")
}

#' Write one row to the events audit trail; triggers auto-snapshot if due.
#' In: `action` (name, e.g. "coding_add"), `details` (list, stored as JSON),
#' `changes` (list of .change_record() entries for undo, or NULL), `desc`
#' (one-line description for the app, or NULL).
#' Out: invisible NULL. Nothing is written if `changes` shows no change.
#' Call it together with the change inside .in_one_step() (R/steps.R).
#' @noRd
log_event <- function(action, details = list(), changes = NULL, desc = NULL) {
  con <- qda_con()
  # An action whose snapshots show no change at all (same value set again)
  # is no event and so no undo step -- otherwise Ctrl+Z seems to do nothing
  # (stress test ST-6, ST-16, ST-17). Central, so every setter is covered.
  if (.no_change(changes)) return(invisible(NULL))
  # undo/redo: optional before/after snapshot of the affected rows
  # (see history.R) and a German one-line description for the UI
  if (!is.null(desc)) details$desc <- desc
  if (!is.null(changes)) details$changes <- changes
  json <- if (is.null(changes)) .to_json(details) else
    jsonlite::toJSON(details, auto_unbox = TRUE, dataframe = "rows", na = "null")
  tryCatch(DBI::dbAppendTable(con, "events", data.frame(
    action = action,
    details = as.character(json),
    created_at = .now(),
    stringsAsFactors = FALSE
  )), error = function(error) .stop_cannot_write(error, .jellyqda_env$path))   # R/open.R, ST-35
  # inside a step (R/steps.R) the change is not saved yet: the backup waits
  if (!isTRUE(.jellyqda_env$in_step)) .backup_if_due()
  invisible(NULL)
}

#' Mark character columns coming from SQLite as UTF-8 (SQLite stores UTF-8).
#' In: any vector. Out: the same vector; text is marked as UTF-8.
#' @noRd
.mark_utf8 <- function(x) {
  if (is.character(x)) Encoding(x) <- "UTF-8"
  x
}

#' Frozen texts of some sources, from a cache. The text of a source never
#' changes after import (that is the point of freezing it) and ids are never
#' reused (AUTOINCREMENT), so each text is read from the database only once
#' per open project; qda_open()/qda_close() clear the cache. In large
#' projects the app asked for all texts several times per action before.
#' In: `ids` (source ids). Out: their texts, NA for an unknown id.
#' @noRd
.frozen_texts <- function(ids) {
  ids <- as.character(as.integer(ids))
  cache <- .jellyqda_env$texts
  if (is.null(cache)) cache <- list()
  missing_ids <- setdiff(unique(ids), names(cache))
  if (length(missing_ids)) {
    rows <- DBI::dbGetQuery(qda_con(), sprintf("SELECT id, frozen_text FROM sources WHERE id IN (%s)",
                                            paste(missing_ids, collapse = ",")))
    cache[as.character(rows$id)] <- as.list(.mark_utf8(rows$frozen_text))
    .jellyqda_env$texts <- cache
  }
  texts <- cache[ids]
  vapply(texts, function(text) if (is.null(text)) NA_character_ else text, character(1), USE.NAMES = FALSE)
}

#' Text passages [start, end] of several sources (each text from the cache,
#' instead of joining the full text to every row: with thousands of codings
#' that copied hundreds of MB). NA where start is NA.
#' In: `source_id`, `start`, `end` (vectors of the same length, positions
#' counted from 1, end included). Out: one text per row.
#' @noRd
.passages <- function(source_id, start, end) {
  out <- rep(NA_character_, length(source_id))
  complete <- !is.na(source_id) & !is.na(start) & !is.na(end)
  if (!any(complete)) return(out)
  source_ids <- unique(source_id[complete])
  texts <- .frozen_texts(source_ids)
  for (k in seq_along(source_ids)) {
    rows <- which(complete & source_id == source_ids[k])
    out[rows] <- .cut_passages(texts[k], start[rows], end[rows])
  }
  out
}

#' substring() for many passages of one text. substring() counts from the start of
#' the text for every passage: thousands of codings in one long document took
#' minutes (ST-99). Here the characters are counted once.
#' In: `text` (one string), `start`, `end` (positions counted from 1, end
#' included, no NA). Out: one text per passage, the same as from substring().
#' @noRd
.cut_passages <- function(text, start, end) {
  characters <- if (length(start) > 20L && !is.na(text)) utf8ToInt(enc2utf8(text)) else NA
  if (anyNA(characters)) return(substring(text, start, end))   # few passages, or not valid UTF-8
  first <- pmax(start, 1L); last <- pmin(end, length(characters))
  vapply(seq_along(first), function(k) {
    if (first[k] > last[k]) "" else intToUtf8(characters[first[k]:last[k]])
  }, character(1))
}

#' Variables of all sources from one query.
#' Out: a list, one entry per source id: a named character vector
#' (variable name -> value), empty if the source has none.
#' @noRd
.all_source_vars <- function() {
  rows <- DBI::dbGetQuery(qda_con(), "SELECT id, meta_json FROM sources ORDER BY id")
  variables <- lapply(rows$meta_json, function(meta_json) {
    values <- .read_details(meta_json)$variables
    if (is.null(values)) character() else {
      values <- unlist(values)
      stats::setNames(as.character(values), names(values))
    }
  })
  stats::setNames(variables, as.character(rows$id))
}

#' Argument checks for the API: one value, not NA (found by the stress test,
#' ST-7: without them, NA or vectors reached SQLite or `if ()` and failed
#' with internal messages such as "NOT NULL constraint failed").
#' In: `value` (the argument), `argument` (its name, for the message).
#' Out: `value`, invisibly; stops with a message otherwise.
#' @noRd
.check_one <- function(value, argument) {
  if (length(value) != 1 || is.na(value)) {
    stop(sprintf("`%s` must be a single value (not NA, not empty, not several).", argument), call. = FALSE)
  }
  invisible(value)
}

#' A single string (not NA). With null_ok, NULL is accepted.
#' @noRd
.check_string <- function(value, argument, null_ok = FALSE) {
  if (null_ok && is.null(value)) return(invisible(value))
  if (!is.character(value) && !is.numeric(value) && !is.logical(value)) {
    stop(sprintf("`%s` must be text.", argument), call. = FALSE)
  }
  .check_one(value, argument)
}

#' A single path, as text: NA, "", 123 or several paths created odd files
#' ("NA.jellyqda", a hidden ".qdpx") or failed with R's own messages (ST-21, ST-47).
#' With null_ok, NULL is accepted; `argument` is its name in the message.
#' @noRd
.check_path <- function(path, null_ok = FALSE, argument = "path") {
  if (null_ok && is.null(path)) return(invisible(path))
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(trimws(path))) {
    stop("`", argument, "` must be a single file path (text, not NA, not empty, not several).", call. = FALSE)
  }
  invisible(path)
}

#' Stop if a function that writes files was not told where. CRAN does not allow a
#' default place (EN-51); the app has its own ones (default_backup_dir(), .export_dir()).
#' In: `is_missing` (missing(path) of the caller), `example` (a call that works).
#' @noRd
.need_path <- function(is_missing, example) {
  if (is_missing) stop(sprintf(.t("Bitte angeben, wohin geschrieben werden soll, z. B. %s"), example), call. = FALSE)
}

#' A single whole number (not NA). With null_ok, NULL is accepted.
#' @noRd
.check_number <- function(value, argument, null_ok = FALSE) {
  if (null_ok && is.null(value)) return(invisible(value))
  if (!is.numeric(value) && !(is.character(value) && length(value) == 1 && grepl("^\\s*-?[0-9]+\\s*$", value))) {
    stop(sprintf("`%s` must be a number.", argument), call. = FALSE)
  }
  .check_one(value, argument)
}

#' TRUE or FALSE, nothing else. isTRUE() took "TRUE", 1 or a folder for FALSE, without
#' a word: qda_merge(other, backup = "my-backups") made no backup (ST-93).
#' @noRd
.check_flag <- function(value, argument) {
  if (!is.logical(value) || length(value) != 1 || is.na(value)) {
    stop(sprintf("`%s` must be TRUE or FALSE.", argument), call. = FALSE)
  }
  invisible(value)
}

#' An id given as a number, as whole number. as.integer() alone cut the rest off:
#' qda_code_delete(2.9) deleted code 2 (ST-95).
#' A calculated 2.9999999999 is 3.
#' In: `value` (one number), `argument` (its name in the message). Out: integer.
#' @noRd
.whole_id <- function(value, argument) {
  if (!is.finite(value) || abs(value - round(value)) > 1e-6 || abs(value) > .Machine$integer.max) {
    stop(sprintf("`%s`: an id must be a whole number, not %s.", argument, format(value)), call. = FALSE)
  }
  as.integer(round(value))
}

#' The argument `min_overlap` of the analyses: a number of characters, at least 1.
#' "abc" or NA counted no coding at all, and the result showed 0 (ST-96).
#' In: `min_overlap` (NULL: 1, as before). Out: integer.
#' @noRd
.min_overlap <- function(min_overlap) {
  if (is.null(min_overlap)) return(1L)
  .check_number(min_overlap, "min_overlap")
  as.integer(min(max(1, as.numeric(min_overlap)), .Machine$integer.max))
}

#' Text for HTML that is safe in an attribute as well. htmltools::htmlEscape()
#' leaves quotation marks as they are unless told otherwise; in title="..." a
#' code name with a quotation mark then ended the attribute, and the rest was
#' read as HTML (EN-14). Use this function for every text from the project.
#' `attribute` = TRUE also keeps line breaks in attributes.
#' @noRd
.html_escape <- function(text, attribute = FALSE) {
  escaped <- htmltools::htmlEscape(text, attribute = attribute)
  if (attribute) return(escaped)
  gsub("'", "&#39;", gsub("\"", "&quot;", escaped, fixed = TRUE), fixed = TRUE)
}

#' Colours as read from a project file: everything that is not "#RRGGBB"
#' becomes the first colour of the palette. A prepared file could otherwise
#' put any CSS into the app and the report, also one that loads a page (EN-14).
#' In and out: character vector.
#' @noRd
.safe_color <- function(colors) {
  colors <- as.character(colors)
  colors[!grepl("^#[0-9A-Fa-f]{6}$", colors)] <- .PALETTE[1]
  colors
}

#' Black or white, whichever is easier to read on a colour. One of the two always
#' has a contrast of at least 4.5 : 1 (WCAG 2.2, 1.4.3).
#' In: `colors` ("#RRGGBB"). Out: "#000000" or "#ffffff" for each.
#' @noRd
.text_on <- function(colors) {
  channels <- grDevices::col2rgb(.safe_color(colors)) / 255
  linear <- ifelse(channels <= 0.04045, channels / 12.92, ((channels + 0.055) / 1.055)^2.4)
  luminance <- colSums(linear * c(0.2126, 0.7152, 0.0722))
  ifelse((luminance + 0.05) / 0.05 >= 1.05 / (luminance + 0.05), "#000000", "#ffffff")
}

#' The colours of a code for style="--c:..." in the app: --c the code's colour,
#' --t the text on it, --s the background of the counter on it.
#' In: `color`. Out: "<colour>;--t:<text>;--s:<counter>".
#' @noRd
.code_colors <- function(color) {
  text <- .text_on(color)
  counter <- ifelse(text == "#000000", "rgba(255,255,255,.35)", "rgba(0,0,0,.25)")
  sprintf("%s;--t:%s;--s:%s", .safe_color(color), text, counter)
}

#' A colour as "#RRGGBB" (as the colour picker of the app writes it). The
#' graphics, the report and the app rely on this form (ST-4).
#' Out: the colour as text; stops with a message otherwise.
#' @noRd
.check_color <- function(color) {
  if (length(color) != 1 || is.na(color) || !grepl("^#[0-9A-Fa-f]{6}$", as.character(color))) {
    stop("color must be a hex colour like '#E69F00'.", call. = FALSE)
  }
  as.character(color)
}

#' substring() that also works for zero ranges: base R's substring(text,
#' integer(0), integer(0)) is an error ("invalid substring arguments"), e.g.
#' for an empty document (ST-3).
#' @noRd
.substring_or_empty <- function(text, first, last) {
  if (length(first) == 0) return(character())
  if (length(text) == 1) .cut_passages(text, first, last) else substring(text, first, last)
}

#' Resolve a source argument (id or unique name) to its row.
#' In: `source` (id or name), `with_text` (FALSE: leave out the possibly long
#' text, e.g. to read or change only the variables).
#' Out: a one-row data frame id, name, format, meta_json (, frozen_text);
#' stops if there is no such source or the name is not unique.
#' @noRd
.resolve_source <- function(source, with_text = TRUE) {
  .check_one(source, "source")
  con <- qda_con()
  # the text comes from the cache (.frozen_texts()), not with every query
  if (is.numeric(source)) {
    row <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources WHERE id = ?",
                          params = list(.whole_id(source, "source")))
  } else {
    row <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources")
    row <- row[.is_label(row$name, as.character(source)), , drop = FALSE]   # R/codes.R
  }
  if (nrow(row) == 0) stop(sprintf("No source found for '%s'.", source), call. = FALSE)
  if (nrow(row) > 1) stop(sprintf("'%s' matches several sources; use the id.", source), call. = FALSE)
  if (with_text) row$frozen_text <- .frozen_texts(row$id)
  row
}

#' Resolve a code argument (id or unique label) to its row.
#' Out: a one-row data frame with all columns of the code; stops if there is
#' no such code or the label is not unique.
#' @noRd
.resolve_code <- function(code) {
  .check_one(code, "code")
  con <- qda_con()
  if (is.numeric(code)) {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codes WHERE id = ?",
                          params = list(.whole_id(code, "code")))
  } else {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codes")
    row <- row[.is_label(row$label, as.character(code)), , drop = FALSE]   # R/codes.R
  }
  if (nrow(row) == 0) stop(sprintf("No code found for '%s'.", code), call. = FALSE)
  if (nrow(row) > 1) stop(sprintf("'%s' matches several codes; use the id.", code), call. = FALSE)
  row
}

#' Resolve a coding argument (its numeric id) to its row.
#' Out: a one-row data frame with all columns of the coding; stops otherwise.
#' @noRd
.resolve_coding <- function(coding) {
  .check_one(coding, "coding")
  con <- qda_con()
  if (is.numeric(coding)) {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codings WHERE id = ?",
                          params = list(.whole_id(coding, "coding")))
  } else {
    stop("coding must be given as its numeric id", call. = FALSE)
  }
  if (nrow(row) == 0) stop(sprintf("No coding found with id '%s'.", coding), call. = FALSE)
  row
}

#' Split frozen text into numbered segments (paragraphs separated by blank
#' lines). Offsets are 1-based, inclusive character positions into `text`.
#' Deterministic: same frozen text always yields the same segments.
#' Out: a tibble segment, start, end; no rows for an empty text.
#' @noRd
.segments_of <- function(text) {
  text_length <- nchar(text, type = "chars")
  if (is.na(text_length) || text_length == 0) {
    return(tibble::tibble(segment = integer(), start = integer(), end = integer()))
  }
  # breaks: the places of blank lines (a line break, maybe spaces, line breaks)
  breaks <- gregexpr("\n[ \t]*\n+", text, perl = TRUE)[[1]]
  if (breaks[1] == -1) {
    starts <- 1L; ends <- text_length
  } else {
    starts <- c(1L, as.integer(breaks + attr(breaks, "match.length")))
    ends <- c(as.integer(breaks - 1L), text_length)
    keep <- starts <= ends
    starts <- starts[keep]; ends <- ends[keep]
  }
  keep <- trimws(.substring_or_empty(text, starts, ends)) != ""
  starts <- starts[keep]; ends <- ends[keep]
  tibble::tibble(segment = seq_along(starts), start = starts, end = ends)
}

#' Length of the union of [start, end] intervals (chars covered by codings).
#' In: `starts`, `ends` (positions, end included). Out: one whole number.
#' @noRd
.union_length <- function(starts, ends) {
  if (length(starts) == 0) return(0L)
  by_start <- order(starts)
  sorted_starts <- as.numeric(starts[by_start]); sorted_ends <- as.numeric(ends[by_start])
  # vectorised: a new block starts where the start lies beyond the furthest
  # end so far (+1: touching intervals merge, as before)
  reach <- cummax(sorted_ends)
  new_block <- c(TRUE, sorted_starts[-1] > reach[-length(reach)] + 1)
  first <- which(new_block)                       # first interval of each block
  last <- c(first[-1] - 1L, length(sorted_starts))             # last interval of each block
  as.integer(sum(reach[last] - sorted_starts[first] + 1))      # cummax: block end = reach at its last interval
}

#' The blocks of the union of intervals [start, end]: a data frame with
#' start and end, sorted. Touching intervals merge, as in .union_length().
#' @noRd
.union_ranges <- function(starts, ends) {
  if (length(starts) == 0) return(data.frame(start = integer(), end = integer()))
  by_start <- order(starts)
  sorted_starts <- as.numeric(starts[by_start]); sorted_ends <- as.numeric(ends[by_start])
  reach <- cummax(sorted_ends)
  new_block <- c(TRUE, sorted_starts[-1] > reach[-length(reach)] + 1)
  first <- which(new_block)
  last <- c(first[-1] - 1L, length(sorted_starts))
  data.frame(start = as.integer(sorted_starts[first]), end = as.integer(reach[last]))
}

#' Coded characters per source (union of the coding intervals): codings are
#' split by source once instead of searching all codings for every source.
#' In: `source_ids`, `codings` (data frame with source_id, start, end).
#' Out: one whole number per source id.
#' @noRd
.coded_chars_per_source <- function(source_ids, codings) {
  if (nrow(codings) == 0) return(integer(length(source_ids)))
  rows_per_source <- split(seq_len(nrow(codings)), codings$source_id)
  vapply(as.character(source_ids), function(source_id) {
    rows <- rows_per_source[[source_id]]
    if (is.null(rows)) 0L else .union_length(codings$start[rows], codings$end[rows])
  }, integer(1), USE.NAMES = FALSE)
}

#' Coded characters per code: for each code the union of its coding
#' intervals per source, summed over the sources. Overlapping codings of the
#' same code in one document count once (like .coded_chars_per_source()).
#' In: `code_ids`, `codings` (data frame with code_id, source_id, start, end).
#' Out: one whole number per code id. Subcodes are not included.
#' @noRd
.coded_chars_per_code <- function(code_ids, codings) {
  if (nrow(codings) == 0) return(integer(length(code_ids)))
  rows_per_code <- split(seq_len(nrow(codings)), codings$code_id)
  vapply(as.character(code_ids), function(code_id) {
    rows <- rows_per_code[[code_id]]
    if (is.null(rows)) return(0L)
    rows_per_source <- split(rows, codings$source_id[rows])
    sum(vapply(rows_per_source, function(source_rows) {
      .union_length(codings$start[source_rows], codings$end[source_rows])
    }, integer(1)))
  }, integer(1), USE.NAMES = FALSE)
}

#' Hierarchical "parent / child" paths for a codes data frame.
#' In: `codes` (data frame with id, label, parent_id).
#' Out: one path per code, e.g. "Career path / SME".
#' @noRd
.code_paths <- function(codes) {
  if (nrow(codes) == 0) return(character())
  label_of <- stats::setNames(codes$label, as.character(codes$id))
  parent_of <- stats::setNames(codes$parent_id, as.character(codes$id))
  vapply(codes$id, function(code_id) {
    # climb from the code to its top-level code; guard stops after 1000
    # steps in case of a loop in the parent ids (should not happen)
    parts <- character(); current <- as.character(code_id); guard <- 0L
    while (!is.na(current) && nzchar(current) && guard < 1000L) {
      parts <- c(label_of[[current]], parts)
      current <- parent_of[[current]]
      if (!is.na(current)) current <- as.character(current)
      guard <- guard + 1L
    }
    paste(parts, collapse = " / ")
  }, character(1))
}

#' Code hierarchy helper: the codes in tree order (depth first, siblings by
#' id) with their depth, root code and the root's colour. Subcodes are shown
#' in the colour of their top-level code (tree, coding bar, text marks,
#' report), so a whole code family reads as one colour.
#'
#' `df` needs id, label, parent_id, color (as from qda_codes()); extra
#' columns are kept. Adds: depth (1 = top level), root_id, root_color,
#' n_children, has_children. Codes whose parent is missing (should not
#' happen) are treated as top level.
#' @noRd
.code_tree <- function(codes) {
  if (nrow(codes) == 0) {
    codes$depth <- integer(); codes$root_id <- integer(); codes$root_color <- character()
    codes$n_children <- integer(); codes$has_children <- logical()
    return(codes)
  }
  if (!is.null(codes$color)) codes$color <- .safe_color(codes$color)
  ids <- codes$id
  parent <- codes$parent_id
  parent[!is.na(parent) & !(parent %in% ids)] <- NA
  order_rows <- integer(); depth <- integer(); root_ids <- integer()
  # walk(): adds the children of `parent_id` (NA = top level) at depth
  # `level`, each followed by its own subcodes; root_id = their top-level code.
  # It writes to order_rows, depth and root_ids of .code_tree() with <<-.
  walk <- function(parent_id, level, root_id) {
    children <- if (is.na(parent_id)) which(is.na(parent)) else which(!is.na(parent) & parent == parent_id)
    children <- children[order(ids[children])]
    for (child in children) {
      order_rows <<- c(order_rows, child); depth <<- c(depth, level)
      child_root <- if (is.na(root_id)) ids[child] else root_id
      root_ids <<- c(root_ids, child_root)
      if (level < 50L) walk(ids[child], level + 1L, child_root)
    }
  }
  walk(NA, 1L, NA)
  out <- codes[order_rows, , drop = FALSE]
  out$depth <- depth
  out$root_id <- root_ids
  out$root_color <- codes$color[match(root_ids, ids)]
  out$n_children <- vapply(out$id, function(code_id) sum(!is.na(parent) & parent == code_id), integer(1))
  out$has_children <- out$n_children > 0
  out
}

#' All descendant ids of a code (including the code itself).
#' In: `codes` (data frame with id, parent_id), `code_id`.
#' Out: the ids, the code first, then its subcodes level by level.
#' @noRd
.code_descendants <- function(codes, code_id) {
  out <- code_id; frontier <- code_id
  while (length(frontier)) {
    frontier <- codes$id[!is.na(codes$parent_id) & codes$parent_id %in% frontier]
    frontier <- setdiff(frontier, out)
    out <- c(out, frontier)
  }
  out
}

#' "#RRGGBB" -> "rgba(r,g,b,a)" (light tint for subcode marks).
#' In: `hex` (colour), `alpha` (opacity 0-1). Out: CSS colour text; `hex`
#' itself if it is not of the form "#RRGGBB".
#' @noRd
.hex_to_rgba <- function(hex, alpha) {
  digits <- sub("^#", "", hex)
  if (!grepl("^[0-9A-Fa-f]{6}$", digits)) return(hex)
  channels <- strtoi(substring(digits, c(1, 3, 5), c(2, 4, 6)), 16L)
  sprintf("rgba(%d,%d,%d,%s)", channels[1], channels[2], channels[3], format(alpha))
}

#' TRUE for a variable value that counts as "no value": NA, "" or only
#' white space (a column named "" breaks tibbles; stress test ST-12).
#' @noRd
.no_value <- function(value) is.na(value) | !nzchar(trimws(as.character(value)))

#' Column names for the value columns of a table whose first columns are
#' `fixed` (e.g. code, path, depth): unique among themselves and never equal
#' to a fixed column ("code" -> "code 1"). Audit A-10.
#' In: `fixed_columns`, `groups` (the values). Out: one name per value.
#' @noRd
.group_column_names <- function(fixed_columns, groups) {
  groups <- as.character(groups)
  if (length(groups) == 0) return(character())
  make.unique(c(fixed_columns, groups), sep = " ")[-seq_along(fixed_columns)]
}

#' Value columns of a qda_case_matrix() result and their labels for display:
#' the value itself (not the column name, which can be "code 1", audit
#' A-10), and for the column without a value "(ohne)" in the user's language
#' (audit F-5) -- or "(kein Wert)" if a real value already reads like that
#' (stress test ST-18).
#' In: `case_matrix` (a result of qda_case_matrix()).
#' Out: list(cols = column names, labels = their labels for display).
#' @noRd
.case_matrix_value_columns <- function(case_matrix) {
  columns <- attr(case_matrix, "groups") %||% setdiff(names(case_matrix), c("code", "path", "depth"))
  values <- attr(case_matrix, "values")
  labels <- if (length(values) == length(columns)) unname(values) else columns
  no_value <- is.na(labels)
  if (!any(no_value) && length(attr(case_matrix, "no_value"))) {
    no_value <- columns == attr(case_matrix, "no_value")   # older objects
  }
  if (any(no_value)) {
    real_values <- labels[!no_value]
    no_value_label <- .t("(ohne)")
    if (no_value_label %in% real_values) no_value_label <- .t("(kein Wert)")
    labels[no_value] <- utils::tail(make.unique(c(real_values, no_value_label), sep = " "), 1)
  }
  list(cols = columns, labels = labels)
}

#' Join two texts (memo, paraphrase, ...) with a line break; NA counts as
#' empty, and a text that is already one of the lines of `x` is not added
#' again (two duplicate codings often carry the same memo).
#' In: `first`, `second` (one text each, or NA / empty). Out: one text.
#' @noRd
.join_texts <- function(first, second) {
  first <- if (length(first) == 0 || is.na(first)) "" else first
  second <- if (length(second) == 0 || is.na(second)) "" else second
  if (!nzchar(second) || identical(first, second) || second %in% strsplit(first, "\n", fixed = TRUE)[[1]]) first
  else if (!nzchar(first)) second else paste(first, second, sep = "\n")
}

#' TRUE if `changes` (a list of .change_record() entries) has at least one entry and
#' no entry differs between before and after. Timestamps (created_at,
#' updated_at) are ignored; ids are compared, so rows that were re-created
#' with new ids count as a change (older undo steps refer to the old ids).
#' Events without snapshots (export, import, intercoder, ...) never count
#' as "no change".
#' @noRd
.no_change <- function(changes) {
  if (!is.list(changes) || length(changes) == 0) return(FALSE)
  # is_unchanged(): TRUE if before and after of one change record are equal
  is_unchanged <- function(change) {
    before <- change$before; after <- change$after
    if (!is.data.frame(before) || !is.data.frame(after)) return(FALSE)
    ignored_columns <- c("created_at", "updated_at")
    before <- before[, setdiff(names(before), ignored_columns), drop = FALSE]
    after <- after[, setdiff(names(after), ignored_columns), drop = FALSE]
    rownames(before) <- NULL; rownames(after) <- NULL
    isTRUE(all.equal(before, after, check.attributes = FALSE)) && nrow(before) == nrow(after) &&
      identical(names(before), names(after))
  }
  all(vapply(changes, function(change) is.list(change) && is_unchanged(change), logical(1)))
}
