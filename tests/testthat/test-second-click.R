# Engineering audit of 2026-12-26, 11th run (EN-47, EN-48). EN-49 happens in the
# browser only and is checked by dev/browser-test/typing.js.

server <- jellyqda:::.jellyqda_server
env <- jellyqda:::.jellyqda_env

test_that("the pseudonym dialog opens with the ticks of the active list (EN-47)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  shown <- NULL
  local_mocked_bindings(showModal = function(ui, ...) shown <<- as.character(ui), .package = "shiny")
  ticked <- function(id) grepl(sprintf('<input id="%s"[^>]*checked', id), shown)
  shiny::testServer(server, {
    session$setInputs(pseudo_btn = 1)   # no list yet: the defaults
    expect_true(ticked("pseudo_word")); expect_false(ticked("pseudo_case"))
    session$setInputs(pseudo_text = "anna = [A]", pseudo_word = FALSE, pseudo_case = TRUE, pseudo_ok = 1)
    session$setInputs(pseudo_btn = 2)
    expect_false(ticked("pseudo_word")); expect_true(ticked("pseudo_case"))
    session$setInputs(pseudo_off = 1, pseudo_btn = 3)
    expect_true(ticked("pseudo_word")); expect_false(ticked("pseudo_case"))
  })
})

test_that("a double click on a button that loads the page again saves a new memo once (EN-48)", {
  new_project(); on.exit({ qda_close(); env$rescue_note <- NULL; env$kept_pseudonyms <- NULL }, add = TRUE)
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    for (click in 1:2) {
      session$setInputs(rescue_texts = list(memo = list(text = "angefangen", title = ""), n = click))
      session$setInputs(layout_reset = click)
    }
  })
  expect_equal(qda_memos()$text_, "angefangen")
  expect_no_match(env$rescue_note, "Nicht gespeichert", fixed = TRUE)
})
