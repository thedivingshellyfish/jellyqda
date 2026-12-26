# jellyqda :: cases_vars.R -- variables of cases
#
#   qda_case_vars()     the variables of one case
#   qda_case_set_var()  set a variable (e.g. age = 34)
#   qda_case_del_var()  delete a variable
#
# Same idea as document variables (sources.R), but for cases: they are kept
# in cases.meta_json as {"variables": {...}}. Every change is one undo step.
# qda_case_matrix(by = "<variable>", unit = "case") compares groups of cases.

#' Variables of all cases: named list (case id -> named character vector).
#' @noRd
.all_case_vars <- function() {
  cases <- DBI::dbGetQuery(qda_con(), "SELECT id, meta_json FROM cases ORDER BY id")
  case_vars <- lapply(cases$meta_json, function(meta_json) {
    vars <- .read_details(meta_json)$variables
    if (is.null(vars)) character() else {
      vars <- unlist(vars); stats::setNames(.mark_utf8(as.character(vars)), .mark_utf8(names(vars)))
    }
  })
  stats::setNames(case_vars, as.character(cases$id))
}

#' Variables of a case
#'
#' @param case Case id or name.
#' @return Named character vector (variable name -> value).
#' @seealso [qda_case_set_var()], [qda_source_vars()] for document variables
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_case_add("Person A")
#' qda_case_set_var("Person A", "age", "34")
#' qda_case_vars("Person A")
#' qda_close()
qda_case_vars <- function(case) {
  .all_case_vars()[[as.character(.resolve_case(case)$id)]] %||% character()
}

#' Set a variable of a case
#'
#' @param case Case id or name.
#' @param key Variable name (e.g. `"age"`).
#' @param value Value (stored as text).
#' @return Invisibly, all variables of the case.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_case_add("Person A")
#' qda_case_set_var("Person A", "role", "nurse")
#' qda_case_set_var("Person A", "age", 34)
#' qda_case_vars("Person A")
#' qda_close()
qda_case_set_var <- function(case, key, value) {
  .case_var_change(case, as.character(key), as.character(value))
}

#' Delete a variable of a case
#'
#' @param case Case id or name.
#' @param key Variable name.
#' @return Invisibly, the remaining variables of the case.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_case_add("Person A")
#' qda_case_set_var("Person A", "age", "34")
#' qda_case_del_var("Person A", "age")
#' qda_case_vars("Person A")
#' qda_close()
qda_case_del_var <- function(case, key) {
  .case_var_change(case, as.character(key), NULL)
}

#' Set (value) or delete (NULL) one case variable, as one undo step.
#' @param case case id or name
#' @param key variable name
#' @param value new value, or NULL to delete
#' @return invisibly, the variables of the case after the change
#' @noRd
.case_var_change <- function(case, key, value) {
  con <- qda_con()
  .check_string(key, "key")
  if (!is.null(value)) {
    .check_string(value, "value")
    value <- .clean_code_label(value)   # EN-40
  }
  if (!nzchar(trimws(key))) stop("A variable needs a name.", call. = FALSE)
  .in_one_step({   # read inside the step, see qda_source_set_var() (EN-23)
    case_row <- .resolve_case(case)
    meta <- .details_to_change(case_row$meta_json, case_row$name)
    if (is.null(meta$variables)) meta$variables <- list()
    key <- .variable_key(key, meta$variables)
    unchanged <- if (is.null(value)) !key %in% names(meta$variables)   # nothing to delete (ST-6)
                 else identical(as.character(meta$variables[[key]] %||% NA), as.character(value))   # same value (ST-16)
    if (!unchanged) {   # otherwise no undo step
      meta$variables[[key]] <- value
      before <- .snapshot_rows("cases", case_row$id)
      DBI::dbExecute(con, "UPDATE cases SET meta_json = ? WHERE id = ?", params = list(.to_json(meta), case_row$id))
      changes <- list(.change_record("cases", before, .snapshot_rows("cases", case_row$id)))
      if (is.null(value)) {
        log_event("case_var_del", list(case_id = case_row$id, key = key), changes = changes,
                  desc = sprintf(.t("Fallvariable gel\u00f6scht: %s (%s)"), key, case_row$name))
      } else {
        log_event("case_var_set", list(case_id = case_row$id, key = key, value = value), changes = changes,
                  desc = sprintf(.t("Fallvariable gesetzt: %s = '%s' (%s)"), key, value, case_row$name))
      }
    }
  })
  invisible(qda_case_vars(case_row$id))
}
