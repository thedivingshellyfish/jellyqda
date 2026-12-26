# Failed backups, files that cannot be written, damaged details, surveys
# imported twice (findings of 23 December 2026)

test_that("a failed backup leaves no broken file and deletes no good one (EN-20)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  good <- basename(qda_backup(keep = 1, quiet = TRUE))
  Sys.sleep(1.1)
  # stands for a full disk: half a file, then an error
  local_mocked_bindings(zip = function(zipfile, ...) { writeLines("half", zipfile); stop("disk full") },
                        .package = "zip")
  expect_error(qda_backup(keep = 1, quiet = TRUE), "disk full")
  expect_equal(list.files(default_backup_dir(), pattern = sub("_.*", "", good)), good)
})

test_that("a failed automatic backup is said once, and the change is saved (EN-20)", {
  new_project(auto_snapshot = 1); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(zip = function(zipfile, ...) stop("disk full"), .package = "zip")
  .jellyqda_env$backup_problem <- NULL
  expect_warning(qda_code_add("A"), "automatische Backup ist fehlgeschlagen: disk full")
  expect_no_warning(qda_code_add("B"))
  expect_equal(qda_codes()$label, c("A", "B"))
  shiny::testServer(.jellyqda_server, {
    session$elapse(2100)
    expect_true(backup_problem_shown())
  })
})

test_that("a merge that changes nothing keeps no backup (EN-22)", {
  other <- new_project(); qda_code_add("New"); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  backups <- function() list.files(default_backup_dir(), pattern = "_before-merge\\.zip$")
  before <- backups()
  qda_merge(other)
  expect_length(setdiff(backups(), before), 1)
  expect_equal(sum(qda_events()$action == "backup"), 1)
  qda_merge(other); qda_merge(other, backup = FALSE)
  expect_length(setdiff(backups(), before), 1)
  expect_equal(sum(qda_events()$action == "backup"), 1)   # no entry for a file that is gone
})

test_that("a project of an older version that cannot be written says so (EN-21, ST-29)", {
  p <- new_project(); qda_close()
  con <- DBI::dbConnect(RSQLite::SQLite(), p); DBI::dbExecute(con, "DROP TABLE summaries"); DBI::dbDisconnect(con)
  # mocked, because root (as in containers) may write everywhere
  local_mocked_bindings(create_schema = function(con) stop("attempt to write a readonly database"))
  expect_error(qda_open(p), "schreibgesch\u00fctzt")
  expect_false(qda_is_open())
  local_mocked_bindings(create_schema = function(con) stop("database is locked"))
  expect_error(qda_open(p), "Ein anderes Programm")
  local_mocked_bindings(create_schema = function(con) stop("something else"))
  expect_error(qda_open(p), "something else")
})

test_that("a survey imported again with a key list does not add everybody twice (ST-28)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".csv"); writeLines(c("Name,Nr,Meinung", "Mia Berg,7,Mia mag Tom"), file)
  key <- c("Mia Berg" = "P1", Mia = "M")
  expect_no_warning(qda_import_survey(file, text = "Meinung", id = "Name"))
  expect_warning(suppressMessages(qda_import_survey(file, text = "Meinung", id = "Name", pseudonyms = key)),
                 "in ein neues Projekt")
  expect_equal(nrow(qda_sources()), 1L)
  # another id column: not recognisable, but not silent either
  expect_warning(again <- qda_import_survey(file, text = "Meinung", id = "Nr"), "1 neue Dokument")
  expect_equal(attr(again, "again"), 1L)
})

test_that("damaged details of one document or case do not block the project (EN-5, ST-31)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  files <- file.path(tempfile(), c("a.txt", "b.txt", "c.txt")); dir.create(dirname(files[1]))
  for (file in files) writeLines(basename(file), file)
  suppressMessages(qda_import(files[1:2])); qda_case_add("Case", sources = 1); qda_source_set_var(2, "x", "1")
  DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = '{broken' WHERE id = 1")
  DBI::dbExecute(qda_con(), "UPDATE cases SET meta_json = '[1]'")
  expect_equal(is.na(unname(qda_sources()$imported_at)), c(TRUE, FALSE))
  expect_equal(qda_source_vars(1), character()); expect_equal(qda_source_vars(2), c(x = "1"))
  suppressMessages(qda_import(files[3])); expect_equal(nrow(qda_sources()), 3L)
  report <- suppressWarnings(qda_export("report", .export_dir()))
  expect_true(all(file.exists(report$file)))
  # nothing may write over what is left
  expect_error(qda_source_set_var(1, "x", "1"), "'a.txt' sind besch")
  expect_error(qda_source_del_var(1, "x"), "besch")
  expect_error(qda_case_set_var("Case", "x", "1"), "'Case' sind besch")
  expect_equal(.merge_fill_vars("{broken", c(x = "1")), list(json = "{broken", added = 0L, conflicts = 1L))
  qda_close()
  expect_warning(qda_open(p), "Angaben besch.*a.txt, Case")
})

test_that("text in a project file is never opened as a file or web address", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(); writeLines('{"variables": {"secret": "from another file"}}', file)
  expect_error(.from_json(file)); expect_null(.read_details(file))
  # the only fromJSON() left reads a value of the app itself
  skip_if_not(dir.exists(test_path("../../R")))
  code <- unlist(lapply(list.files(test_path("../../R"), full.names = TRUE), readLines))
  expect_length(grep("^[^#]*fromJSON\\(", code), 1)
})

test_that("two merges within one second keep both ways back (ST-32)", {
  first <- new_project(); qda_code_add("One"); qda_close()
  second <- new_project(); qda_code_add("Two"); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  zips <- function() list.files(default_backup_dir(), pattern = "_before-merge\\.zip$", full.names = TRUE)
  before <- zips()
  # the clock stands still: always the same second
  now <- Sys.time(); local_mocked_bindings(Sys.time = function() now, .package = "base")
  qda_merge(first); qda_merge(second); qda_merge(second)
  added <- sort(setdiff(zips(), before)); expect_length(added, 2)
  codes_in <- function(zip_file) {
    dir <- tempfile(); utils::unzip(zip_file, exdir = dir)
    con <- DBI::dbConnect(RSQLite::SQLite(), list.files(dir, "jellyqda$", full.names = TRUE)); on.exit(DBI::dbDisconnect(con))
    DBI::dbGetQuery(con, "SELECT label FROM codes")$label
  }
  expect_equal(lapply(added, codes_in), list(character(), "One"))
})

test_that("a backup is complete although another program is writing (ST-33)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  for (i in 1:200) qda_memo_add(strrep("x", 500), kind = "project")
  other <- DBI::dbConnect(RSQLite::SQLite(), p); on.exit(DBI::dbDisconnect(other), add = TRUE, after = FALSE)
  zip_now <- zip::zip
  local_mocked_bindings(zip = function(...) {   # the other program starts right before the zip
    DBI::dbExecute(other, "PRAGMA cache_size = 1"); DBI::dbExecute(other, "BEGIN IMMEDIATE")
    DBI::dbExecute(other, "UPDATE memos SET text_ = replace(text_, 'x', 'y')")
    zip_now(...)
    DBI::dbExecute(other, "ROLLBACK")
  }, .package = "zip")
  dir <- tempfile(); utils::unzip(qda_backup(quiet = TRUE), exdir = dir)
  con <- DBI::dbConnect(RSQLite::SQLite(), file.path(dir, basename(p))); on.exit(DBI::dbDisconnect(con), add = TRUE)
  expect_equal(DBI::dbGetQuery(con, "PRAGMA integrity_check")[[1]], "ok")
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM memos WHERE text_ LIKE '%y%'")$n, 0L)
  expect_length(list.files(default_backup_dir(), pattern = "part$"), 0)
})

test_that("a merge stopped by an error leaves no backup and no change (ST-34)", {
  other <- new_project(); qda_code_add("New"); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  before <- list.files(default_backup_dir())
  local_mocked_bindings(.match_sources = function(...) stop("stopped"))
  expect_error(qda_merge(other), "stopped")
  expect_equal(list.files(default_backup_dir()), before)
  expect_equal(nrow(qda_codes()), 0L)
  expect_false(isTRUE(.jellyqda_env$in_step))
})

test_that("a failed automatic backup is tried again as late as usual (EN-27)", {
  new_project(auto_snapshot = 3); on.exit(qda_close(), add = TRUE)
  tries <- 0
  local_mocked_bindings(zip = function(...) { tries <<- tries + 1; stop("disk full") }, .package = "zip")
  suppressWarnings(for (label in LETTERS[1:9]) qda_code_add(label))
  expect_equal(tries, 3)
})

test_that("backup and export say in plain words that another program is writing (ST-35)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  other <- DBI::dbConnect(RSQLite::SQLite(), p); on.exit(DBI::dbDisconnect(other), add = TRUE, after = FALSE)
  DBI::dbExecute(qda_con(), "PRAGMA busy_timeout = 100"); DBI::dbExecute(other, "BEGIN IMMEDIATE")
  expect_error(qda_backup(quiet = TRUE), "Ein anderes Programm schreibt gerade")
  expect_error(suppressMessages(qda_export("codebook", .export_dir())), "Ein anderes Programm schreibt gerade")
  DBI::dbExecute(other, "ROLLBACK")
})

test_that("details with unexpected contents count as damaged (ST-36, EN-28)", {
  for (json in c('{"imported_at":5}', '{"imported_at":["a","b"]}', '{"variables":"text"}', '{"respondent":{"a":1}}')) {
    expect_null(.read_details(json))
  }
  # what jellyqda itself writes is not
  expect_type(.read_details('{"original":{},"variables":{},"imported_at":"2026-01-01T00:00:00Z"}'), "list")
  expect_type(.read_details('{"variables":[]}'), "list"); expect_type(.read_details(NA), "list")
})
