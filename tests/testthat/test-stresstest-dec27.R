# Found by the full stress test of 0.11.0.9037 (27 December 2026): arguments that
# were taken without a word and gave a wrong result, and texts no Word file can hold

coded_project <- function() {
  new_project()
  suppressMessages(qda_import(c(ext("interview_01.txt"), ext("interview_02.md"))))
  for (code in c("A", "B", "C")) qda_code_add(code)
  for (source in 1:2) for (code in c("A", "B")) qda_code(source, code, segment = 1)
}

test_that("a key list read as a table is refused, no name slips through (ST-92)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines("Anna lives in Hamburg.", file)
  key <- data.frame(original = c("Anna", "Hamburg"), replacement = c("[Person A]", "[City 1]"))
  for (table in list(key, as.matrix(key), as.list(key))) {
    expect_error(qda_pseudonyms(table), "cannot be a table")
    expect_error(qda_import(file, pseudonyms = table), "cannot be a table")
  }
  expect_equal(nrow(qda_sources()), 0)
  # the way the message names works
  suppressMessages(qda_import(file, pseudonyms = stats::setNames(key$replacement, key$original)))
  expect_equal(DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text, "[Person A] lives in [City 1].")
  expect_length(qda_pseudonyms(NULL), 0)
  for (wrong in list(NA, 1, TRUE)) expect_error(qda_pseudonyms(wrong), "Zuordnungsliste")
  # lines as factor or list worked before and still do
  for (lines in list(factor("Anna = [A]"), list("Anna = [A]"))) expect_equal(unname(qda_pseudonyms(lines))[1], "[A]")
  expect_error(qda_pseudonyms(tempdir()), "Zuordnungsliste")
  expect_error(qda_pseudonyms(c(Anna = "X"), ignore_case = "TRUE"), "`ignore_case` must be TRUE or FALSE")
})

test_that("a folder given as `backup` is not taken for \"no backup\" (ST-93)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  copy <- file.path(tempfile(), "copy.jellyqda"); suppressMessages(qda_intercoder_copy(copy))
  expect_error(qda_merge(copy, backup = "my-backups"), "`backup` must be TRUE or FALSE")
  expect_error(qda_merge(copy, dry_run = NA), "`dry_run` must be TRUE or FALSE")
  expect_error(qda_merge(copy, backup_dir = NA), "`backup_dir` must be a single file path")
})

test_that("qda_query() with an empty choice of cases finds nothing, not everything (ST-94)", {
  coded_project(); on.exit(qda_close(), add = TRUE); qda_case_add("Person A", sources = 1)
  expect_equal(nrow(qda_query(any = "A")), 2)
  expect_equal(nrow(qda_query(any = "A", case = "Person A")), 1)
  expect_equal(nrow(qda_query(any = "A", case = character())), 0)
})

test_that("an id with decimals never means another row (ST-95)", {
  coded_project(); on.exit(qda_close(), add = TRUE); qda_memo_add("first"); qda_case_add("Person A", sources = 1)
  for (call in list(quote(qda_code_delete(2.9)), quote(qda_coding_delete(1.5)), quote(qda_memo_delete(1.5)),
                    quote(qda_case_delete(1.5)), quote(qda_code(1.5, "A", segment = 1)), quote(qda_code_delete(Inf)))) {
    expect_error(eval(call), "an id must be a whole number")
  }
  expect_error(qda_memo_delete(TRUE), "No memo found")
  expect_error(qda_case_unassign("Person A", member = "typo"), "`member` must be the number")
  expect_equal(c(nrow(qda_codes()), nrow(qda_codings()), nrow(qda_memos()), nrow(qda_cases())), c(3, 4, 1, 1))
  expect_error(qda_memo_delete("1.9"), "an id must be a whole number")
  expect_error(qda_case_unassign("Person A", member = 1.9), "an id must be a whole number")
  # what worked before still works: ids as text, calculated ids
  expect_equal(nrow(qda_case_unassign("Person A", member = "1")), 0)
  expect_equal(.whole_id(3 - 1e-12, "code"), 3L)
  expect_equal(nrow(qda_code_delete(2)), 1)   # a whole number stored as double, as R writes it
})

test_that("a wrong `min_overlap` is an error, not a result of 0 (ST-96)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  copy <- file.path(tempfile(), "copy.jellyqda"); suppressMessages(qda_intercoder_copy(copy))
  for (wrong in list(NA, "abc", c(1, 5))) {
    expect_error(qda_query(all = "A", min_overlap = wrong), "`min_overlap`")
    expect_error(qda_cooccurrence(min_overlap = wrong), "`min_overlap`")
    expect_error(qda_cooccurrence_passages("A", "B", min_overlap = wrong), "`min_overlap`")
    expect_error(qda_portrait(min_overlap = wrong), "`min_overlap`")
    expect_error(qda_intercoder(copy, min_overlap = wrong), "`min_overlap`")
  }
  expect_equal(nrow(qda_query(all = c("A", "B"), min_overlap = 1)), 2)
  expect_equal(nrow(qda_query(all = "A", min_overlap = 1e12)), 0)
  for (same in list(NULL, 0, "1")) expect_equal(nrow(qda_query(all = c("A", "B"), min_overlap = same)), 2)
})

test_that("control characters do not stop the Word codebook (ST-97)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  qda_code_guide("A", definition = "one\u000btwo\u0001", anchor = "form\u000cfeed \u00e4 \U0001F600", rule = "tab\tstays")
  qda_memo_add("esc\u001b[31m", code = "A", title = "t\u0002")
  files <- suppressMessages(qda_export("codebook", tempfile("export")))
  text <- officer::docx_summary(officer::read_docx(grep("docx$", files$file, value = TRUE)))$text
  expect_true(any(grepl("onetwo", text, fixed = TRUE)))
  expect_true(any(grepl("formfeed \u00e4 \U0001F600", text, fixed = TRUE)))
  svg <- tempfile(fileext = ".svg"); qda_code_rename("A", "A\u0001"); qda_plot_network(file = svg)
  expect_false(grepl("\u0001", paste(readLines(svg, encoding = "UTF-8"), collapse = ""), fixed = TRUE))
  expect_equal(.no_control_chars(data.frame(a = c("x\ny\tz", NA), n = 1:2)), data.frame(a = c("x\ny\tz", NA), n = 1:2))
})

test_that("a memo is read once, so another program cannot come in between (ST-98)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  reads <- 0L; real <- qda_memos
  local_mocked_bindings(qda_memos = function(...) { reads <<- reads + 1L; real(...) })
  memo <- qda_memo_add("first")
  expect_equal(reads, 1L)
  expect_equal(qda_memo_update(memo$id, text_ = "second")$text_, "second")
  expect_equal(reads, 2L)
})

test_that("wrong arguments get a message of jellyqda, not a raw R error (ST-98)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  expect_error(qda_query_to_code(NULL, "H"), "`hits` must be the result of qda_query()", fixed = TRUE)
  expect_error(qda_segment_define(1, 3, 1e12), "Invalid offsets")
  expect_error(qda_segment_define(1, 0, 20), "Invalid offsets")
  expect_error(qda_import_survey(NULL), "`file` must be a single file path")
  expect_error(qda_survey_columns(c("a.csv", "b.csv")), "`file` must be a single file path")
  expect_error(qda_plot_portrait(width = NA), "`width`")
  expect_error(qda_plot_portrait(file = tempdir()), "is a folder")
  expect_error(qda_segment_define(1, 1e12, 9), "Invalid offsets")
  expect_error(qda_plot_network(size = "big"), "`size`")
  expect_error(qda_plot_cooccurrence(max_codes = NULL), "`max_codes`")
  file <- project_path()
  expect_error(qda_open(file, auto_snapshot = "never"), "`auto_snapshot`")
  expect_true(qda_is_open())   # checked before the open project is closed
  suppressMessages(qda_open(file, auto_snapshot = FALSE)); expect_equal(nrow(qda_codings()), 4)
})

test_that("many passages of one text are cut exactly as substring() does (ST-99)", {
  text <- paste(rep("Gr\u00fc\u00dfe e\u0301 \U0001F469\u200D\U0001F467 \u05e9\u05dc\u05d5\u05dd\n\n<b> ", 40), collapse = "")
  n <- nchar(text)
  set.seed(1); start <- sample(-3:(n + 5), 500, TRUE); end <- pmin(start + sample(-2:60, 500, TRUE), n + 9)
  expect_identical(.cut_passages(text, start, end), substring(text, start, end))
  expect_identical(.cut_passages("", rep(1, 30), rep(5, 30)), rep("", 30))
  expect_identical(.cut_passages("abc", 2, 9), "bc")
})

test_that("a full disk leaves no half files and says what is wrong (ST-100)", {
  from <- tempfile(); writeLines("the whole file", from); to <- tempfile()
  half <- function(from, to, ...) { writeLines("the", to); FALSE }   # what file.copy() does on a full disk
  expect_false(.copy_file(from, to, copy = half)); expect_false(file.exists(to))
  expect_false(.copy_file(from, to, copy = function(from, to, ...) { half(from, to); TRUE })); expect_false(file.exists(to))
  expect_true(.copy_file(from, to)); expect_equal(readLines(to), "the whole file")
  expect_false(.copy_file(tempfile(), to)); expect_true(file.exists(to))   # a file that is there stays

  expect_error(.stop_cannot_write(simpleError("database or disk is full"), "p.jellyqda"),
               "Kein Platz mehr auf dem Datentr\u00e4ger: p.jellyqda", class = "jellyqda_disk_full")
  # the reason is not known for certain here: say so
  expect_error(.stop_cannot_write(simpleError("no such savepoint: dbAppendTable_1"), "p.jellyqda"),
               "voll oder nicht mehr erreichbar", class = "jellyqda_disk_full")
  coded_project(); on.exit(qda_close(), add = TRUE)
  expect_error(.in_one_step({
    DBI::dbExecute(qda_con(), "DELETE FROM codings"); stop("database or disk is full")
  }), "Kein Platz mehr")
  expect_equal(nrow(qda_codings()), 4)
  expect_error(.in_one_step(stop("another error")), "^another error$")
})

test_that("an import says when the original was not copied (ST-100)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  local_mocked_bindings(.copy_file = function(...) FALSE)
  expect_warning(result <- qda_import(ext("interview_01.txt")), class = "jellyqda_no_original")
  expect_equal(result$status, "ok")
})

test_that("a failed export or blind copy leaves the older file as it was (ST-100)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  folder <- tempfile("out"); dir.create(folder)
  qdpx <- file.path(folder, "a.qdpx"); copy <- file.path(folder, "copy.jellyqda")
  suppressMessages({ qda_export_qdpx(qdpx); qda_intercoder_copy(copy) })
  expect_setequal(list.files(folder), c("a.qdpx", "copy.jellyqda"))
  before <- tools::md5sum(c(qdpx, copy))
  # a folder has the name of the unfinished file: writing fails, as on a full disk
  dir.create(paste0(qdpx, ".part")); dir.create(paste0(copy, ".part"))
  expect_error(suppressWarnings(qda_export_qdpx(qdpx)))
  expect_error(suppressWarnings(qda_intercoder_copy(copy, overwrite = TRUE)))
  expect_equal(tools::md5sum(c(qdpx, copy)), before)
})

test_that("Save does not say \"saved\" if the project's disk is full (ST-101)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  said <- character(); full <- FALSE
  local_mocked_bindings(showNotification = function(ui, ...) said <<- c(said, as.character(ui)), .package = "shiny")
  local_mocked_bindings(qda_backup = function(...) {
    error <- simpleError("database or disk is full")
    if (full) .stop_cannot_write(error, "p.jellyqda") else stop("the backup folder is full")
  })
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(save_btn = 1)
    expect_match(utils::tail(said, 1), "^Gespeichert, aber ohne Backup: the backup folder")
    full <<- TRUE; said <<- character()
    session$setInputs(save_btn = 2)
    expect_match(said, "^Kein Platz mehr auf dem Datentr\u00e4ger: p.jellyqda")   # and nothing else
  })
})

test_that("two backups in the same second do not take each other's folder (ST-102)", {
  coded_project(); on.exit(qda_close(), add = TRUE)
  folder <- tempfile("backups"); dir.create(folder)
  real <- .free_backup_name; asked <- 0L
  local_mocked_bindings(.free_backup_name = function(...) {
    asked <<- asked + 1L; name <- real(...)
    if (asked == 1L) {   # another program takes this name right now
      dir.create(paste0(name, ".part")); writeLines("theirs", file.path(paste0(name, ".part"), "p.jellyqda"))
    }
    name
  })
  expect_no_warning(backup <- qda_backup(folder, quiet = TRUE))
  expect_true(file.exists(backup))
  theirs <- list.files(folder, "[.]part$", full.names = TRUE)
  expect_equal(readLines(file.path(theirs, "p.jellyqda")), "theirs")
})

test_that("the id column is found on a computer set to Turkish (ST-103)", {
  old <- Sys.getlocale("LC_CTYPE"); on.exit(Sys.setlocale("LC_CTYPE", old), add = TRUE)
  skip_if(!nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", "tr_TR.UTF-8"))), "no Turkish locale here")
  survey <- data.frame(ResponseId = c("R_1", "R_2"), Q1 = c("a long open answer", "another long open answer"))
  roles <- .survey_roles(survey, .survey_missing_default)
  expect_equal(roles$role[roles$column == "ResponseId"], "id")
})
