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
  qda_backup(.app_backup_dir())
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
