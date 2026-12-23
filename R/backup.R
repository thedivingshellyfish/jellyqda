# jellyqda :: backup.R -- qda_backup(): timestamped zip snapshots + rotation
# Backups go to jellyqda-backups/ OUTSIDE the project dir (fallback: inside
# the project dir when the parent is not writable). Automatic backups:
# .backup_if_due(), called after every step (steps.R) and event (log_event()).

# Backup ---------------------------------------------------------------------

#' Create a timestamped zip backup of the project
#'
#' Zips the `.jellyqda` project file and the original files of its documents
#' (from `originals/`) into a timestamped `.zip`. Files of other projects in
#' the same folder are left out. The default backup directory is
#' `jellyqda-backups/` **outside** the project folder, so a backup survives a
#' broken project directory (a project lying directly in R's temporary folder,
#' as in the examples, keeps them inside its folder instead, so nothing is left
#' behind there). Old backups are rotated: only the newest `keep`
#' snapshots of this project are kept. The file name holds the project name, a
#' short key of its folder and the time, so projects with the same name in
#' different folders do not delete each other's backups. The backup
#' [qda_merge()] writes (`..._before-merge.zip`) is kept until you delete it.
#'
#' An automatic snapshot is also taken after every `auto_snapshot` logged
#' actions (see [qda_open()]).
#'
#' @param path Backup directory. Defaults to `jellyqda-backups/` next to the
#'   project folder (in the folder that contains it).
#' @param keep How many snapshots to keep (rotation).
#' @param quiet Suppress the message.
#' @param auto Internal: called by the auto-snapshot mechanism.
#' @return Invisibly, the path of the written zip file.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' zip_file <- qda_backup(quiet = TRUE)
#' basename(zip_file)
#' # own backup folder and number of backups to keep:
#' qda_backup(path = file.path(tempfile(), "my-backups"), keep = 20, quiet = TRUE)
#' qda_close()
qda_backup <- function(path = NULL, keep = 10, quiet = FALSE, auto = FALSE) {
  .write_backup(path, keep, quiet, if (isTRUE(auto)) "auto_snapshot" else "backup")
}

#' Write the zip file of qda_backup().
#' In: `path`, `keep`, `quiet` as there; `action` (name of the event,
#' NULL: the caller logs it); `label`
#' (added to the file name; such a backup is never deleted by the rotation).
#' Out: invisibly, the path of the zip file.
#' @noRd
.write_backup <- function(path = NULL, keep = 10, quiet = FALSE, action = "backup", label = "") {
  qda_con()
  project_file <- project_path()
  backup_dir <- path %||% default_backup_dir()
  if (!.writable_dir(backup_dir)) {
    backup_dir <- file.path(dirname(project_file), "jellyqda-backups")
    .writable_dir(backup_dir)
    warning(sprintf(.t("Backup-Pfad nicht beschreibbar - fallback: %s"), backup_dir), call. = FALSE)
  }
  # projects in neighbouring folders share the backup folder. The key of the
  # full path keeps two projects with the same file name apart: the rotation
  # of one deleted the backups of the other (EN-1)
  path_key <- substr(digest::digest(enc2utf8(normalizePath(project_file, winslash = "/", mustWork = FALSE)),
                                    algo = "md5", serialize = FALSE), 1, 8)
  project_name <- paste0(tools::file_path_sans_ext(basename(project_file)), "-", path_key)
  zip_file <- .free_backup_name(backup_dir, project_name, label)
  originals <- .project_originals()
  # under another name first: an unfinished file (full disk) must not stay,
  # count as a backup and push a good one out of the rotation (EN-20)
  # The folder is in the backup folder, not in R's temporary folder: that one may
  # be on another, unencrypted disk
  work_dir <- paste0(zip_file, ".part")
  dir.create(work_dir)
  on.exit(.remove_unfinished(work_dir), add = TRUE)
  # not the project file itself: another program may be writing to it, and half
  # a change in the zip file cannot be opened (ST-33)
  con <- qda_con()
  tryCatch(DBI::dbExecute(con, "VACUUM INTO ?", params = list(file.path(work_dir, basename(project_file)))),
           error = function(error) .stop_cannot_write(error, project_file))   # R/open.R
  unfinished <- file.path(work_dir, "backup.zip")
  zip::zip(unfinished, files = basename(project_file), root = work_dir)
  if (length(originals)) zip::zip_append(unfinished, files = originals, root = dirname(project_file))
  if (!file.rename(unfinished, zip_file)) stop("The backup could not be written: ", zip_file, call. = FALSE)
  # backup_pattern: "<project>-<key>_<date>-<time>.zip"; special characters of the
  # project name are escaped so that they match literally
  backup_pattern <- paste0("^", gsub("([.|()\\^{}+$*?\\[\\]])", "\\\\\\1", project_name),
                "_[0-9]{8}-[0-9]{6}\\.zip$")
  existing_backups <- list.files(backup_dir, pattern = backup_pattern, full.names = TRUE)
  # rotation: delete the oldest (the names sort by date and time)
  if (length(existing_backups) > keep) {
    unlink(sort(existing_backups)[seq_len(length(existing_backups) - keep)])
  }
  if (!is.null(action)) log_event(action, list(file = zip_file, keep = keep, n_files = 1L + length(originals)))
  if (!quiet) message("jellyqda backup written: ", zip_file)
  invisible(zip_file)
}

#' The path for a new backup. The name holds the time in seconds; if it is taken,
#' the next free second: two merges within one second must not share one file,
#' the backup from before the first would be lost (ST-32).
#' In: `dir`, `project_name`, `label` (see .write_backup()). Out: a path.
#' @noRd
.free_backup_name <- function(dir, project_name, label) {
  time <- Sys.time()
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
  for (path in list.files(work_dir, full.names = TRUE)) try(close(file(path, "wb")), silent = TRUE)
  unlink(work_dir, recursive = TRUE)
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
    if (events_since >= snapshot_every) {
      .jellyqda_env$auto_busy <- TRUE
      on.exit(.jellyqda_env$auto_busy <- FALSE, add = TRUE)
      tryCatch(qda_backup(quiet = TRUE, auto = TRUE), error = function(error) {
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
  sprintf(.t("Das automatische Backup ist fehlgeschlagen: %s. Dein Projekt ist gespeichert, aber ohne neues Backup. Ist die Festplatte voll?"),
          reason)
}

#' The original files that belong to the open project. Several projects in one
#' folder share originals/, so the folder may hold files of the others.
#' Out: paths relative to the project folder, only files that exist.
#' @noRd
.project_originals <- function() {
  sources <- DBI::dbGetQuery(qda_con(), "SELECT name, meta_json FROM sources")
  # damaged details of one document must not stop the backup of the project
  details <- lapply(sources$meta_json, .read_details)
  damaged <- vapply(details, is.null, logical(1))
  if (any(damaged)) {
    warning(sprintf(.t("Angaben zum Dokument nicht lesbar, sein Original fehlt im Backup: %s"),
                    paste(.mark_utf8(sources$name[damaged]), collapse = ", ")), call. = FALSE)
  }
  originals <- unlist(lapply(details, function(detail) as.list(detail)$original))
  # basename(): a prepared project file must not add files from elsewhere
  originals <- file.path("originals", unique(basename(as.character(originals[!is.na(originals)]))))
  originals[file.exists(file.path(project_dir(), originals)) & basename(originals) != "originals"]
}
