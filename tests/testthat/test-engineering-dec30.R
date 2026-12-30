# Found by the engineering audit of 0.12.0.9000 (30 December 2026)

test_that("the app says that the original of a survey was not copied (EN-76)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(.copy_file = function(...) FALSE)
  said <- character()
  local_mocked_bindings(showNotification = function(ui, ...) said <<- c(said, as.character(ui)), .package = "shiny")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(survey_file = data.frame(name = "survey_demo.csv", datapath = ext("survey_demo.csv")))
    session$setInputs(survey_id = "respondent", survey_text = "Why did you choose your field of study?", survey_go = 1)
  })
  expect_gt(nrow(qda_sources()), 0)
  expect_length(grep("nicht nach originals/ kopiert", said, fixed = TRUE), 1)
})

test_that("a survey whose original was deleted gets it again with the next import (EN-76)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  original_of <- function(id) jellyqda:::.read_details(
    DBI::dbGetQuery(qda_con(), "SELECT meta_json FROM sources WHERE id = ?", params = list(id))$meta_json)$original
  first <- suppressWarnings(suppressMessages(qda_import_survey(ext("survey_demo.csv"))))
  unlink(file.path(jellyqda:::project_dir(), original_of(first$id[1])))
  again <- suppressWarnings(suppressMessages(qda_import_survey(ext("survey_demo.csv"), id = NA)))
  expect_true(file.exists(file.path(jellyqda:::project_dir(), original_of(again$id[1]))))
})
