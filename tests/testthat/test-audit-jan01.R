# Findings of the audit of 1 January 2027: code query, list of codings, English texts
# The language is set as an option: after qda_language() the later tests could not change it

# the texts the app shows as notifications while `code` runs
shown_messages <- function(code) {
  texts <- character()
  testthat::with_mocked_bindings(code(), .package = "shiny",
    showNotification = function(ui, ...) { texts <<- c(texts, paste(as.character(ui), collapse = " ")); "id" })
  texts
}
html_of <- function(output) paste(as.character(output$html), collapse = "")

test_that("query: saving the same hits again does not point to Ctrl+Z (F-32)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  old <- options(jellyqda.lang = "de"); on.exit(options(old), add = TRUE)
  qda_import(ext("interview_01.txt"))
  qda_code_add("Team"); qda_code(1, "Team", segment = 5)
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(q_all = "Team", q_unit = "segment", q_sub = TRUE, q_code = "Treffer")
    first <- shown_messages(function() session$setInputs(q_save = 1))
    expect_match(first, "1 Stelle(n)", fixed = TRUE, all = FALSE)
    steps <- qda_history()$n_undo
    again <- shown_messages(function() session$setInputs(q_save = 2))
    expect_equal(qda_history()$n_undo, steps)
    expect_gt(length(again), 0)
    expect_false(any(grepl("Strg+Z", again, fixed = TRUE)))
  }))
})

test_that("query: a variable whose name holds ' = ' can be used as filter (F-33)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".csv")
  writeLines(c("id,Stress (1 = low / 5 = high),Why?", "1,5,There is far too much work here",
               "2,1,I can plan my own day quite well"), file)
  suppressMessages(qda_import_survey(file, text = "Why?", vars = "Stress (1 = low / 5 = high)", id = "id",
                                     code_questions = TRUE))
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(q_any = "Why?", q_unit = "segment", q_sub = TRUE, q_vars = "Stress (1 = low / 5 = high) = 5")
    hits <- html_of(output$q_result)
    expect_match(hits, "far too much work", fixed = TRUE)
    expect_false(grepl("plan my own day", hits, fixed = TRUE))
    session$setInputs(q_vars = "Stress (1 = low / 5 = high) = 3")   # a value nobody has
    expect_false(grepl("far too much work", html_of(output$q_result), fixed = TRUE))
  }))
})

test_that("query: a code name with a comma is one label in the hits (F-35)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  qda_code_add("Love, care"); qda_code(1, "Love, care", segment = 5)
  expect_equal(qda_query(any = "Love, care")$codes, "Love, care")
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(q_any = "Love, care", q_unit = "segment", q_sub = TRUE)
    expect_match(html_of(output$q_result), '<span class="qchip">Love, care</span>', fixed = TRUE)
  }))
})

test_that("list of codings: the heading counts what the variable filter leaves (F-36)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  old <- options(jellyqda.lang = "en"); on.exit(options(old), add = TRUE)
  qda_import(c(ext("interview_01.txt"), ext("interview_02.md")))
  qda_code_add("Team"); qda_code(1, "Team", segment = 5); qda_code(1, "Team", segment = 7); qda_code(2, "Team", segment = 3)
  qda_source_set_var(2, "role", "nurse")
  filter <- unname(jellyqda:::.var_filter_choices(jellyqda:::.all_source_vars()))
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_source = 1L)
    expect_match(html_of(output$seg_head), "(3)", fixed = TRUE)
    session$setInputs(var_filter = filter)
    expect_match(html_of(output$seg_head), "(1)", fixed = TRUE)
    session$setInputs(sel_code = 1L)
    expect_match(html_of(output$seg_head), "(1)", fixed = TRUE)
  }))
})

test_that("a passage memo is described in the language of the app (F-34)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  old <- options(jellyqda.lang = "en"); on.exit(options(old), add = TRUE)
  qda_import(ext("interview_01.txt"))
  qda_memo_add("note", source = 1, start = 3, end = 9)
  expect_match(qda_history()$undo, "characters 3-9", fixed = TRUE)
})
