# jellyqda :: addins.R -- RStudio addin (menu entry that starts qda_app())
# Role: thin glue between the RStudio Addins menu and the Shiny app in app.R / app_*.R.

# RStudio addins -------------------------------------------------------------
# Thin no-argument wrappers so the Addins menu can trigger the daily workflow.

#' @noRd
qda_addin_backup <- function() {
  if (!qda_is_open()) {
    message("No jellyqda project open. Call qda_open(path) first.")
    return(invisible(NULL))
  }
  # no place of its own, like qda_backup() (CRAN, EN-59)
  folder <- .jellyqda_env$backup_dir %||% .ask_backup_folder()
  if (is.null(folder)) {
    message("No backup written: no folder chosen. In R: qda_backup(\"my-backups\")")
    return(invisible(NULL))
  }
  qda_backup(folder)
}

#' Ask for the backup folder with the dialog of RStudio.
#' Out: a path, or NULL (cancelled, or not in RStudio).
#' @noRd
.ask_backup_folder <- function() {
  if (!requireNamespace("rstudioapi", quietly = TRUE) || !rstudioapi::isAvailable()) return(NULL)
  rstudioapi::selectDirectory(caption = "Folder for the backup", path = project_dir())
}

#' @noRd
qda_addin_stats <- function() {
  if (!qda_is_open()) {
    message("No jellyqda project open. Call qda_open(path) first.")
    return(invisible(NULL))
  }
  # as a message, so that it can be suppressed (CRAN, EN-53)
  stats <- qda_stats()
  message(paste(utils::capture.output(stats), collapse = "\n"))
  invisible(stats)
}
