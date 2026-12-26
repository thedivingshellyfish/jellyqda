# Findings of the engineering audit and the stress test of December 2026

two_projects <- function(ours, theirs) {
  dir <- tempfile("two-"); file <- tempfile(fileext = ".txt"); writeLines(c("hello world", "", "second part"), file)
  other <- file.path(dir, "other.jellyqda")
  qda_open(other); suppressMessages(qda_import(file)); theirs(); qda_close()
  qda_open(file.path(dir, "ours.jellyqda")); suppressMessages(qda_import(file)); ours()
  other
}

test_that("a coding longer than an Excel cell does not stop the export (EN-15)", {
  skip_if_not_installed("readxl"); skip_if_not_installed("writexl")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines(strrep("a", 40000), file)
  qda_import(file); qda_code_add("Theme"); qda_code(1, "Theme", segment = 1)
  written <- qda_export("segments", .export_dir())$file
  csv <- readr::read_csv(written[grepl("csv$", written)], show_col_types = FALSE)
  xlsx <- readxl::read_excel(written[grepl("xlsx$", written)])
  expect_equal(nchar(csv$text), 40000)
  expect_equal(nchar(xlsx$text), 32767)
  expect_match(xlsx$text, " [...]", fixed = TRUE)
  table <- data.frame(n = 1:2, text = c(NA, "short"))
  expect_identical(.fit_excel_cells(table), table)
})

test_that("the backup before a merge is never deleted by the rotation (EN-3)", {
  other <- two_projects(function() NULL, function() qda_code_add("New")); on.exit(qda_close(), add = TRUE)
  qda_merge(other, backup_dir = default_backup_dir())
  before_merge <- function() list.files(default_backup_dir(), pattern = "_before-merge\\.zip$", full.names = TRUE)
  expect_length(before_merge(), 1)
  expect_true("ours.jellyqda" %in% zip::zip_list(before_merge())$filename)
  qda_backup(default_backup_dir(), keep = 1, quiet = TRUE); Sys.sleep(1.1); qda_backup(default_backup_dir(), keep = 1, quiet = TRUE)
  expect_length(before_merge(), 1)
  expect_length(list.files(default_backup_dir(), pattern = "ours.*\\.zip$"), 2)
})

test_that("a merge names codes and cases that are described differently (EN-4)", {
  guide <- function(rule, case) function() {
    qda_code_add("Same"); qda_code_guide("Same", rule = "both")
    qda_code_add("Other"); qda_code_guide("Other", rule = rule)
    qda_case_add("P", description = case)
    qda_case_add("Q", description = if (case == "ours") "" else case)
  }
  other <- two_projects(guide("only facts", "ours"), guide("only feelings", "theirs")); on.exit(qda_close(), add = TRUE)
  result <- qda_merge(other, backup_dir = default_backup_dir())
  expect_equal(result$conflicts[result$what == "codes"], 1L)
  expect_equal(result$conflicts[result$what == "cases"], 1L)
  expect_equal(attr(result, "different_codes"), "Other")
  expect_equal(qda_codes()$coding_rule, c("both", "only facts"))
  expect_equal(DBI::dbGetQuery(qda_con(), "SELECT description FROM cases ORDER BY name")$description, c("ours", "theirs"))
})

test_that("a project that cannot be written gives a clear message and is not left half open (ST-25)", {
  p <- new_project()
  # stands for a write-protected file: root (in containers) may write everything
  DBI::dbExecute(qda_con(), "CREATE TRIGGER protected BEFORE INSERT ON events
                             BEGIN SELECT RAISE(ABORT, 'attempt to write a readonly database'); END")
  qda_close()
  expect_error(qda_open(p), "schreibgesch\u00fctzt")
  expect_false(qda_is_open())
})

test_that("a missing replacement (NA) stops before anything is imported (ST-26)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- file.path(tempfile("na-"), "Anna.txt"); dir.create(dirname(file)); writeLines("Hallo", file)
  expect_error(qda_import(file, pseudonyms = c(Anna = NA)), "Anna")
  expect_equal(nrow(qda_sources()), 0)
})

test_that("importing again with a key list says that no name was replaced (ST-27)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  survey <- tempfile(fileext = ".csv"); writeLines(c("id,answer", "1,Mia likes Tom", "2,"), survey)
  expect_message(qda_import_survey(survey, text = "answer", id = "id"), "1 Zeile")
  suppressMessages(expect_warning(
    qda_import_survey(survey, text = "answer", id = "id", pseudonyms = c(Mia = "[P]")), "neues Projekt"))
  file <- tempfile(fileext = ".txt"); writeLines("Mia", file); qda_import(file)
  expect_warning(qda_import(file, pseudonyms = c(Mia = "[P]")), "neues Projekt")
  expect_no_warning(qda_import(file))
})

test_that("app: the preview counts names in the names of uploaded files (EN-18)", {
  upload <- file.path(tempfile("up-"), "0.txt"); dir.create(dirname(upload)); writeLines("no name here", upload)
  preview <- .pseudo_preview(upload, "Interview_Anna_Schmidt.txt", qda_pseudonyms(c("Anna Schmidt" = "[A]")))
  expect_equal(preview$n, 1L)
  expect_equal(preview$file, "Interview_Anna_Schmidt.txt")
})

test_that("app: a file that was skipped is not reported as pseudonymised (ST-27)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines("Mia", file); qda_import(file)
  shown <- character()
  local_mocked_bindings(showNotification = function(ui, ...) shown <<- c(shown, as.character(ui)), .package = "shiny")
  suppressWarnings(shiny::testServer(.jellyqda_server, {
    session$setInputs(pseudo_text = "Mia = [P]", pseudo_word = TRUE, pseudo_case = FALSE, pseudo_ok = 1)
    session$setInputs(import_files = data.frame(name = "a.txt", datapath = file), import_btn = 1)
  }))
  expect_true(any(grepl("neues Projekt", shown, fixed = TRUE)))
  expect_false(any(grepl("Pseudonymisiert importiert", shown, fixed = TRUE)))
})

test_that("app: a failed backup is shown when saving, and closing still works (EN-15, EN-17)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  shown <- character(); stopped <- FALSE
  local_mocked_bindings(showNotification = function(ui, ...) shown <<- c(shown, as.character(ui)),
                        stopApp = function(...) stopped <<- TRUE, .package = "shiny")
  local_mocked_bindings(qda_backup = function(...) stop("disk full"), qda_export = function(...) stop("no space"))
  shiny::testServer(.jellyqda_server, {
    session$setInputs(save_btn = 1)
    expect_message(expect_message(session$setInputs(close_app = 1), "disk full"), "no space")
  })
  expect_true(any(grepl("ohne Backup: disk full", shown, fixed = TRUE)))
  expect_true(stopped)
})

test_that("unknown codes and filters without a name are errors, not empty or unfiltered results (A-14, A-15)", {
  other <- two_projects(function() { qda_code_add("Team"); qda_code_add("Mood", parent = "Team"); qda_code(1, "Mood", segment = 1) },
                        function() { qda_code_add("Team"); qda_code_add("Mood", parent = "Team") })
  on.exit(qda_close(), add = TRUE)
  expect_error(qda_intercoder_diff(other, code = "Taem"), "No code found")
  expect_equal(qda_intercoder_diff(other, code = "Mood")$code, "Team / Mood")
  expect_equal(qda_intercoder_diff(other, code = "Team / Mood")$code, "Team / Mood")
  expect_equal(qda_intercoder_diff(other, code = "Mood", level = "top")$code, "Team")
  expect_equal(nrow(qda_intercoder_diff(other, code = "Team")), 0)      # known, but no disagreement
  expect_error(qda_query(any = "Mood", vars = list("nurse")), "named list")
  expect_equal(nrow(qda_query(any = "Mood", vars = list())), 1)
})
