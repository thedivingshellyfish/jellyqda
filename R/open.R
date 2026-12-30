# jellyqda :: open.R -- project lifecycle: qda_open()/qda_close()/qda_project(),
# qda_rescue() (save the open project into a new file)
# One '.jellyqda' SQLite file per project; .jellyqda_env in utils.R holds
# the active connection; schema is created/migrated in schema.R.

# Open / close a project -----------------------------------------------------

#' Open (or create) a jellyqda project file
#'
#' Opens the SQLite project file at `path` (created together with its schema
#' if it does not exist yet) and makes it the active project for all other
#' `qda_*()` functions. The `.jellyqda` extension is appended if missing.
#'
#' @param path Path to the project file, e.g. `"meinarbeit.jellyqda"`.
#' @param auto_snapshot Integer. After this many logged actions an automatic
#'   backup snapshot is written (see [qda_backup()]): always in the app, in R only
#'   with a `backup_dir`. Set to `Inf` to disable.
#' @param backup_dir Folder for the automatic backups and those before a merge,
#'   best outside the project folder. `NULL` (default): none in R; the app uses
#'   `jellyqda-backups/` next to the project folder.
#' @return Invisibly, a one-row tibble with project information
#'   (see [qda_project()]).
#' @export
#' @examples
#' project <- file.path(tempfile(), "example.jellyqda")
#' qda_open(project)
#' qda_project()
#' qda_close()
qda_open <- function(path, auto_snapshot = 25, backup_dir = NULL) {
  if (missing(path)) {
    stop("qda_open(path): path to a .jellyqda project file is required.", call. = FALSE)
  }
  .check_path(path)   # before the open project is closed
  .check_path(backup_dir, null_ok = TRUE, argument = "backup_dir")
  if (!is.logical(auto_snapshot) || anyNA(auto_snapshot)) {
    .check_number(auto_snapshot, "auto_snapshot")
    auto_snapshot <- as.numeric(auto_snapshot)   # "25" as text made no backup at all (ST-105)
  }
  path <- normalizePath(as.character(path), mustWork = FALSE)
  if (!grepl("\\.jellyqda$", path, ignore.case = TRUE)) path <- paste0(path, ".jellyqda")
  if (qda_is_open()) qda_close()
  path <- .full_path(path)   # a new project, too, must be found after setwd() (ST-39)
  if (!is.null(backup_dir)) backup_dir <- .full_path(backup_dir)
  is_new <- !file.exists(path)
  if (!is_new && dir.exists(path)) {
    stop(sprintf("'%s' is a folder, not a jellyqda project file.", path), call. = FALSE)
  }
  if (!is_new && file.size(path) > 0) {
    # every SQLite file starts with this 16-byte header; check it before RSQLite
    # warns "Couldn't set synchronous mode" (ST-8)
    file_header <- readBin(path, "raw", 16L)
    if (!identical(file_header, c(charToRaw("SQLite format 3"), as.raw(0)))) {
      stop(sprintf("'%s' is not a jellyqda project file (not an SQLite database).", basename(path)), call. = FALSE)
    }
  }
  con <- DBI::dbConnect(RSQLite::SQLite(), path)
  DBI::dbExecute(con, "PRAGMA busy_timeout = 5000")
  DBI::dbExecute(con, "PRAGMA foreign_keys = ON")
  # adds what a project of an older version does not have yet, so it writes too
  tryCatch(create_schema(con), error = function(error) {
    DBI::dbDisconnect(con)
    .stop_cannot_write(error, path)
  })
  .jellyqda_env$con <- con
  .jellyqda_env$path <- path
  .jellyqda_env$texts <- NULL       # text cache (utils.R: .frozen_texts())
  .jellyqda_env$hist <- NULL        # undo/redo stacks (history.R)
  .jellyqda_env$auto_snapshot <- auto_snapshot
  .jellyqda_env$backup_dir <- backup_dir
  .jellyqda_env$no_backup_said <- FALSE
  .jellyqda_env$auto_busy <- FALSE
  .jellyqda_env$backup_failed_at <- NULL
  .jellyqda_env$backup_problem <- NULL   # backup.R: .backup_if_due()
  # remembered to notice when the path holds another file later (audit F-6)
  .jellyqda_env$file_id <- .file_id(path)
  .jellyqda_env$file_id_checked <- NULL
  .jellyqda_env$replaced <- FALSE
  # opening writes an event: a write-protected file or folder shows here, and
  # the project must not stay half open (ST-25)
  tryCatch(
    log_event(if (is_new) "project_create" else "project_open", list(file = basename(path))),
    error = function(error) {
      qda_close()
      .stop_cannot_write(error, path)
    })
  if (is_new) .hint_special_characters(basename(path))
  .migrate_memo_codings()   # older projects: memo passages -> memos (memos.R)
  damaged <- .damaged_details()   # utils.R
  if (length(damaged)) warning(.damaged_text(damaged), call. = FALSE)
  invisible(qda_project())
}

#' A hint for a new project whose name holds characters other than letters,
#' digits, spaces, dots, - and _. They work in jellyqda, but not on every
#' computer: Windows does not allow : or ?, some cloud services change others.
#' In: `file_name`. Out: invisible NULL; a message that names the characters.
#' @noRd
.hint_special_characters <- function(file_name) {
  special <- unique(regmatches(file_name, gregexpr("[^\\p{L}\\p{M}\\p{N} ._-]", enc2utf8(file_name), perl = TRUE))[[1]])
  if (length(special)) {
    message(sprintf(.t("Hinweis: Der Projektname enth\u00e4lt Sonderzeichen: %s  Auf anderen Rechnern oder in einer Cloud k\u00f6nnen sie Probleme machen. Am sichersten sind Buchstaben, Ziffern, - und _."),
                    paste(special, collapse = " ")))
  }
  invisible(NULL)
}

#' Say in plain words why the project file cannot be written (ST-25, ST-29,
#' ST-30). In: `error` (the condition), `path` (the project file).
#' Out: always stops; any other error is passed on as it is.
#' @noRd
.stop_cannot_write <- function(error, path) {
  reason <- conditionMessage(error)
  if (grepl("readonly database", reason, fixed = TRUE)) {
    stop(sprintf(.t("Die Projektdatei oder ihr Ordner ist schreibgesch\u00fctzt: %s. Kopiere das Projekt in einen Ordner, in dem du schreiben darfst."),
                 path), call. = FALSE)
  }
  if (grepl("database is locked", reason, fixed = TRUE)) {
    stop(sprintf(.t("Ein anderes Programm schreibt gerade in die Projektdatei: %s. Im Projekt wurde nichts ge\u00e4ndert. Versuche es gleich noch einmal."),
                 path), call. = FALSE)
  }
  # The class tells "Save" in the app that the project itself could not be written
  # after a full disk or a lost drive SQLite takes the change back itself; RSQLite then
  # only says that it misses its savepoint, not which of the two it was (ST-100)
  if (grepl("no such savepoint", reason, fixed = TRUE)) {
    stop(errorCondition(sprintf(.t("Die Projektdatei konnte nicht geschrieben werden: %s. Diese \u00c4nderung ist nicht gespeichert, das Projekt davor schon. Ist der Datentr\u00e4ger voll oder nicht mehr erreichbar?"),
                                path), class = "jellyqda_disk_full"))
  }
  if (.is_disk_full(error)) {
    stop(errorCondition(sprintf(.t("Kein Platz mehr auf dem Datentr\u00e4ger: %s. Diese \u00c4nderung ist nicht gespeichert, das Projekt davor schon. Schaffe Platz und versuche es noch einmal."),
                                path), class = "jellyqda_disk_full"))
  }
  stop(error)
}

#' Did SQLite stop because the disk is full? In: `error`. Out: TRUE or FALSE.
#' @noRd
.is_disk_full <- function(error) grepl("disk is full", conditionMessage(error), fixed = TRUE)

#' Copy the original files of the open project's documents to another folder, so
#' that its backups there hold them too (EN-6).
#' In: `from`, `to` (project folders). Out: the originals that are not there
#' afterwards (missing, or another file has the name), relative to the folder.
#' @noRd
.copy_originals <- function(from, to) {
  originals <- .original_paths(.jellyqda_env$con)   # R/backup.R; qda_con() would stop, the file may be gone
  same_folder <- normalizePath(from, mustWork = FALSE) == normalizePath(to, mustWork = FALSE)
  if (!length(originals) || same_folder) return(character())
  dir.create(file.path(to, "originals"), showWarnings = FALSE)
  for (original in originals) .copy_file(file.path(from, original), file.path(to, original))   # R/utils.R
  originals[!file.exists(file.path(to, originals)) | originals %in% .foreign_originals(from, to)]
}

#' Original files in another folder that have the name of one of ours, but another
#' content: they belong to another project, and our backups would take them for
#' ours (ST-44). Compared with our file; if that is gone (the folder was deleted),
#' with the checksum from the import (EN-36). Without one it counts as foreign.
#' In: `from`, `to` (project folders). Out: relative paths.
#' @noRd
.foreign_originals <- function(from, to) {
  originals <- .original_paths(.jellyqda_env$con)
  originals <- originals[file.exists(file.path(to, originals))]
  if (!length(originals)) return(character())
  old_sums <- unname(tools::md5sum(file.path(from, originals)))   # NA: no such file
  new_sums <- unname(tools::md5sum(file.path(to, originals)))
  ours <- !is.na(old_sums) & !is.na(new_sums) & old_sums == new_sums
  gone <- is.na(old_sums)
  if (any(gone)) {
    recorded <- .recorded_checksums(.jellyqda_env$con)
    ours[gone] <- vapply(originals[gone], function(original) {
      digest::digest(file.path(to, original), algo = "sha256", file = TRUE) %in% recorded[[basename(original)]]
    }, logical(1))
  }
  originals[!ours]
}

#' The checksums (SHA-256) of the originals, written down at the import.
#' In: `con` (as for .original_paths()). Out: a list, name of the file -> checksum(s).
#' @noRd
.recorded_checksums <- function(con) {
  details <- lapply(DBI::dbGetQuery(con, "SELECT meta_json FROM sources")$meta_json, .read_details)
  details <- Filter(function(detail) length(as.list(detail)$original) == 1, details)
  sums <- lapply(details, function(detail) as.character(c(detail$sha256, detail$survey_sha256)))
  split(unlist(sums), rep(vapply(details, function(detail) basename(as.character(detail$original)), character(1)),
                          lengths(sums)))
}

#' Stop before a project is written into a folder with other originals of the same
#' name (ST-44, ST-50). In: `from`, `to` (project folders). Out: invisible NULL.
#' @noRd
.stop_if_foreign_originals <- function(from, to) {
  foreign <- .foreign_originals(from, to)
  if (length(foreign)) {
    stop(sprintf(.t("In diesem Ordner liegen schon andere Originale mit denselben Namen: %s. Sie k\u00e4men in die Backups deines Projekts. W\u00e4hle einen anderen Ordner."),
                 paste(.mark_utf8(basename(foreign)), collapse = ", ")), call. = FALSE)
  }
  invisible(NULL)
}

#' Can a file be written into `folder`? Tried out: file.access() is not reliable on
#' Windows and network drives. Out: TRUE or FALSE, also FALSE if it is gone.
#' @noRd
.can_write_to <- function(folder) {
  if (!dir.exists(folder)) return(FALSE)
  probe <- tempfile("jellyqda-", tmpdir = folder)
  on.exit(unlink(probe, expand = FALSE))
  suppressWarnings(file.create(probe))
}

#' Rescue the open project into a new file
#'
#' Writes the open project, with everything in it (documents, codes,
#' codings, memos, audit trail, undo history), into a new project file and
#' continues there. Meant for the case that the project file was deleted,
#' moved or replaced by another file while jellyqda had it open (file
#' manager, cloud sync): jellyqda then stops saving and says so, but the open
#' connection can still read the whole project. A file that replaced it is
#' left as it is. Works as "save as" too, when the file is still there. In
#' another folder, the original files of the documents are copied along; a
#' warning names those that could not be copied. If the folder holds another
#' file with the name of one of them, from another project, jellyqda stops
#' before writing anything: later backups would take that file for yours.
#'
#' @param path Path of the new file; there is no default. An existing folder:
#'   `"<name> (gerettet).jellyqda"` (English session: `"(rescued)"`) inside it. A
#'   file path must not exist yet; `.jellyqda` is added if missing. The app
#'   ("Rescue project") chooses the folder of the old file; if that is gone too or
#'   cannot be written to, the home folder (a new folder there if it holds
#'   originals of another project).
#' @return Invisibly, the path of the new file, which is now the open
#'   project.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_code_add("Motivation")
#' new <- qda_rescue(tempfile("rescued"))   # also works while the old file still exists
#' basename(new)
#' qda_codes()$label
#' qda_close()
qda_rescue <- function(path) {
  if (!qda_is_open()) stop("No jellyqda project is open.", call. = FALSE)
  .need_path(missing(path), 'qda_rescue("rescued.jellyqda")')
  old_path <- .jellyqda_env$path
  .check_path(path)
  path <- .full_path(path)
  if (dir.exists(path)) {
    path <- .rescue_path_in(path)          # a folder: the default name inside it
  } else if (!grepl("\\.jellyqda$", path, ignore.case = TRUE)) {
    path <- paste0(path, ".jellyqda")
  }
  if (file.exists(path)) stop(sprintf("'%s' exists already; choose another path.", path), call. = FALSE)
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  .stop_if_foreign_originals(dirname(old_path), dirname(path))
  # the open connection still sees every page, even if the file is gone
  .vacuum_into(.jellyqda_env$con, path)   # R/utils.R
  auto_snapshot <- .jellyqda_env$auto_snapshot
  not_copied <- .copy_originals(dirname(old_path), dirname(path))
  # leave the old file alone: no close event into a file that may be gone
  try(DBI::dbDisconnect(.jellyqda_env$con), silent = TRUE)
  .jellyqda_env$con <- NULL
  .jellyqda_env$path <- NULL
  qda_open(path, auto_snapshot = auto_snapshot, backup_dir = .jellyqda_env$backup_dir)
  # the path as qda_open() stored it (normalised once the file exists: on
  # macOS /var/... becomes /private/var/...)
  path <- project_path()
  log_event("project_rescue", list(from = old_path, to = path))
  message(sprintf("Project saved to %s; it is the open project now.", path))
  if (length(not_copied)) {
    warning(sprintf(.t("Diese Originale fehlen im neuen Ordner und damit in k\u00fcnftigen Backups: %s. Die Texte im Projekt sind vollst\u00e4ndig. Kopiere die Dateien selbst nach %s."),
                    paste(.mark_utf8(basename(not_copied)), collapse = ", "), file.path(dirname(path), "originals")), call. = FALSE)
  }
  invisible(path)
}

#' "<name> (gerettet).jellyqda" in the folder `dir`, with a number added if that
#' name is taken there. Out: a path.
#' @noRd
.rescue_path_in <- function(dir) {
  name_stem <- sub("\\.jellyqda$", "", basename(.jellyqda_env$path), ignore.case = TRUE)
  # rescuing a rescued project: "x (gerettet) (2)", not "x (gerettet) (gerettet)"
  name_stem <- sub(sprintf(" \\(%s\\)( \\([0-9]+\\))?$", .t("gerettet")), "", name_stem)
  file.path(dir, .unique_name(sprintf("%s (%s).jellyqda", name_stem, .t("gerettet")), list.files(dir)))
}

#' Where "Rescue project" in the app writes: it cannot ask. The folder of the old
#' file; if that is gone or cannot be written to (ST-73), the home folder; a new
#' folder in it if originals of another project are there (EN-36). Out: a path.
#' @noRd
.default_rescue_path <- function() {
  old_folder <- dirname(.jellyqda_env$path)
  folder <- if (.can_write_to(old_folder)) old_folder else path.expand("~")
  if (length(.foreign_originals(old_folder, folder))) {
    folder <- file.path(folder, sub("\\.jellyqda$", "", basename(.rescue_path_in(folder))))
    folder <- file.path(dirname(folder), .unique_name(basename(folder), list.files(dirname(folder))))
  }
  .rescue_path_in(folder)
}

#' Close the active project
#'
#' Writes a final `project_close` event and disconnects from the SQLite file.
#'
#' @return Invisibly `NULL`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_close()
qda_close <- function() {
  if (!qda_is_open()) return(invisible(NULL))
  tryCatch(
    log_event("project_close", list(file = basename(.jellyqda_env$path))),
    error = function(error) NULL
  )
  DBI::dbDisconnect(.jellyqda_env$con)
  .jellyqda_env$con <- NULL
  .jellyqda_env$path <- NULL
  .jellyqda_env$file_id <- NULL
  .jellyqda_env$replaced <- FALSE
  .jellyqda_env$texts <- NULL
  .jellyqda_env$hist <- NULL
  invisible(NULL)
}

#' Show information about the active project
#'
#' @return A one-row tibble: project file, size, row counts of all tables and
#'   the folder for automatic backups (`NA` if none was given to [qda_open()]).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_project()
#' qda_close()
qda_project <- function() {
  if (!qda_is_open()) {
    stop("No jellyqda project is open. Call qda_open(path) first.", call. = FALSE)
  }
  con <- qda_con()
  path <- project_path()
  # count_of(): the single number a COUNT query returns
  count_of <- function(sql) DBI::dbGetQuery(con, sql)[[1]]
  tibble::tibble(
    project = path,
    size_bytes = file.info(path)$size,
    sources = count_of("SELECT COUNT(*) FROM sources"),
    codes = count_of("SELECT COUNT(*) FROM codes"),
    codings = count_of("SELECT COUNT(*) FROM codings"),
    memos = count_of("SELECT COUNT(*) FROM memos"),
    events = count_of("SELECT COUNT(*) FROM events"),
    backup_dir = .backup_folder() %||% NA_character_
  )
}
