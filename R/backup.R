# jellyqda :: backup.R -- qda_backup(): timestamped zip snapshots + rotation
# Backups go to jellyqda-backups/ OUTSIDE the project dir (fallback: inside
# the project dir when the parent is not writable). Only the app chooses this
# folder itself, in R the user names one (EN-51). Automatic backups:
# .backup_if_due(), called after every step (steps.R) and event (log_event()).

# Backup ---------------------------------------------------------------------

#' Create a timestamped zip backup of the project
#'
#' Zips the `.jellyqda` project file and the original files of its documents
#' (from `originals/`) into a timestamped `.zip`. Files of other projects in
#' the same folder are left out. Best choose a folder **outside** the project
#' folder, so that a backup survives a broken project directory. The app takes
#' `jellyqda-backups/` next to the project folder. Old backups are rotated: only the newest `keep`
#' snapshots of this project are kept. The file name holds the project name, a
#' short key of its folder and the time, so projects with the same name in
#' different folders do not delete each other's backups. The backup
#' [qda_merge()] writes (`..._before-merge.zip`) is kept until you delete it.
#' A backslash in a file name (possible on Linux and macOS) becomes `_` in the
#' zip file, which cannot hold it; the file in the project keeps its name.
#'
#' With a `backup_dir` in [qda_open()], and always in the app, a snapshot is also
#' taken after every `auto_snapshot` logged actions.
#'
#' @param path Backup directory. May be left out only if [qda_open()] was called
#'   with `backup_dir`; there is no other default. If it cannot be written to, the
#'   function stops.
#' @param keep How many snapshots to keep (rotation), at least 1; `Inf` keeps all.
#' @param quiet Suppress the message.
#' @return Invisibly, the path of the written zip file.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' zip_file <- qda_backup(file.path(tempdir(), "my-backups"), keep = 20, quiet = TRUE)
#' basename(zip_file)
#' qda_close()
qda_backup <- function(path, keep = 10, quiet = FALSE) {
  if (missing(path)) {
    qda_con()   # no project open: say that first
    path <- .jellyqda_env$backup_dir
    .need_path(is.null(path), 'qda_backup("my-backups")')
  }
  .write_backup(path, keep, quiet)
}

#' Write the zip file of qda_backup().
#' In: `path`, `keep`, `quiet` as there; `action` (name of the event,
#' NULL: the caller logs it); `label`
#' (added to the file name; such a backup is never deleted by the rotation).
#' Out: invisibly, the path of the zip file.
#' @noRd
.write_backup <- function(path, keep = 10, quiet = FALSE, action = "backup", label = "") {
  # before anything is written: keep = 0 deleted every backup, the new one too (ST-41)
  .check_path(path)
  .check_number(keep, "keep"); .check_flag(quiet, "quiet")
  keep <- as.numeric(keep)
  if (keep < 1) stop("`keep` must be at least 1.", call. = FALSE)
  qda_con()
  project_file <- project_path()
  backup_dir <- path
  if (!.writable_dir(backup_dir)) {
    # only the app may take another folder than the one it was given (EN-58)
    if (!isTRUE(.jellyqda_env$in_app)) stop(sprintf(.t("Backup-Pfad nicht beschreibbar: %s"), backup_dir), call. = FALSE)
    backup_dir <- file.path(dirname(project_file), "jellyqda-backups")
    .writable_dir(backup_dir)
    warning(sprintf(.t("Backup-Pfad nicht beschreibbar - fallback: %s"), backup_dir), call. = FALSE)
  }
  backup_dir <- normalizePath(backup_dir)   # zip::zip() works from another folder (ST-40, EN-31)
  # projects in neighbouring folders share the backup folder. The key of the
  # full path keeps two projects with the same file name apart: the rotation
  # of one deleted the backups of the other (EN-1)
  path_key <- substr(digest::digest(enc2utf8(normalizePath(project_file, winslash = "/", mustWork = FALSE)),
                                    algo = "md5", serialize = FALSE), 1, 8)
  project_name <- paste0(tools::file_path_sans_ext(basename(project_file)), "-", path_key)
  .remove_old_leftovers(backup_dir, project_name)
  zip_file <- .free_backup_name(backup_dir, project_name, label)
  originals <- .project_originals()
  # under another name first: an unfinished file (full disk) must not stay,
  # count as a backup and push a good one out of the rotation (EN-20)
  # The folder is in the backup folder, not in R's temporary folder: that one may
  # be on another, unencrypted disk
  work_dir <- paste0(zip_file, ".part")
  # taken by another program since the name was chosen: the next one (ST-102)
  while (!dir.create(work_dir, showWarnings = FALSE) && dir.exists(work_dir)) {
    zip_file <- .free_backup_name(backup_dir, project_name, label)
    work_dir <- paste0(zip_file, ".part")
  }
  on.exit(.remove_unfinished(work_dir), add = TRUE)
  # not the project file itself: another program may be writing to it, and half
  # a change in the zip file cannot be opened (ST-33)
  con <- qda_con()
  project_copy <- .name_in_zip(basename(project_file))
  .vacuum_into(con, file.path(work_dir, project_copy))   # R/utils.R
  unfinished <- file.path(work_dir, "backup.zip")
  renamed <- .name_in_zip(originals) != originals
  copies <- character()
  if (any(renamed)) {
    copies <- .copy_for_zip(originals[renamed], originals[!renamed], dirname(project_file), work_dir)
    .rename_originals(file.path(work_dir, project_copy), originals[renamed], copies)
  }
  zip::zip(unfinished, files = c(project_copy, copies), root = work_dir)
  if (any(!renamed)) zip::zip_append(unfinished, files = originals[!renamed], root = dirname(project_file))
  if (!file.rename(unfinished, zip_file)) stop("The backup could not be written: ", zip_file, call. = FALSE)
  # rotation: delete the oldest
  existing_backups <- .rotated_backups(backup_dir, project_name)
  if (length(existing_backups) > keep) {
    unlink(existing_backups[seq_len(length(existing_backups) - keep)], expand = FALSE)
  }
  if (!is.null(action)) log_event(action, list(file = zip_file, keep = keep, n_files = 1L + length(originals)))
  if (!quiet) message("jellyqda backup written: ", zip_file)
  invisible(zip_file)
}

#' The name of a file inside the zip file. Linux and macOS allow a backslash in a
#' file name, zip files do not: without this there was no backup at all (ST-46).
#' The file itself keeps its name. In, out: names or relative paths.
#' @noRd
.name_in_zip <- function(name) gsub("\\", "_", name, fixed = TRUE)

#' Copy originals whose name cannot stand in a zip file into the working folder,
#' under the name they get there; "a_b.txt" next to "a\b.txt" stays apart.
#' In: `originals` (relative paths to copy), `others` (paths already in the zip
#' file), `from` (project folder), `work_dir`. Out: the new relative paths.
#' @noRd
.copy_for_zip <- function(originals, others, from, work_dir) {
  dir.create(file.path(work_dir, "originals"))
  taken <- basename(others)
  for (original in originals) {
    name <- .unique_name(.name_in_zip(basename(original)), taken)   # R/import.R
    if (!file.copy(file.path(from, original), file.path(work_dir, "originals", name))) {
      stop("The original could not be copied into the backup: ", original, call. = FALSE)
    }
    taken <- c(taken, name)
  }
  file.path("originals", utils::tail(taken, length(originals)))
}

#' Write the new names of originals into the copy of the project that goes into
#' the backup: opened later, it must find them, or its own backups would lack
#' them without a word (EN-38). The open project is not touched.
#' In: `project_copy` (path), `old`, `new` (relative paths, same order).
#' Out: invisible NULL.
#' @noRd
.rename_originals <- function(project_copy, old, new) {
  copy_con <- DBI::dbConnect(RSQLite::SQLite(), project_copy)
  on.exit(DBI::dbDisconnect(copy_con), add = TRUE)
  sources <- DBI::dbGetQuery(copy_con, "SELECT id, meta_json FROM sources")
  for (row in seq_len(nrow(sources))) {
    details <- as.list(.read_details(sources$meta_json[row]))   # damaged: empty, no original
    if (length(details$original) != 1) next
    position <- match(basename(as.character(details$original)), basename(old))
    if (is.na(position)) next
    details$original <- new[position]
    DBI::dbExecute(copy_con, "UPDATE sources SET meta_json = ? WHERE id = ?",
                   params = list(as.character(.to_json(details)), sources$id[row]))
  }
  invisible(NULL)
}

#' The names in `dir` that are "<project_name>_<date>-<time><ending>". The project
#' name is compared as plain text, not as a regular expression: it may hold
#' brackets, as in "Study (2026)" (EN-30). In: `ending` (a regular expression).
#' @noRd
.backup_names <- function(dir, project_name, ending) {
  stamp <- paste0("_[0-9]{8}-[0-9]{6}", ending, "$")
  names <- list.files(dir, pattern = stamp)
  names[enc2utf8(sub(stamp, "", names)) == enc2utf8(project_name)]
}

#' The backups the rotation may delete, oldest first (the names sort by date and
#' time); those from before a merge have a label and are not among them.
#' @noRd
.rotated_backups <- function(dir, project_name) {
  names <- .backup_names(dir, project_name, "\\.zip")
  if (length(names)) file.path(dir, sort(names)) else character()
}

#' Remove what an interrupted backup of this project left behind (R was killed):
#' a folder with a copy of the project. Only after a day, a younger one can
#' belong to another window that is writing its backup right now (ST-42).
#' @noRd
.remove_old_leftovers <- function(dir, project_name) {
  folders <- file.path(dir, .backup_names(dir, project_name, "[^/]*\\.zip\\.part"))
  age <- difftime(Sys.time(), file.mtime(folders), units = "days")
  for (folder in folders[!is.na(age) & age > 1]) .remove_unfinished(folder)
}

#' The path for a new backup. The name holds the time in seconds; if it is taken,
#' the next free second: two merges within one second must not share one file,
#' the backup from before the first would be lost (ST-32). Always later than the
#' newest backup: the rotation takes the lowest name for the oldest and would
#' delete the new one at once (ST-37, EN-29, F-19).
#' In: `dir`, `project_name`, `label` (see .write_backup()). Out: a path.
#' @noRd
.free_backup_name <- function(dir, project_name, label) {
  time <- Sys.time()
  newest <- utils::tail(.rotated_backups(dir, project_name), 1)
  if (length(newest)) {
    stamp <- sub(".*_([0-9]{8}-[0-9]{6})\\.zip$", "\\1", newest)
    time <- max(time, as.POSIXct(stamp, format = "%Y%m%d-%H%M%S", tz = "UTC") + 1, na.rm = TRUE)
  }
  repeat {
    zip_file <- file.path(dir, paste0(project_name, "_", format(time, "%Y%m%d-%H%M%S", tz = "UTC"), label, ".zip"))
    if (!any(file.exists(zip_file, paste0(zip_file, ".part")))) return(zip_file)
    time <- time + 1
  }
}

#' Remove the working folder of a backup. Its files are emptied first: after an
#' error, older versions of the zip package keep their file open, and a deleted
#' open file still fills the disk, so nothing more could be saved (EN-24).
#' @noRd
.remove_unfinished <- function(work_dir) {
  for (path in list.files(work_dir, full.names = TRUE, recursive = TRUE)) try(close(file(path, "wb")), silent = TRUE)
  unlink(work_dir, recursive = TRUE, expand = FALSE)
}

#' The automatic backup, if enough events were added since the last one. Not
#' inside a step (R/steps.R): the file on the disk would not have the change yet.
#' Out: invisible NULL.
#' @noRd
.backup_if_due <- function() {
  con <- qda_con()
  # automatic backup after every `snapshot_every` events (Inf or 0 = never)
  snapshot_every <- .jellyqda_env$auto_snapshot
  if (is.finite(snapshot_every) && snapshot_every > 0 && !isTRUE(.jellyqda_env$auto_busy)) {
    last_backup_id <- DBI::dbGetQuery(
      con,
      "SELECT COALESCE(MAX(id), 0) AS id FROM events
       WHERE action IN ('backup', 'auto_snapshot')"
    )$id
    # after a failed one: not again at every action, but as late as usual (EN-27)
    last_backup_id <- max(last_backup_id, .jellyqda_env$backup_failed_at)
    events_since <- DBI::dbGetQuery(
      con,
      sprintf("SELECT COUNT(*) AS n FROM events WHERE id > %d", as.integer(last_backup_id))
    )$n
    if (events_since < snapshot_every) return(invisible(NULL))
    folder <- .backup_folder()   # NULL: nobody said where (EN-51)
    if (is.null(folder)) {
      if (!isTRUE(.jellyqda_env$no_backup_said)) message(.t("Hinweis: In R legt jellyqda nur dann automatische Backups an, wenn du einen Ordner nennst: qda_open(..., backup_dir = \"backups\")."))
      .jellyqda_env$no_backup_said <- TRUE   # once per opened project
    } else {
      .jellyqda_env$auto_busy <- TRUE
      on.exit(.jellyqda_env$auto_busy <- FALSE, add = TRUE)
      tryCatch(.write_backup(folder, quiet = TRUE, action = "auto_snapshot"), error = function(error) {
        .jellyqda_env$backup_failed_at <- DBI::dbGetQuery(con, "SELECT MAX(id) AS id FROM events")$id
        # the change itself is saved; say it once per opened project, not
        # after every action. The app shows it too (app_server.R).
        if (is.null(.jellyqda_env$backup_problem)) {
          .jellyqda_env$backup_problem <- .backup_problem_text(conditionMessage(error))
          warning(.jellyqda_env$backup_problem, call. = FALSE)
        }
      })
    }
  }
  invisible(NULL)
}

#' The message about a failed automatic backup. In: `reason` (error message).
#' @noRd
.backup_problem_text <- function(reason) {
  reason <- sub("[.]$", "", reason)   # the sentence ends itself (F-31)
  sprintf(.t("Das automatische Backup ist fehlgeschlagen: %s. Dein Projekt ist gespeichert, aber ohne neues Backup. Ist die Festplatte voll oder der Ordner schreibgesch\u00fctzt?"),
          reason)
}

#' The original files that belong to the open project. Several projects in one
#' folder share originals/, so the folder may hold files of the others.
#' Out: paths relative to the project folder, only files that exist.
#' @noRd
.project_originals <- function() {
  originals <- .original_paths(qda_con())
  originals[file.exists(file.path(project_dir(), originals))]
}

#' The paths of all originals as the documents name them, whether they exist or
#' not. In: `con` (the connection; qda_rescue() has one without a file).
#' Out: paths relative to the project folder.
#' @noRd
.original_paths <- function(con) {
  sources <- DBI::dbGetQuery(con, "SELECT name, meta_json FROM sources")
  # damaged details of one document must not stop the backup of the project
  details <- lapply(sources$meta_json, .read_details)
  damaged <- vapply(details, is.null, logical(1))
  if (any(damaged)) {
    warning(sprintf(.t("Angaben zum Dokument nicht lesbar, sein Original fehlt im Backup: %s"),
                    paste(.mark_utf8(sources$name[damaged]), collapse = ", ")), call. = FALSE)
  }
  originals <- unlist(lapply(details, function(detail) as.list(detail)$original))
  # basename(): a prepared project file must not add files from elsewhere
  names <- setdiff(basename(as.character(originals[!is.na(originals)])), c("originals", "", ".", ".."))
  if (length(names)) file.path("originals", names) else character()
}
