# Text typed in the app and its saved state (F-20, F-21). The drafts themselves live in the
# browser (inst/app/www/js/21-drafts.js); here only what the server sends.

test_that("summary grid: after undo the field shows the saved text (F-21)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_summary_set("A", 1, "alter Stand")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    session$setInputs(sum_text = "neuer Stand", sum_save_btn = 1)
    expect_match(output$sum_detail$html, "neuer Stand", fixed = TRUE)
    session$setInputs(undo_btn = 1)
    expect_match(output$sum_detail$html, "alter Stand", fixed = TRUE)
  })
})

test_that("summary grid: the field says which cell it belongs to, for the drafts (F-20)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    expect_match(output$sum_detail$html, 'data-sumkey="1_1"', fixed = TRUE)
  })
})
