# Findings of the stress test of 2026-12-26 (ST-60 to ST-67). ST-60, ST-63 and ST-64
# happen in the browser only.

# in: path of the open project; out: a connection that keeps other writers out
lock_project <- function(path) {
  DBI::dbExecute(qda_con(), "PRAGMA busy_timeout = 20")
  other <- DBI::dbConnect(RSQLite::SQLite(), path)
  DBI::dbExecute(other, "BEGIN IMMEDIATE")
  other
}
unlock_project <- function(other) { DBI::dbExecute(other, "ROLLBACK"); DBI::dbDisconnect(other) }

test_that("the memo being written stays visible, whatever the filters say (ST-61)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(memo_filter = "document", memo_only_doc = TRUE, new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = TRUE))
    expect_match(output$memos_list$html, "memo_edit_memo_1", fixed = TRUE)
    session$setInputs(cancel_edit = 1)
    expect_no_match(output$memos_list$html, "memokey", fixed = TRUE)
  })
})

test_that("removing a comment while another program writes does not end the session (ST-62)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1); qda_coding_set_memo(1, "bleibt")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(memo_filter = "all")
    other <- lock_project(path)
    session$setInputs(del_comment = 1)
    unlock_project(other)
    expect_false(session$isClosed())
  })
  expect_equal(qda_codings()$memo, "bleibt")
})

test_that("both spellings of a variable name in one document can be used (ST-66)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1)
  one <- "T\u00fcr"; two <- "Tu\u0308r"
  json <- as.character(jsonlite::toJSON(list(variables = stats::setNames(list("a", "b"), c(two, one))), auto_unbox = TRUE))
  DBI::dbExecute(jellyqda:::qda_con(), "UPDATE sources SET meta_json = ?", params = list(json))
  hits <- function(name, value) nrow(qda_query(all = "A", unit = "document", vars = stats::setNames(list(value), name)))
  expect_equal(c(hits(two, "a"), hits(one, "b"), hits(two, "b")), c(1, 1, 0))
  expect_true("a" %in% names(qda_case_matrix(two))); expect_true("b" %in% names(qda_case_matrix(one)))
  expect_equal(qda_cases_from_variable(two)$name, "a")
})

test_that("odd variable names get a clear message (ST-67)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  for (value in list(NA, c("a", "b"), character(0))) {
    expect_error(qda_case_matrix(value), "single value")
    expect_error(qda_cases_from_variable(value), "single value")
  }
})

test_that("'Rescue project' saves what was being typed (ST-65)", {
  skip_on_os("windows")
  env <- jellyqda:::.jellyqda_env
  path <- new_project(); on.exit({ qda_close(); env$rescue_note <- NULL }, add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1); qda_memo_add("alt")
  item <- function(field, owner, text, base = "", ...)
    list(key = paste0(field, "|", owner), field = field, owner = owner, text = text, base = base, ...)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(new_memo = list(kind = "project"))
    file.remove(path)
    session$setInputs(rescue_texts = list(
      items = list(item("cb_comment", "1", "Kommentar", sent = list()), item("memo_edit_memo_1", "", "alt und neu", "alt")),
      mayring = list(item("cb_para", "1", "Paraphrase")),
      guide = list(id = 1, def = "Definition", anchor = "", rule = ""),
      memo = list(text = "neues Memo", title = "Titel"), loose = list("in der Leiste", "")))
    session$setInputs(rescue_btn = 1)
  })
  expect_equal(qda_codings()[c("memo", "paraphrase")], tibble::tibble(memo = "Kommentar", paraphrase = "Paraphrase"))
  expect_equal(qda_memos()$text_, c("alt und neu", "neues Memo")); expect_equal(qda_memos()$title[2], "Titel")
  expect_equal(qda_codes()$description, "Definition")
  expect_match(env$rescue_note, "gespeichert.*Nicht gespeichert: \u201ein der Leiste\u201c$")
  # every text is a step of its own
  qda_undo(); expect_equal(nrow(qda_memos()), 1)
})

test_that("a typed text that cannot be saved after a rescue is shown, never dropped (ST-65)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1, memo = "neuer")
  rescued <- jellyqda:::.save_rescued_texts
  expect_length(rescued(NULL), 0)                                              # nothing typed, nothing said
  expect_length(rescued(list(items = list(), memo = list(text = "", title = ""), loose = list(""))), 0)
  old <- list(key = "cb_comment|1", field = "cb_comment", owner = "1", text = "alter Entwurf", base = "alt")
  expect_match(rescued(list(items = list(old))), "alter Entwurf")
  expect_equal(qda_codings()$memo, "neuer")
  expect_match(rescued(list(guide = list(id = 99, def = "Definition", anchor = "", rule = ""))), "\u201eDefinition\u201c")
  expect_match(rescued(list(memo = list(text = "ohne Bezug", title = "")), list(kind = "code", code = 99)), "ohne Bezug")
  expect_match(rescued(list(memo = list(text = "ohne Formular", title = ""))), "ohne Formular")
})

test_that("no file field of the app shows the English text of Shiny (F-27)", {
  # without "?lang=de": the app would keep that language for the tests after this one
  expect_no_match(as.character(jellyqda:::.jellyqda_ui()), "No file selected", fixed = TRUE)
})
