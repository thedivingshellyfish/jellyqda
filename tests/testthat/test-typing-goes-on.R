# Ctrl+S while something is still being saved (EN-42 to EN-44). The browser side of
# EN-41 (js/13-memo-panel.js, js/21-drafts.js) is checked by hand, steps in the report.

test_that("a memo being written stays visible, whatever the filter shows (EN-42)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_memo_add("anderes")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(memo_filter = "comment", new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = TRUE))
    expect_match(output$memos_list$html, "memo_edit_memo_2", fixed = TRUE)
    expect_no_match(output$memos_list$html, "anderes", fixed = TRUE)
    session$setInputs(cancel_edit = 1)
    expect_no_match(output$memos_list$html, "eins", fixed = TRUE)
  })
})

test_that("Ctrl+S right after the button of a field is no conflict (EN-43)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1, memo = "eins")
  draft <- list(key = "cb_comment|1", field = "cb_comment", owner = "1", text = "eins zwei", base = "", sent = "eins")
  expect_length(jellyqda:::.save_typed_texts(list(draft))$problems, 0)
  expect_equal(qda_codings()$memo, "eins zwei")
  # Enter was used several times: the browser sends all these texts (ST-64)
  draft$sent <- list("eins", "eins zwei"); draft$text <- "eins zwei drei"
  expect_length(jellyqda:::.save_typed_texts(list(draft))$problems, 0)
  # changed elsewhere: still a conflict (EN-35)
  qda_coding_set_memo(1, "von anderswo")
  expect_length(jellyqda:::.save_typed_texts(list(draft))$problems, 1)
  expect_equal(qda_codings()$memo, "von anderswo")
})

test_that("a comment that cannot be removed does not end the session (EN-44)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1, memo = "bleibt")
  DBI::dbExecute(qda_con(), "PRAGMA busy_timeout = 20")
  other <- DBI::dbConnect(RSQLite::SQLite(), path); on.exit(DBI::dbDisconnect(other), add = TRUE, after = FALSE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    DBI::dbExecute(other, "BEGIN IMMEDIATE")
    session$setInputs(del_comment = 1L)
    DBI::dbExecute(other, "ROLLBACK")
    expect_false(session$isClosed())
  })
  expect_equal(qda_codings()$memo, "bleibt")
})
