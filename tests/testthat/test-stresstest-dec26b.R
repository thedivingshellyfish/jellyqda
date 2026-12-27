# Finding of the stress test of 2026-12-26, 10th run (ST-76). In a real browser it
# is checked by dev/browser-test/typing.js.

server <- jellyqda:::.jellyqda_server
env <- jellyqda:::.jellyqda_env
language <- jellyqda:::.jq_i18n
forget_kept <- function() { env$rescue_note <- NULL; env$kept_pseudonyms <- NULL }

test_that("what is typed right after Ctrl+S in a new memo goes into this memo, not into another (ST-76)", {
  skip_on_cran()   # slow
  old_lang <- language$lang
  new_project(); on.exit({ qda_close(); forget_kept(); language$lang <- old_lang }, add = TRUE)
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = TRUE))
    session$setInputs(rescue_texts = list(memo = list(text = "eins zwei", title = "")))
    session$setInputs(switch_lang = "en")
  })
  expect_equal(qda_memos()$text_, "eins zwei")
  # a form that was cancelled since then does not change the saved memo
  forget_kept()
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "drei", title = "", keep = TRUE))
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_cancel = 1)
    session$setInputs(rescue_texts = list(memo = list(text = "verworfen", title = "")))
    session$setInputs(layout_reset = 1)
  })
  expect_setequal(qda_memos()$text_, c("eins zwei", "drei"))
})

test_that("a new memo saved with the button is not reported as not saved (ST-78)", {
  new_project(); on.exit({ qda_close(); forget_kept() }, add = TRUE)
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = FALSE))
    session$setInputs(rescue_texts = list(memo = list(text = "eins", title = "")))
    session$setInputs(layout_reset = 1)
  })
  expect_equal(qda_memos()$text_, "eins")
  expect_no_match(env$rescue_note, "Nicht gespeichert", fixed = TRUE)
})

test_that("the red X right after Ctrl+S in a new memo goes on with this memo (ST-76)", {
  new_project(); on.exit({ qda_close(); forget_kept() }, add = TRUE)
  stopped <- 0
  local_mocked_bindings(stopApp = function(...) stopped <<- stopped + 1, .package = "shiny")
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(memo_new_save = list(text = "eins", title = "", keep = TRUE))
    session$setInputs(rescue_texts = list(memo = list(text = "eins zwei", title = "")))
    session$setInputs(close_app = 1)
  })
  expect_equal(stopped, 1)   # at once, there is nothing left to show
  expect_equal(qda_memos()$text_, "eins zwei")
})
