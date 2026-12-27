# jellyqda :: steps.R -- a change and its event are saved together or not at all
#
#   .in_one_step({...})  everything in the braces is one database transaction:
#                        the change of the data and log_event() (utils.R)
#   .begin_step(), .end_step()  the same in two parts, for qda_merge()
#
# Why: the event holds what undo needs (R/history.R). If it was saved
# separately and that failed (full disk, project file replaced), the change
# stayed in the project, not logged and impossible to undo (EN-2).
#
# Rule: every function that changes the project does it inside
# .in_one_step(), together with its log_event().

#' Run `code` as one step: saved completely, or not at all after an error.
#' A step inside another step belongs to the outer one. No return() in
#' `code`: leaving early counts as an error, and nothing is saved.
#' In: `code` (an expression; variables set in it exist after it as usual).
#' Out: invisibly, the value of `code`; an error is passed on.
#' @noRd
.in_one_step <- function(code) {
  if (isTRUE(.jellyqda_env$in_step)) return(invisible(force(code)))
  .begin_step()
  saved <- FALSE
  on.exit(if (!saved) .end_step(save = FALSE), add = TRUE)
  result <- tryCatch(force(code), error = function(error) {
    .stop_cannot_write(error, .jellyqda_env$path)   # R/open.R; other errors stay as they are
  })
  .end_step(save = TRUE)
  saved <- TRUE
  .backup_if_due()   # R/backup.R
  invisible(result)
}

#' Start a step. IMMEDIATE: waits here if another program is writing to the
#' file, and not in the middle of the step. Out: invisible NULL.
#' @noRd
.begin_step <- function() {
  # on a line of its own: inside dbExecute(), R would turn the message "project
  # file is gone" (ST-20) into another kind of error
  con <- qda_con()
  tryCatch(DBI::dbExecute(con, "BEGIN IMMEDIATE"),
           error = function(error) .stop_cannot_write(error, .jellyqda_env$path))   # R/open.R
  .jellyqda_env$in_step <- TRUE
  invisible(NULL)
}

#' End a step: save it, or take everything back.
#' In: `save` (TRUE / FALSE). Out: invisible NULL. If saving fails, there is an
#' error and the step is still open: call it again with FALSE.
#' @noRd
.end_step <- function(save) {
  con <- .jellyqda_env$con   # not qda_con(): it stops if the file is gone
  if (save) {
    tryCatch(DBI::dbExecute(con, "COMMIT"),
             error = function(error) .stop_cannot_write(error, .jellyqda_env$path))
  } else {
    # after some errors SQLite has taken the step back itself already
    try(DBI::dbExecute(con, "ROLLBACK"), silent = TRUE)
    # ids of the rows taken back are given again: forget what was read
    .jellyqda_env$texts <- NULL
    .jellyqda_env$hist <- NULL
  }
  .jellyqda_env$in_step <- FALSE
  invisible(NULL)
}
