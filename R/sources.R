# jellyqda :: sources.R -- qda_sources() + document variables per source
# (qda_source_vars/set_var/del_var, stored in sources.meta_json$variables).
# (Cases have variables of their own, see cases_vars.R.)

# Sources --------------------------------------------------------------------

#' List all imported sources
#'
#' @return A tibble with one row per source: `id`, `name`, `format`, `chars`,
#'   `segments` (numbered paragraphs, see [qda_view()]), `coded_chars` and
#'   `imported_at`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_sources()
#' qda_close()
qda_sources <- function() {
  con <- qda_con()
  rows <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources ORDER BY id")
  rows$frozen_text <- .frozen_texts(rows$id)     # cached (utils.R)
  codings <- DBI::dbGetQuery(con, "SELECT source_id, start, end FROM codings")
  # segments: stored ones counted in SQL; documents without stored segments
  # use the automatic blank-line segments of their text (as .segments_for())
  stored_counts <- DBI::dbGetQuery(con, "SELECT source_id, COUNT(*) AS n FROM segments GROUP BY source_id")
  n_segments <- stored_counts$n[match(rows$id, stored_counts$source_id)]
  automatic <- is.na(n_segments)
  n_segments[automatic] <- vapply(rows$frozen_text[automatic], function(text) nrow(.segments_of(text)), integer(1),
                                  USE.NAMES = FALSE)
  tibble::tibble(
    id = rows$id,
    name = rows$name,
    format = rows$format,
    chars = nchar(rows$frozen_text, type = "chars"),
    segments = as.integer(n_segments),
    coded_chars = .coded_chars_per_source(rows$id, codings),
    imported_at = vapply(rows$meta_json, function(meta_json) {
      imported_at <- jsonlite::fromJSON(meta_json)$imported_at
      if (is.null(imported_at)) NA_character_ else imported_at
    }, character(1))
  )
}

# --- variables (attributes of a document, e.g. role or age) per source -------
# Stored inside sources.meta_json$variables as a named list: key = value.

#' id, name and meta_json of a source -- without the (possibly long) text.
#' @noRd
.source_meta <- function(source) {
  .check_one(source, "source")
  con <- qda_con()
  source_row <- if (is.numeric(source)) {
    DBI::dbGetQuery(con, "SELECT id, name, meta_json FROM sources WHERE id = ?", params = list(as.integer(source)))
  } else {
    DBI::dbGetQuery(con, "SELECT id, name, meta_json FROM sources WHERE name = ?", params = list(as.character(source)))
  }
  if (nrow(source_row) == 0) stop(sprintf("No source found for '%s'.", source), call. = FALSE)
  if (nrow(source_row) > 1) stop(sprintf("'%s' matches several sources; use the id.", source), call. = FALSE)
  source_row
}

#' Get the variables (case attributes) of a source
#'
#' @param source Source id or name.
#' @return Named character vector, e.g. `c(age = "32", gender = "f")`.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_source_set_var(1, "age", "34")
#' qda_source_vars(1)
#' qda_close()
qda_source_vars <- function(source) {
  meta <- jsonlite::fromJSON(.source_meta(source)$meta_json)
  variables <- meta$variables
  if (is.null(variables)) return(character())
  variables <- unlist(variables)
  stats::setNames(as.character(variables), names(variables))
}

#' Set a variable (case attribute) on a source
#'
#' @param source Source id or name.
#' @param key Variable name (e.g. `"age"`).
#' @param value Value (character).
#' @return Invisibly, the named character vector of all variables.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_source_set_var(1, "age", "34")
#' qda_source_set_var(1, "role", "project lead")
#' qda_source_vars(1)
#' qda_close()
qda_source_set_var <- function(source, key, value) {
  con <- qda_con()
  source_row <- .source_meta(source)   # no need for the text
  .check_string(key, "key"); .check_string(value, "value")
  if (!nzchar(trimws(as.character(key)))) stop("A variable needs a name.", call. = FALSE)
  meta <- jsonlite::fromJSON(source_row$meta_json)
  if (is.null(meta$variables)) meta$variables <- list()
  # the same value again: nothing changes, no undo step (ST-16)
  if (identical(as.character(meta$variables[[as.character(key)]] %||% NA), as.character(value))) {
    return(invisible(qda_source_vars(source_row$id)))
  }
  meta$variables[[as.character(key)]] <- as.character(value)
  before <- .snapshot_rows("sources", source_row$id)
  DBI::dbExecute(con, "UPDATE sources SET meta_json = ? WHERE id = ?",
                 params = list(.to_json(meta), source_row$id))
  log_event("source_var_set", list(source_id = source_row$id, key = key, value = as.character(value)),
            changes = list(.change_record("sources", before, .snapshot_rows("sources", source_row$id))),
            desc = sprintf(.t("Variable gesetzt: %s = '%s' (%s)"), key, value, source_row$name))
  invisible(qda_source_vars(source_row$id))
}

#' Delete a variable from a source
#'
#' @param source Source id or name.
#' @param key Variable name to remove.
#' @return Invisibly, the remaining named character vector.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_source_set_var(1, "age", "34")
#' qda_source_del_var(1, "age")
#' qda_source_vars(1)
#' qda_close()
qda_source_del_var <- function(source, key) {
  con <- qda_con()
  source_row <- .source_meta(source)   # no need for the text
  .check_string(key, "key")
  meta <- jsonlite::fromJSON(source_row$meta_json)
  # nothing to delete: no undo step (ST-6)
  if (is.null(meta$variables) || !as.character(key) %in% names(meta$variables)) {
    return(invisible(qda_source_vars(source_row$id)))
  }
  meta$variables[[as.character(key)]] <- NULL
  before <- .snapshot_rows("sources", source_row$id)
  DBI::dbExecute(con, "UPDATE sources SET meta_json = ? WHERE id = ?",
                 params = list(.to_json(meta), source_row$id))
  log_event("source_var_del", list(source_id = source_row$id, key = key),
            changes = list(.change_record("sources", before, .snapshot_rows("sources", source_row$id))),
            desc = sprintf(.t("Variable gel\u00f6scht: %s (%s)"), key, source_row$name))
  invisible(qda_source_vars(source_row$id))
}
