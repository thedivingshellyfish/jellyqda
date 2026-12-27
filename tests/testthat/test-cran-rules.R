# What CRAN asked for in December 2026: no default place for files, nothing that
# cannot be suppressed on the console (EN-51 to EN-55)

# A project like that of a user: not directly in R's temporary folder, there the app
# keeps its backups inside the project folder
user_project <- function(...) {
  home <- tempfile("home-"); folder <- file.path(home, "study")
  dir.create(folder, recursive = TRUE)
  qda_open(file.path(folder, "a.jellyqda"), ...)
  home
}
files_in <- function(folder) sort(list.files(folder, recursive = TRUE, include.dirs = TRUE))

test_that("opening a project creates nothing but the project file (EN-52)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  expect_true(is.na(qda_project()$backup_dir))
  expect_equal(files_in(home), c("study", "study/a.jellyqda"))
})

test_that("functions that write files need a path (EN-51)", {
  home <- user_project(auto_snapshot = 2); on.exit(qda_close(), add = TRUE)
  before <- files_in(home)
  expect_error(qda_export("all"), "wohin geschrieben")
  expect_error(qda_export_qdpx(), "wohin geschrieben")
  expect_error(qda_backup(), "wohin geschrieben")
  expect_error(qda_rescue(), "wohin geschrieben")
  # no automatic backup either; jellyqda says so once
  said <- testthat::capture_messages(for (label in c("A", "B", "C", "D")) qda_code_add(label))
  expect_length(grep("backup_dir", said), 1)
  expect_equal(files_in(home), before)
})

test_that("backup_dir of qda_open() is used for all backups, also after a rescue (EN-51)", {
  backups <- tempfile("backups-")
  home <- user_project(auto_snapshot = 2, backup_dir = backups); on.exit(qda_close(), add = TRUE)
  for (label in c("A", "B", "C")) qda_code_add(label)
  expect_gte(length(list.files(backups, "[.]zip$")), 1)
  expect_equal(normalizePath(dirname(qda_backup(quiet = TRUE))), normalizePath(backups))
  suppressMessages(qda_rescue(file.path(home, "new")))
  expect_equal(normalizePath(qda_project()$backup_dir), normalizePath(backups))
  expect_false("jellyqda-backups" %in% list.files(home))
})

test_that("a merge asks for the folder of its backup before it changes anything (EN-51)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  other <- file.path(tempfile("other-"), "b.jellyqda")
  qda_open(other); qda_code_add("New"); qda_close()
  qda_open(file.path(home, "study", "a.jellyqda"))
  expect_error(qda_merge(other), "wohin geschrieben")
  expect_equal(nrow(qda_codes()), 0L)
  expect_equal(sum(qda_merge(other, dry_run = TRUE)$added), 1L)
  backups <- tempfile("backups-")
  expect_equal(sum(qda_merge(other, backup_dir = backups)$added), 1L)
  expect_length(list.files(backups, "_before-merge[.]zip$"), 1)
})

test_that("the app keeps its automatic backups, with a project opened without a folder (EN-51)", {
  home <- user_project(auto_snapshot = 2); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(runApp = function(...) for (label in c("A", "B", "C")) qda_code_add(label), .package = "shiny")
  suppressMessages(qda_app(open = FALSE))
  expect_gte(length(list.files(file.path(home, "jellyqda-backups"), "[.]zip$")), 1)
  expect_null(.backup_folder())   # after the app: scripts are asked again
})

test_that("the app looks for its backup folder only when a backup is due (EN-52)", {
  home <- user_project(auto_snapshot = 100); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(runApp = function(...) qda_code_add("A"), .package = "shiny")
  suppressMessages(qda_app(open = FALSE))
  expect_false("jellyqda-backups" %in% list.files(home))   # looking creates it
})

test_that("saving in the app does not bring a deleted project folder back (EN-51)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  before <- files_in(home)
  # only said to be gone: Windows does not delete a file that is open
  local_mocked_bindings(.project_gone = function() TRUE)
  for (save in list(function() qda_backup(.app_backup_dir()), function() qda_export_qdpx(.app_qdpx_file()),
                    function() qda_export("all", .export_dir()))) {
    expect_error(save(), class = "jellyqda_project_gone")
  }
  expect_equal(files_in(home), before)   # no folder for exports or backups
})

test_that("texts of jellyqda show calls that work (T-161)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  overview <- readLines(qda_export("report", file.path(home, "exports"), report_documents = FALSE)$file, encoding = "UTF-8")
  expect_match(paste(overview, collapse = " "), 'qda_export("report", "exports")', fixed = TRUE)
  said <- with_mocked_bindings(tryCatch(qda_code_add("B"), error = conditionMessage),
                               .project_gone = function() TRUE)
  call <- regmatches(said, regexpr('qda_rescue\\([^)]*\\)', said))
  old_folder <- setwd(home); on.exit(setwd(old_folder), add = TRUE)
  rescued <- suppressMessages(eval(parse(text = call)))   # what the message says
  expect_true(file.exists(rescued))
})

test_that("the statistics of the RStudio menu can be suppressed (EN-53)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  expect_silent(suppressMessages(stats <- jellyqda:::qda_addin_stats()))
  expect_named(stats, c("overall", "per_code", "per_source"))
  expect_message(jellyqda:::qda_addin_stats(), "n_codings")
})

test_that("a merge stops if the folder for its backup cannot be written to (EN-58)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  other <- file.path(tempfile("other-"), "b.jellyqda")
  qda_open(other); qda_code_add("New"); qda_close()
  qda_open(file.path(home, "study", "a.jellyqda"))
  lock <- file.path(home, "lock"); file.create(lock)   # a file: no folder can be made there
  before <- files_in(home)
  expect_error(qda_merge(other, backup_dir = lock), "nicht beschreibbar")
  expect_equal(nrow(qda_codes()), 0L)
  expect_equal(files_in(home), before)
})

test_that("the backup entry of the RStudio menu asks for a folder (EN-59)", {
  skip_if_not_installed("rstudioapi")
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  before <- files_in(home)
  chosen <- NULL
  local_mocked_bindings(isAvailable = function(...) TRUE, selectDirectory = function(...) chosen, .package = "rstudioapi")
  expect_message(expect_null(jellyqda:::qda_addin_backup()), "no folder chosen")
  expect_equal(files_in(home), before)
  chosen <- file.path(home, "mine")
  zip_file <- suppressMessages(jellyqda:::qda_addin_backup())
  expect_equal(basename(dirname(zip_file)), "mine")
  local_mocked_bindings(isAvailable = function(...) FALSE, .package = "rstudioapi")
  expect_message(expect_null(jellyqda:::qda_addin_backup()), "no folder chosen")
})

test_that("an automatic backup that has no folder to write to says so once (OF-13)", {
  home <- user_project(); on.exit(qda_close(), add = TRUE)
  lock <- file.path(home, "lock"); file.create(lock)
  qda_close()
  # opening is an event, too: the backup is due at once
  expect_warning(qda_open(file.path(home, "study", "a.jellyqda"), auto_snapshot = 1, backup_dir = lock), "schreibgesch\u00fctzt")
  expect_no_warning(qda_code_add("A"))
  expect_equal(nrow(qda_codes()), 1L)
})
