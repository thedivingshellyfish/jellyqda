# Backups, names with special characters, relative paths, rescuing with originals
# (ST-37 to ST-42, EN-6 to EN-8, EN-29 to EN-31) and newer survey exports (F-18)

test_that("the newest backup is never the one the rotation deletes (ST-37, EN-29, F-19)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  for (keep in c(1, 3)) {
    files <- vapply(1:8, function(i) {
      file <- qda_backup(default_backup_dir(), keep = keep, quiet = TRUE)
      expect_true(file.exists(file))
      basename(file)
    }, character(1))
    expect_false(is.unsorted(files, strictly = TRUE))              # each one later than the one before
    left <- list.files(default_backup_dir(), pattern = "[0-9]\\.zip$")
    expect_equal(left, utils::tail(files, keep))
  }
})

test_that("backups rotate whatever characters the project name holds (EN-30)", {
  for (name in c("Studie (2026)", "a+b", "x[1]", "a{b", "100% $^.x", "Gr\u00f6\u00dfe")) {
    dir <- tempfile(); suppressMessages(qda_open(file.path(dir, paste0(name, ".jellyqda"))))
    for (i in 1:4) last <- qda_backup(default_backup_dir(), keep = 2, quiet = TRUE)
    backups <- list.files(default_backup_dir(), pattern = "zip$")
    expect_length(backups, 2); expect_true(basename(last) %in% backups)
    qda_close()
  }
})

test_that("a new project says which characters of its name can be a problem", {
  create <- function(name) { qda_open(file.path(tempfile(), paste0(name, ".jellyqda"))); qda_close() }
  expect_message(create("Studie #1 (neu)"), "Sonderzeichen: # ( )", fixed = TRUE)
  expect_no_message(create("Studie_1-b \u00c4rzte 2.0"), message = "Sonderzeichen")
})

test_that("relative paths lead to where the user is (ST-38, ST-39, ST-40, EN-31)", {
  home <- tempfile(); dir.create(home); old <- setwd(home)
  on.exit({ if (qda_is_open()) qda_close(); setwd(old) }, add = TRUE)
  qda_open("study"); qda_code_add("A")
  qda_import(ext("interview_01.txt"))
  expect_equal(basename(qda_export_qdpx("out/x.qdpx")), "x.qdpx")
  expect_true(file.exists(file.path(home, "out", "x.qdpx")))
  zip_file <- qda_backup("backups", quiet = TRUE)
  expect_true(file.exists(file.path(home, "backups", basename(zip_file))))
  elsewhere <- tempfile(); dir.create(elsewhere); setwd(elsewhere)
  expect_equal(nrow(qda_code_add("B")), 1L)                        # not "the project file is gone"
  expect_true(file.exists(zip_file))
})

test_that("keep is checked before anything is written (ST-41)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  before <- list.files(default_backup_dir())
  for (keep in list(0, -1, NA, "x", c(1, 2), NULL)) expect_error(qda_backup(default_backup_dir(), keep = keep, quiet = TRUE), "keep")
  expect_equal(list.files(default_backup_dir()), before)
})

test_that("old leftovers of an interrupted backup go, young and foreign ones stay (ST-42)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  done <- qda_backup(default_backup_dir(), quiet = TRUE)
  leftover <- function(name, days) {
    folder <- file.path(dirname(done), name); dir.create(folder)
    if (!Sys.setFileTime(folder, Sys.time() - days * 86400)) skip("the age of a folder cannot be set here")
    folder
  }
  stem <- sub("_[0-9]{8}-[0-9]{6}\\.zip$", "", basename(done))
  old <- leftover(paste0(stem, "_20260101-000000.zip.part"), 2)
  old_merge <- leftover(paste0(stem, "_20260101-000001_before-merge.zip.part"), 2)
  young <- leftover(paste0(stem, "_20260101-000002.zip.part"), 0)
  foreign <- leftover("other_20260101-000000.zip.part", 2)
  qda_backup(default_backup_dir(), quiet = TRUE)
  expect_equal(dir.exists(c(old, old_merge, young, foreign)), c(FALSE, FALSE, TRUE, TRUE))
})

test_that("a rescued project takes its originals along or names what is missing (EN-6)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  new <- suppressMessages(expect_no_warning(qda_rescue(tempfile("rescued"))))
  expect_true(file.exists(file.path(dirname(new), "originals", "interview_01.txt")))
  expect_true("originals/interview_01.txt" %in% zip::zip_list(qda_backup(default_backup_dir(), quiet = TRUE))$filename)
  unlink(file.path(project_dir(), "originals"), recursive = TRUE); unlink(new)
  skip_on_os("windows")                                            # an open file cannot be deleted there
  target <- file.path(tempfile(), "again")
  expect_warning(suppressMessages(qda_rescue(target)), "interview_01.txt")
  expect_equal(nrow(qda_sources()), 1L)
})

test_that("adopting a coding says that the comment stays with the other coder (EN-7)", {
  files <- ic_setup(); on.exit(qda_close(), add = TRUE)
  qda_close(); qda_open(files$pb); range <- seg_range(4)
  qda_code(1, "Team", start = range[1], end = range[2], memo = "my doubts"); qda_close(); qda_open(files$pa)
  expect_message(qda_intercoder_adopt(files$pb, 1, range[1], range[2], "Team"), "1 der .* einen Kommentar")
  expect_equal(nrow(qda_codings()), 1L)
})

test_that("a pseudonymised PDF without text is not said to be in originals/ (EN-8)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(.read_pdf_file = function(...) list(text = "x", warn = TRUE, encoding = "UTF-8", pages = 1L))
  pdf <- tempfile(fileext = ".pdf"); writeLines("a", pdf)
  expect_warning(suppressMessages(qda_import(pdf, pseudonyms = c(Mia = "[P]"))), "not copied to originals")
  pdf <- tempfile(fileext = ".pdf"); writeLines("b", pdf)
  expect_warning(qda_import(pdf), "Original kept in originals")
})

survey_csv <- function(ids, question = "What helps?", answers = paste("Answer", ids)) {
  file <- tempfile(fileext = ".csv")
  utils::write.csv(stats::setNames(data.frame(ids, answers), c("id", question)), file, row.names = FALSE)
  file
}

test_that("a newer export of a survey: warned, or only the new people (F-18)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import <- function(file, ...) suppressMessages(qda_import_survey(file, text = names(utils::read.csv(file, check.names = FALSE))[2], ...))
  expect_no_warning(import(survey_csv(1:3), id = "id"))
  newer <- survey_csv(1:5)
  added <- expect_no_warning(import(newer, id = "id", skip_known_ids = TRUE))
  expect_equal(nrow(added), 2L)
  expect_equal(attr(added, "skipped"), 3L)
  # a third file, not skipped: everybody is added, and a warning says so
  expect_warning(added <- import(survey_csv(1:6), id = "id"), "5 Person")
  expect_equal(nrow(added), 6L)
})

test_that("row numbers count only with the same question (F-18)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import <- function(file, question) suppressMessages(qda_import_survey(file, text = question, id = NA))
  import(survey_csv(1:3), "What helps?")
  expect_no_warning(import(survey_csv(1:3, question = "What is missing?"), "What is missing?"))
  expect_warning(import(survey_csv(1:4), "What helps?"), "3 Person")
})

test_that("people are recognised if one of the imports replaced names (F-18)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  key <- c(Mia = "[P1]")
  suppressMessages(qda_import_survey(survey_csv(c("Mia", "Ole")), text = "What helps?", id = "id", pseudonyms = key))
  added <- suppressMessages(qda_import_survey(survey_csv(c("Mia", "Ole", "Kim")), text = "What helps?", id = "id",
                                              pseudonyms = key, skip_known_ids = TRUE))
  expect_equal(nrow(added), 1L)
})

test_that("app: the survey dialog says so before the import (F-18)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import_survey(survey_csv(1:3), text = "What helps?", id = "id"))
  newer <- survey_csv(1:5)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(survey_btn = 1)
    session$setInputs(survey_file = data.frame(name = "newer.csv", size = 1, type = "", datapath = newer))
    session$setInputs(survey_id = "id", survey_text = "What helps?", survey_prefix = "s")
    expect_match(htmltools::renderTags(output$survey_known)$html, "3 von 5 Personen")
    session$setInputs(survey_skip_known = TRUE, survey_go = 1)
    expect_equal(nrow(qda_sources()), 5L)
  })
})

test_that("a list of objects instead of details counts as damaged (ST-36)", {
  expect_null(.read_details('[{"a":1}]'))
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = '[{\"a\":1}]'")
  expect_error(qda_source_set_var(1, "age", "40"), "besch\u00e4digt")
})

test_that("a path is checked before anything is written or closed (ST-47)", {
  project <- new_project(); on.exit(qda_close(), add = TRUE)
  folder <- tempfile(); dir.create(folder)
  old_folder <- setwd(folder); on.exit(setwd(old_folder), add = TRUE)
  for (path in list(NA, NA_character_, "", " ", character(0), c("a", "b"), 5)) {
    expect_error(qda_export_qdpx(path), "single file path")
    expect_error(qda_backup(path, quiet = TRUE), "single file path")
    expect_error(qda_open(path), "single file path")
  }
  expect_error(qda_open(NULL), "single file path")
  expect_length(list.files(folder, all.files = TRUE, no.. = TRUE), 0)
  expect_identical(basename(qda_project()$project), basename(project))   # still open
})

test_that("blind copy, merge and export check their path (ST-52)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  folder <- tempfile(); dir.create(folder)
  old_folder <- setwd(folder); on.exit(setwd(old_folder), add = TRUE)
  for (path in list(NA, NA_character_, "", character(0), c("a", "b"), 5)) {
    expect_error(qda_intercoder_copy(path), "single file path")
    expect_error(qda_merge(path), "`other` must be a single file path")
    expect_error(qda_export("codebook", path = path), "single file path")
  }
  expect_length(list.files(folder, all.files = TRUE, no.. = TRUE), 0)
})
