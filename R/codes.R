# jellyqda :: codes.R -- the code system ("codebook"): list, add, rename,
# delete, move and colour codes: qda_codes(), qda_code_add/rename/delete/move(),
# qda_code_set_color().
# Codes are a self-referencing tree (each code may name its parent_id);
# paths are 'A / B / C'.
# New and renamed labels must not be empty and must not contain " / " (the
# path separator), see .check_code_label().
# qda_code_move() has a cycle check. Deleting a code deletes sub-codes+codings.

# Codebook -------------------------------------------------------------------

#' List the codebook
#'
#' @return A tibble with one row per code: `id`, `label`, `parent_id`, `color`,
#'   `description` (definition), `anchor` (anchor examples), `coding_rule`,
#'   `path` (hierarchical `parent / child` label path) and
#'   `n_codings` (how many codings use this code).
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_codes()
#' qda_close()
qda_codes <- function() {
  con <- qda_con()
  rows <- DBI::dbGetQuery(con,
    "SELECT id, label, parent_id, color, description, anchor, coding_rule FROM codes ORDER BY id")
  counts <- DBI::dbGetQuery(con, "SELECT code_id, COUNT(*) AS n FROM codings GROUP BY code_id")
  n_codings <- counts$n[match(rows$id, counts$code_id)]
  tibble::tibble(
    id = rows$id,
    label = rows$label,
    parent_id = rows$parent_id,
    color = .safe_color(rows$color),
    description = rows$description,
    anchor = ifelse(is.na(rows$anchor), "", rows$anchor),
    coding_rule = ifelse(is.na(rows$coding_rule), "", rows$coding_rule),
    path = .code_paths(rows),
    n_codings = ifelse(is.na(n_codings), 0L, as.integer(n_codings))
  )
}

#' Add a code to the codebook
#'
#' Codes form a tree: pass `parent` (id or label) to create a sub-code.
#' Inductive codes can simply be added without a parent while coding.
#'
#' @param label Code label. Unique per parent; not empty and without
#'   `" / "`, which separates the levels of a code path.
#' @param parent Optional parent code (id or unique label).
#' @param color Highlight color; a palette color is assigned automatically if
#'   omitted.
#' @param description Optional description of the code.
#' @return Invisibly, a one-row tibble describing the new code.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")                    # top level
#' qda_code_add("SME", parent = "Career path")    # subcode (inherits the colour)
#' qda_code_add("Motivation", color = "#56B4E9", description = "Reasons and drives")
#' qda_codes()
#' qda_close()
qda_code_add <- function(label, parent = NULL, color = NULL, description = "") {
  .in_one_step({
    out <- .code_insert(label, parent = parent, color = color, description = description)
    log_event("code_add", list(code_id = out$id, label = out$label,
                               parent_id = if (is.na(out$parent_id)) NULL else out$parent_id),
              changes = list(.change_record("codes", .snapshot_rows("codes", integer()),
                                            .snapshot_rows("codes", out$id))),
              desc = sprintf(.t("Code angelegt: '%s'"), out$label))
  })
  invisible(out)
}

#' Check and insert a new code without an event of its own: qda_code_add()
#' logs it as one undo step; qda_query_to_code() puts it into the same undo
#' step as its codings (stress test ST-19).
#' @noRd
.code_insert <- function(label, parent = NULL, color = NULL, description = "") {
  con <- qda_con()
  # several names gave "must not be empty", NA as description a SQLite error (ST-15)
  .check_string(label, "label"); .check_string(description, "description")
  label <- .clean_code_label(label)
  .check_code_label(label)
  parent_id <- if (is.null(parent)) NA_integer_ else .resolve_code(parent)$id
  if (!is.null(color)) .check_color(color)
  # IFNULL on both sides: a top-level code has parent_id NULL, and "x = NULL"
  # is never true in SQL (stress test ST-1)
  siblings <- DBI::dbGetQuery(con, "SELECT label FROM codes WHERE IFNULL(parent_id, 0) = IFNULL(?, 0)",
                              params = list(parent_id))
  if (any(.is_label(siblings$label, label))) {
    stop(sprintf("A code '%s' already exists under this parent.", label), call. = FALSE)
  }
  if (is.null(color) && !is.na(parent_id)) {
    # a subcode takes the colour of its code family (top-level code)
    code_tree <- .code_tree(DBI::dbGetQuery(con, "SELECT id, label, parent_id, color FROM codes"))
    color <- code_tree$root_color[code_tree$id == parent_id][1]
  }
  if (is.null(color)) {
    # next palette colour not yet used by a top-level code
    used_colors <- DBI::dbGetQuery(con, "SELECT color FROM codes WHERE parent_id IS NULL")$color
    free_colors <- setdiff(.PALETTE, used_colors)
    n_top_codes <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM codes WHERE parent_id IS NULL")$n
    color <- if (length(free_colors)) free_colors[1] else .PALETTE[(n_top_codes %% length(.PALETTE)) + 1]
  }
  DBI::dbExecute(
    con, "INSERT INTO codes (label, parent_id, color, description) VALUES (?, ?, ?, ?)",
    params = list(label, parent_id, color, as.character(description))
  )
  new_id <- DBI::dbGetQuery(con, "SELECT last_insert_rowid() AS id")$id
  tibble::tibble(id = new_id, label = label, parent_id = parent_id,
                 color = color, description = as.character(description))
}

#' Rename a code
#'
#' @param code Code id or unique label.
#' @param new_label New label (must be unique under the same parent; not
#'   empty and without `" / "`, the path separator).
#' @return Invisibly, a one-row tibble with the updated code.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code_rename("SME", "Small company")
#' qda_codes()$path
#' qda_close()
qda_code_rename <- function(code, new_label) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  new_label <- .clean_code_label(new_label)
  .check_code_label(new_label)
  if (identical(new_label, code_row$label)) {   # no undo step (ST-6)
    return(invisible(tibble::tibble(id = code_row$id, label = new_label)))
  }
  siblings <- DBI::dbGetQuery(
    con, "SELECT label FROM codes WHERE IFNULL(parent_id, 0) = IFNULL(?, 0) AND id != ?",
    params = list(code_row$parent_id, code_row$id)
  )
  if (any(.is_label(siblings$label, new_label))) {
    stop(sprintf("A code '%s' already exists under this parent.", new_label), call. = FALSE)
  }
  before <- .snapshot_rows("codes", code_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codes SET label = ? WHERE id = ?",
                   params = list(new_label, code_row$id))
    log_event("code_rename", list(code_id = code_row$id, old_label = code_row$label, new_label = new_label),
              changes = list(.change_record("codes", before, .snapshot_rows("codes", code_row$id))),
              desc = sprintf(.t("Code umbenannt: '%s' -> '%s'"), code_row$label, new_label))
  })
  invisible(tibble::tibble(id = code_row$id, label = new_label, parent_id = code_row$parent_id))
}

#' Delete a code (and its sub-codes and their codings)
#'
#' @param code Code id or unique label.
#' @return Invisibly, a one-row tibble with the number of deleted codes and
#'   codings.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_code_delete("Career path")   # with its subcodes and codings
#' nrow(qda_codes())
#' qda_undo()                       # everything is back
#' nrow(qda_codes())
#' qda_close()
qda_code_delete <- function(code) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  # the code and all its subcodes, found by a recursive SQL query
  family_ids <- DBI::dbGetQuery(con, "
    WITH RECURSIVE sub(id) AS (
      SELECT ? UNION SELECT c.id FROM codes c JOIN sub ON c.parent_id = sub.id
    ) SELECT id FROM sub", params = list(code_row$id))$id
  n_codings <- DBI::dbGetQuery(
    con, sprintf("SELECT COUNT(*) AS n FROM codings WHERE code_id IN (%s)",
                 paste(family_ids, collapse = ",")))$n
  # snapshot for undo: the codes, ALL their codings and summaries (summaries
  # are removed by ON DELETE CASCADE) -- so undo restores everything
  family_list <- paste(family_ids, collapse = ",")
  coding_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM codings WHERE code_id IN (%s)", family_list))$id
  summary_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM summaries WHERE code_id IN (%s)", family_list))$id
  # code memos are removed by ON DELETE CASCADE as well
  memo_ids <- DBI::dbGetQuery(con, sprintf("SELECT id FROM memos WHERE code_id IN (%s)", family_list))$id
  before <- list(codes = .snapshot_rows("codes", family_ids), codings = .snapshot_rows("codings", coding_ids),
                 summaries = .snapshot_rows("summaries", summary_ids), memos = .snapshot_rows("memos", memo_ids))
  .in_one_step({
    DBI::dbExecute(con, sprintf("DELETE FROM codings WHERE code_id IN (%s)",
                                paste(family_ids, collapse = ",")))
    DBI::dbExecute(con, sprintf("DELETE FROM codes WHERE id IN (%s)",
                                paste(family_ids, collapse = ",")))
    log_event("code_delete", list(code_id = code_row$id, label = code_row$label,
                                  deleted_code_ids = family_ids, deleted_codings = n_codings),
              changes = list(.change_record("codes", before$codes, .snapshot_rows("codes", integer())),
                             .change_record("codings", before$codings, .snapshot_rows("codings", integer())),
                             .change_record("summaries", before$summaries, .snapshot_rows("summaries", integer())),
                             .change_record("memos", before$memos, .snapshot_rows("memos", integer()))),
              desc = sprintf(.t("Code gel\u00f6scht: '%s' (mit %d Unter-Codes und %d Codings)"),
                             code_row$label, length(family_ids) - 1L, n_codings))
  })
  invisible(tibble::tibble(codes_deleted = length(family_ids), codings_deleted = n_codings))
}

#' Move a code to a new parent (re-parent), e.g. after drag & drop in the app
#'
#' @param code Code id or label to move.
#' @param parent New parent code id/label, or `NULL` to move to the top level.
#' @return Invisibly, a one-row tibble with the updated code.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code_add("Motivation")
#' qda_code_move("SME", parent = "Motivation")
#' qda_code_move("SME", parent = NULL)   # back to the top level
#' qda_codes()$path
#' qda_close()
qda_code_move <- function(code, parent = NULL) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  if (!is.null(parent)) .check_one(parent, "parent")
  parent_id <- if (is.null(parent) || parent == "") NA_integer_ else .resolve_code(parent)$id
  if (identical(as.integer(parent_id), as.integer(code_row$parent_id))) {   # already there: no undo step (ST-6)
    return(invisible(tibble::tibble(id = code_row$id, parent_id = parent_id)))
  }
  if (!is.na(parent_id) && parent_id == code_row$id) {
    stop("A code cannot be its own parent.", call. = FALSE)
  }
  # the new parent must not have a code with the same label already
  # (otherwise the unique index answers with an SQLite error, ST-9)
  siblings <- DBI::dbGetQuery(
    con, "SELECT label FROM codes WHERE IFNULL(parent_id, 0) = IFNULL(?, 0) AND id != ?",
    params = list(parent_id, code_row$id))
  if (any(.is_label(siblings$label, code_row$label))) {
    stop(sprintf(.t("Unter dem neuen Parent gibt es schon einen Code '%s'; erst umbenennen oder zusammenf\u00fchren."),
                 code_row$label), call. = FALSE)
  }
  if (!is.na(parent_id)) {
    # cycle check: walk up from the new parent; must never reach the moved code
  # (0 = no parent: the top of the tree is reached)
    ancestor_id <- parent_id
    while (!is.na(ancestor_id) && ancestor_id != 0) {
      if (ancestor_id == code_row$id) stop("Cannot move a code under one of its own sub-codes.", call. = FALSE)
      ancestor_id <- DBI::dbGetQuery(con, "SELECT IFNULL(parent_id, 0) AS p FROM codes WHERE id = ?",
                            params = list(ancestor_id))$p[1]
    }
  }
  before <- .snapshot_rows("codes", code_row$id)
  .in_one_step({
    DBI::dbExecute(con, "UPDATE codes SET parent_id = ? WHERE id = ?",
                   params = list(if (is.na(parent_id)) NA_integer_ else parent_id, code_row$id))
    log_event("code_move", list(code_id = code_row$id,
                                old_parent_id = if (is.na(code_row$parent_id)) NULL else code_row$parent_id,
                                new_parent_id = if (is.na(parent_id)) NULL else parent_id),
              changes = list(.change_record("codes", before, .snapshot_rows("codes", code_row$id))),
              desc = sprintf(.t("Code verschoben: '%s'"), code_row$label))
  })
  invisible(tibble::tibble(id = code_row$id, parent_id = parent_id))
}

#' Change the colour of a code
#'
#' In the app, subcodes are always shown in the colour of their top-level
#' code; changing the colour of a top-level code therefore re-colours the
#' whole code family. With `family = TRUE` (default) the stored colour of all
#' subcodes is updated as well, so exports show the same colour.
#'
#' @param code Code id or unique label.
#' @param color New colour as `"#RRGGBB"`.
#' @param family Logical; also set the colour of all subcodes.
#' @return Invisibly, a one-row tibble with the updated code.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code_set_color("Career path", "#0072B2")   # whole code family
#' qda_codes()$color
#' qda_close()
qda_code_set_color <- function(code, color, family = TRUE) {
  con <- qda_con()
  code_row <- .resolve_code(code)
  color <- .check_color(color)
  code_ids <- code_row$id
  if (isTRUE(family)) {
    code_ids <- .code_descendants(DBI::dbGetQuery(con, "SELECT id, parent_id FROM codes"), code_row$id)
  }
  before <- .snapshot_rows("codes", code_ids)
  .in_one_step({
    DBI::dbExecute(con, sprintf("UPDATE codes SET color = ? WHERE id IN (%s)",
                                paste(code_ids, collapse = ",")), params = list(color))
    log_event("code_update", list(code_id = code_row$id, old_color = code_row$color, new_color = color),
              changes = list(.change_record("codes", before, .snapshot_rows("codes", code_ids))),
              desc = sprintf(.t("Farbe von Code '%s' ge\u00e4ndert"), code_row$label))
  })
  invisible(tibble::tibble(id = code_row$id, label = code_row$label, color = color))
}

#' A new code label as it is stored: NFC, like every text. "\u00fc" as one letter or
#' as "u" + two dots looks the same, so it must not make two codes (EN-9).
#' @noRd
.clean_code_label <- function(label) stringi::stri_trans_nfc(as.character(label))

#' Which `labels` are the code name `label`? First exactly as written: an older
#' project may hold both forms of one name; otherwise the same letters (EN-9).
#' Names of cases and documents are compared and stored the same way (EN-37).
#' Out: TRUE / FALSE for each label.
#' @noRd
.is_label <- function(labels, label) {
  exact <- labels == label
  if (any(exact)) exact else .clean_code_label(labels) == .clean_code_label(label)
}

#' Where the code paths `paths` stand in `table`: like match(), first exactly as
#' written, then by the same letters (ST-51). Out: positions, NA = not there.
#' @noRd
.match_paths <- function(paths, table) {
  exact <- match(paths, table)
  ifelse(is.na(exact), match(.clean_code_label(paths), .clean_code_label(table)), exact)
}

#' Check a new code label: not empty (or only spaces) and without " / ".
#' " / " separates the levels of a code path ("Career path / SME"); a top-level
#' code called "Career path / SME" would have the same path as the subcode SME
#' below "Career path", and every lookup by path would hit both. Only checked
#' when a code is created or renamed, so existing projects keep working.
#' @noRd
.check_code_label <- function(label) {
  if (length(label) != 1 || is.na(label) || !nzchar(trimws(label))) {
    stop(.t("Der Code-Name darf nicht leer sein."), call. = FALSE)
  }
  if (grepl(" / ", label, fixed = TRUE)) {
    message_text <- .t("Code-Namen d\u00fcrfen kein \u201e / \u201c enthalten, es trennt die Ebenen im Code-Pfad: %s")
    stop(sprintf(message_text, label), call. = FALSE)
  }
  invisible(TRUE)
}
