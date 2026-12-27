# Engineering audit of 2026-12-26, 12th run (EN-50). The browser side is checked by
# dev/browser-test/typing.js.

test_that("quitting saves what is typed; a text that belongs to nothing is shown first (EN-50)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  stopped <- 0; shown <- character()
  local_mocked_bindings(stopApp = function(...) stopped <<- stopped + 1,
                        showNotification = function(ui, ...) shown <<- c(shown, as.character(ui)), .package = "shiny")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(rescue_texts = list(memo = list(text = "angefangen", title = ""), loose = "in der Leiste"))
    session$setInputs(close_app = 1)
    expect_equal(stopped, 0); expect_match(shown, "in der Leiste", all = FALSE)
    session$setInputs(rescue_texts = list(memo = list(text = "", title = ""), loose = "in der Leiste"))
    session$setInputs(close_app = 2)
    expect_equal(stopped, 1)
  })
  expect_equal(qda_memos()$text_, "angefangen")
})

test_that("quitting works even if the memos cannot be read (EN-50, EN-15)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  stopped <- 0
  local_mocked_bindings(stopApp = function(...) stopped <<- stopped + 1, .package = "shiny")
  # replaced out here: inside testServer() it would stay replaced for all later tests
  locked <- FALSE; read_memos <- qda_memos
  local_mocked_bindings(qda_memos = function(...) if (locked) stop("database is locked") else read_memos(...))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    locked <<- TRUE
    session$setInputs(close_app = 1)
  })
  expect_equal(stopped, 1)
})
