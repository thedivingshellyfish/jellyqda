# Found by the stress test of 0.12.0 (29 December 2026)

details_of <- function(id) jellyqda:::.read_details(
  DBI::dbGetQuery(qda_con(), "SELECT meta_json FROM sources WHERE id = ?", params = list(id))$meta_json)

test_that("a survey whose original cannot be copied says so and names no original (ST-104)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  writeLines("a file, not a folder", file.path(jellyqda:::project_dir(), "originals"))
  expect_warning(suppressMessages(qda_import_survey(ext("survey_demo.csv"))), class = "jellyqda_no_original")
  expect_gt(nrow(qda_sources()), 0)
  expect_length(details_of(1)$original, 0)
})

test_that("every original a survey document names is there (ST-104)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- ext("survey_demo.csv")
  original_exists <- function(id) file.exists(file.path(jellyqda:::project_dir(), details_of(id)$original))
  # with a key list first: nothing is copied; then without one
  suppressWarnings(suppressMessages(qda_import_survey(file, pseudonyms = c(DEMO = "[Person]"))))
  expect_length(details_of(1)$original, 0)
  plain <- suppressWarnings(suppressMessages(qda_import_survey(file)))
  expect_true(original_exists(plain$id[1]))
  # once more with row numbers for ids: the same original, no second name for it
  again <- suppressWarnings(suppressMessages(qda_import_survey(file, id = NA)))
  expect_identical(details_of(again$id[1])$original, details_of(plain$id[1])$original)
  expect_length(list.files(file.path(jellyqda:::project_dir(), "originals")), 1)
})

test_that("numbers given as text count as numbers (ST-105)", {
  folder <- tempfile("backups")
  qda_open(file.path(tempfile(), "x.jellyqda"), auto_snapshot = "3", backup_dir = folder)
  on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt")))
  for (k in 1:12) { qda_code_add(paste("Code", k)); qda_code(1, k, segment = 1) }
  expect_gt(length(list.files(folder)), 0)
  svg <- as.character
  expect_identical(svg(qda_plot_cooccurrence(max_codes = "9")), svg(qda_plot_cooccurrence(max_codes = 9)))
  expect_identical(svg(qda_plot_portrait(width = "760")), svg(qda_plot_portrait(width = 760)))
  expect_identical(svg(qda_plot_network(size = "560")), svg(qda_plot_network(size = 560)))
})
