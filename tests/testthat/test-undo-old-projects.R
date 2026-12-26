# Undo of actions recorded by older versions, without a snapshot (.legacy_undo() in
# R/undo.R). The events are written as those versions did: only the fields below.

# Do `change`, then make its event look like one of an older version.
# in: change (a call), fields (the names that version wrote); out: nothing
as_older_version <- function(change, fields) {
  force(change)
  event <- DBI::dbGetQuery(qda_con(), "SELECT id, details FROM events ORDER BY id DESC LIMIT 1")
  details <- jsonlite::parse_json(event$details)
  expect_true(all(fields %in% names(details)))
  DBI::dbExecute(qda_con(), "UPDATE events SET details = ? WHERE id = ?",
                 params = list(as.character(jsonlite::toJSON(details[fields], auto_unbox = TRUE)), event$id))
  .jellyqda_env$hist <- NULL   # read the audit trail again, as after opening
}
older_project <- function() {
  new_project()
  qda_import(ext("interview_01.txt"))
  qda_code_add("Eltern"); qda_code_add("Kind", parent = "Eltern")
  qda_code(1, "Kind", start = 10L, end = 50L, memo = "alt")
  qda_memo_add("freies Memo")
}

test_that("every action of an older version can be undone", {
  coding <- c("coding_id", "source_id", "code_id", "start", "end", "memo")
  steps <- list(
    coding_add = list(quote(qda_code(1, "Eltern", start = 60L, end = 90L)), "coding_id"),
    coding_delete = list(quote(qda_coding_delete(1)), coding),
    coding_memo = list(quote(qda_coding_set_memo(1, "neu")), c("coding_id", "old_memo")),
    memo_add = list(quote(qda_memo_add("noch eins")), "memo_id"),
    memo_delete = list(quote(qda_memo_delete(1)), c("memo_id", "text", "created_at")),
    memo_update = list(quote(qda_memo_update(1, "neu")), c("memo_id", "old_text")),
    code_add = list(quote(qda_code_add("Neu")), c("code_id", "label")),
    code_rename = list(quote(qda_code_rename("Kind", "Anders")), c("code_id", "old_label")),
    code_move = list(quote(qda_code_move("Kind", NULL)), c("code_id", "old_parent_id")))
  for (action in names(steps)) {
    older_project()
    before <- project_state()
    as_older_version(eval(steps[[action]][[1]]), steps[[action]][[2]])
    expect_false(identical(project_state(), before), label = action)
    expect_equal(qda_undo()$undone, action)
    expect_equal(project_state(), before, label = action)
    qda_close()
  }
})

test_that("a new code of an older version stays if it is in use by now", {
  older_project(); on.exit(qda_close(), add = TRUE)
  as_older_version(qda_code_add("Neu"), c("code_id", "label"))
  DBI::dbExecute(qda_con(), "UPDATE codings SET code_id = 3 WHERE id = 1")
  expect_error(qda_undo(), "Delete those first")
  expect_true("Neu" %in% qda_codes()$label)
})
