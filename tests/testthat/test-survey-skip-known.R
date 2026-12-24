# Skipping people of a newer survey export never leaves out somebody new (EN-32)

write_survey <- function(data) {
  file <- tempfile(fileext = ".csv")
  utils::write.csv(data, file, row.names = FALSE)
  file
}
import <- function(data, ...) suppressMessages(suppressWarnings(qda_import_survey(write_survey(data), text = "Q", ...)))
texts <- function() DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text

test_that("skipping needs an id column (EN-32)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import(data.frame(Q = c("old one", "old two")))
  newest_first <- data.frame(Q = c("new four", "new three", "old two", "old one"))
  expect_error(import(newest_first, skip_known_ids = TRUE), "ID-Spalte")
  expect_length(texts(), 2)
})

test_that("somebody without an id is imported, not skipped (EN-32)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import(data.frame(id = c("a1", "", "a3"), Q = c("one", "no id", "three")), id = "id")
  added <- import(data.frame(id = c("a1", "", "a3"), Q = c("one", "NEW without id", "three")), id = "id", skip_known_ids = TRUE)
  expect_equal(nrow(added), 1L)
  expect_true(any(grepl("NEW without id", texts())))
})

test_that("app: no tick without an id column (EN-32)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  import(data.frame(Q = c("old one", "old two")))
  newer <- write_survey(data.frame(id = 1:3, Q = c("new", "old two", "old one")))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(survey_btn = 1)
    session$setInputs(survey_file = data.frame(name = "newer.csv", size = 1, type = "", datapath = newer))
    session$setInputs(survey_id = "", survey_text = "Q", survey_prefix = "s")
    html <- htmltools::renderTags(output$survey_known)$html
    expect_match(html, "2 von 3")
    expect_no_match(html, "survey_skip_known")
    suppressWarnings(session$setInputs(survey_skip_known = TRUE, survey_go = 1))   # a tick left over from before
    expect_equal(nrow(qda_sources()), 5L)
  })
})
