# Regression tests for the stress test of 2026-12-25, 7th run (ST-53 to ST-59).
# The browser side (js/21-drafts.js) is checked by hand, steps in the report.

# in: path of the open project; out: a connection that keeps other writers out
lock_project <- function(path) {
  DBI::dbExecute(qda_con(), "PRAGMA busy_timeout = 20")
  other <- DBI::dbConnect(RSQLite::SQLite(), path)
  DBI::dbExecute(other, "BEGIN IMMEDIATE")
  other
}
unlock_project <- function(other) { DBI::dbExecute(other, "ROLLBACK"); DBI::dbDisconnect(other) }

test_that("Ctrl+S in a new memo opens the saved memo for writing on (ST-53)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = TRUE))
    expect_equal(rv$edit_entry, "memo_1"); expect_null(rv$memo_new)
    session$setInputs(cancel_edit = 1, new_memo = list(kind = "project", t = 2))
    session$setInputs(memo_new_save = list(text = "zwei", title = "", keep = FALSE))
    expect_null(rv$edit_entry)
  })
})

test_that("a memo that cannot be saved stays in its form (ST-54)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_memo_add("alt")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(new_memo = list(kind = "project"), edit_memo_entry = "memo_1")
    other <- lock_project(path)
    session$setInputs(memo_new_save = list(text = "neu", title = ""))
    session$setInputs(save_memo_entry = list(key = "memo_1", text = "neu", title = ""))
    unlock_project(other)
    expect_equal(rv$memo_new$kind, "project"); expect_equal(rv$edit_entry, "memo_1")
  })
})

test_that("an action that cannot write shows a message, the session goes on (ST-54)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1)
  shown <- character()
  testthat::local_mocked_bindings(showNotification = function(ui, ...) shown <<- c(shown, as.character(ui)), .package = "shiny")
  other <- lock_project(path); on.exit(unlock_project(other), add = TRUE, after = FALSE)
  for (action in list(quote(qda_code(1, "A", start = 1, end = 5)), quote(qda_coding_delete(1)))) {
    expect_error(jellyqda:::.or_message(eval(action)), class = "shiny.silent.error")
  }
  expect_length(shown, 2)
})

test_that("a second Ctrl+S while the first one works is no conflict (ST-55)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  draft <- function(text, base) list(key = "sum_text|1_1", field = "sum_text", owner = "1_1", text = text, base = base)
  save <- function(item, saved_here = list()) jellyqda:::.save_typed_texts(list(item), saved_here)
  first <- save(draft("eins", ""))
  expect_length(save(draft("eins", ""))$problems, 0)
  expect_length(save(draft("eins zwei", ""), list(`sum_text|1_1` = "eins"))$problems, 0)
  expect_equal(qda_summaries()$text_, "eins zwei")
  # changed elsewhere: still a conflict (EN-35)
  qda_summary_set("A", 1, "von anderswo")
  expect_match(save(draft("alt", "eins"), list(`sum_text|1_1` = "eins zwei"))$problems, "alt", fixed = TRUE)
  expect_equal(qda_summaries()$text_, "von anderswo")
})

test_that("odd arguments get a clear message (ST-58)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_case_add("P1"); qda_code_add("A")
  for (value in list(NA, c("a", "b"), character(0))) {
    expect_error(qda_case_update("P1", name = value), "single value")
    expect_error(qda_case_update("P1", description = value), "single value")
    expect_error(qda_query_to_code(data.frame(), value), "single value")
  }
  expect_error(qda_query(all = NA), "NA")
})

test_that("qda_intercoder_diff() names an empty code (A-18)", {
  paths <- ic_setup(); on.exit(qda_close(), add = TRUE)
  expect_error(qda_intercoder_diff(paths$pb, code = NA), "single value")
})

test_that("the project file disappears: the action stops, the session explains it (ST-54)", {
  skip_on_cran()   # slow
  skip_on_os("windows")   # an open file cannot be moved there
  actions <- list(open = list(open_source = 2), save = list(save_btn = 1), jump = list(goto_pos = list(src = 2, pos = 5)),
                  typed = list(typed_texts = list(items = list(list(key = "sum_text|1_1", field = "sum_text",
                                                                    owner = "1_1", text = "x", base = "")))))
  for (action in names(actions)) {
    path <- new_project()
    qda_import(ext("interview_01.txt")); qda_import(ext("interview_02.md")); qda_code_add("A")
    shiny::testServer(jellyqda:::.jellyqda_server, {
      session$setInputs(open_source = 1)
      file.rename(path, paste0(path, ".moved"))
      do.call(session$setInputs, actions[[action]])
      expect_false(session$isClosed(), label = paste("session closed after", action))
      session$elapse(2100)
      expect_true(gone_shown(), label = paste("dialog after", action))
    })
    qda_close()
  }
})
