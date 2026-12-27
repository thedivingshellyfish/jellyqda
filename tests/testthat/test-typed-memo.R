# Text typed in the memo field of the coding bar stays until it is used (ST-49, F-25)

test_that("coding bar: the typed memo stays when the bar is drawn again for the same passage (F-25)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_doc = 1L)
    rv$src <- 1L
    passage <- list(start = 10L, end = 40L, text = "...")
    session$setInputs(selection = passage, memo_field = "")
    expect_match(output$actionbar$html, 'id="memo_field"', fixed = TRUE)
    session$setInputs(memo_field = "Gedanke zur Stelle")
    session$setInputs(save_btn = 1)
    expect_match(output$actionbar$html, "Gedanke zur Stelle", fixed = TRUE)
    # saved as a memo: the field is empty again
    session$setInputs(add_memo_only = 1)
    expect_equal(qda_memos()$text_, "Gedanke zur Stelle")
    expect_no_match(output$actionbar$html, "Gedanke zur Stelle", fixed = TRUE)
    # another passage, and the same one after coding: empty
    session$setInputs(selection = list(start = 50L, end = 60L, text = "..."))
    expect_no_match(output$actionbar$html, "Gedanke zur Stelle", fixed = TRUE)
    session$setInputs(memo_field = "zweiter"); session$setInputs(assign_code = 1L)
    expect_equal(qda_codings()$memo, "zweiter")
    output$actionbar
    session$setInputs(selection = NULL); session$setInputs(selection = list(start = 50L, end = 60L, text = "..."))
    expect_no_match(output$actionbar$html, "zweiter", fixed = TRUE)
  })
})
