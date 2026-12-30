# Found by the engineering audit of 0.12.0 (29 December 2026)

test_that("a blind copy is not damaged by the journal of an older one (EN-67)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt"))); qda_code_add("old")
  copy <- file.path(tempfile(), "copy.jellyqda"); suppressMessages(qda_intercoder_copy(copy))
  # what a crash leaves: the file and its journal in the middle of a change
  crashed <- tempfile(); dir.create(crashed)
  con <- DBI::dbConnect(RSQLite::SQLite(), copy)
  DBI::dbExecute(con, "PRAGMA cache_size = 1"); DBI::dbExecute(con, "BEGIN IMMEDIATE")
  DBI::dbExecute(con, "UPDATE sources SET frozen_text = frozen_text || hex(randomblob(200000))")
  DBI::dbExecute(con, "UPDATE codes SET label = 'half'"); DBI::dbExecute(con, "UPDATE events SET details = details || ' '")
  files <- paste0(copy, c("", "-journal")); file.copy(files, crashed)
  DBI::dbExecute(con, "ROLLBACK"); DBI::dbDisconnect(con)
  file.copy(file.path(crashed, basename(files)), files, overwrite = TRUE)
  expect_gt(file.size(files[2]), 1000)

  for (k in 1:20) qda_code_add(paste("new", k))
  suppressMessages(qda_intercoder_copy(copy, overwrite = TRUE))
  con <- DBI::dbConnect(RSQLite::SQLite(), copy); on.exit(DBI::dbDisconnect(con), add = TRUE)
  expect_equal(DBI::dbGetQuery(con, "PRAGMA integrity_check")[[1]], "ok")
  expect_equal(DBI::dbGetQuery(con, "SELECT count(*) AS n FROM codes")$n, 21)
})

test_that("a number given as text counts as that number (EN-69)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt")))
  expect_equal(qda_words(min_chars = "10"), qda_words(min_chars = 10))
  expect_equal(qda_words(n = "3"), qda_words(n = 3))
  expect_equal(qda_kwic("the", width = "9"), qda_kwic("the", width = 9))
})

test_that("the blind copy holds no summaries of the first coder (EN-72)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt"))); qda_code_add("A")
  qda_summary_set("A", 1, "what coder A thinks")
  copy <- file.path(tempfile(), "copy.jellyqda"); suppressMessages(qda_intercoder_copy(copy))
  con <- DBI::dbConnect(RSQLite::SQLite(), copy); on.exit(DBI::dbDisconnect(con), add = TRUE)
  expect_equal(DBI::dbGetQuery(con, "SELECT count(*) AS n FROM summaries")$n, 0)
})

test_that("the app says that an original was not copied, and nothing else (EN-72)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(.copy_file = function(...) FALSE)
  said <- character()
  local_mocked_bindings(showNotification = function(ui, ...) said <<- c(said, as.character(ui)), .package = "shiny")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(import_files = data.frame(name = "a.txt", datapath = ext("interview_01.txt")), import_btn = 1)
  })
  expect_length(said, 1)
  expect_match(said, "nicht nach originals/ kopiert")
})

test_that("an unfinished copy of the project is removed (EN-72)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(); local_mocked_bindings(dbExecute = function(...) {
    writeLines("half", file); stop("database or disk is full")
  }, .package = "DBI")
  expect_error(.vacuum_into(NULL, file), "Kein Platz mehr")
  expect_false(file.exists(file))
})
