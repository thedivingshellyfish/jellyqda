# jellyqda :: test-export-backup-stats.R --------------------------------------
# Windows notes: never compare absolute path STRINGS (8.3 short names vs.
# long names, mixed slashes), and never rely on Sys.chmod() to make a
# directory unwritable on Windows (POSIX permission bits are not enforced
# for directory creation there). The fallback is triggered deterministically
# by blocking the default backup location with a regular file instead.

test_that("end-to-end: import, code, export, backup, stats, audit", {
  p <- new_project()
  on.exit(qda_close(), add = TRUE)
  qda_import(c(ext("interview_01.txt"), ext("interview_02.md"), ext("fieldnotes.pdf")))
  qda_code_add("Werdegang"); qda_code_add("KMU", parent = "Werdegang")
  qda_code_add("Motivation")
  qda_code(1, segment = 2, code = "KMU", memo = "5 Jahre KMU")
  qda_code(1, segment = 4, code = "Motivation")
  qda_code(2, segment = 2, code = "Motivation")
  qda_code(3, segment = 1, code = "Werdegang")

  # export
  ex <- qda_export("all", .export_dir())
  expect_true(all(file.exists(ex$file)))
  expect_true(any(grepl("segments_.*\\.csv$", ex$file)))
  expect_true(any(grepl("codebook_.*\\.docx$", ex$file)))
  expect_true(any(grepl("audit_.*\\.csv$", ex$file)))
  audit <- readr::read_csv(ex$file[grepl("audit_.*\\.csv$", ex$file)], show_col_types = FALSE)
  expect_true(all(c("import", "code_add", "coding_add") %in% audit$action))
  # the export action itself is logged after writing, check the events table
  ev <- DBI::dbGetQuery(qda_con(), "SELECT action FROM events")$action
  expect_true("export" %in% ev)
  seg_csv <- readr::read_csv(ex$file[grepl("segments_.*\\.csv$", ex$file)], show_col_types = FALSE)
  expect_equal(nrow(seg_csv), 4)
  expect_true("5 Jahre KMU" %in% seg_csv$memo)

  # stats
  st <- qda_stats()
  expect_equal(st$overall$n_sources, 3)
  expect_equal(st$overall$n_codes, 3)
  expect_equal(st$overall$n_codings, 4)
  expect_gt(st$overall$pct_coded, 0)
  expect_equal(sum(st$per_code$n_codings), 4)
  expect_equal(nrow(st$per_source), 3)
  m <- qda_matrix()
  expect_equal(nrow(m), 3)
  expect_equal(sum(as.matrix(m[, -1])), 4)

  # backup: zip lands OUTSIDE the project dir, contains the project file
  z <- qda_backup(default_backup_dir(), quiet = TRUE)
  expect_true(file.exists(z))
  expect_false(basename(dirname(z)) == basename(dirname(p)))
  expect_true(basename(p) %in% zip::zip_list(z)$filename)
  expect_true("originals/interview_01.txt" %in% zip::zip_list(z)$filename)
})

test_that("backup falls back to a project-local dir when the parent is not writable", {
  outer <- tempfile("qda-outer-")
  inner <- file.path(outer, "projekt")
  dir.create(inner, recursive = TRUE)
  # deterministic on every OS (Windows ACLs and root included): block the
  # default backup location with a regular FILE so the directory cannot be
  # created there -> .writable_dir() is FALSE -> fallback must trigger
  lock <- file.path(outer, "jellyqda-backups")
  file.create(lock)
  on.exit(unlink(outer, recursive = TRUE), add = TRUE)
  p <- file.path(inner, "proj.jellyqda")
  qda_open(p)
  on.exit(qda_close(), add = TRUE)
  # form-independent checks: the fallback dir lives INSIDE the project dir
  fb <- default_backup_dir()
  expect_equal(basename(dirname(fb)), "projekt")
  z <- qda_backup(default_backup_dir(), quiet = TRUE)
  expect_true(file.exists(z))
  expect_equal(basename(dirname(z)), "jellyqda-backups")
  expect_equal(basename(dirname(dirname(z))), "projekt")
  # a folder named in R that cannot be written to: stop, take no other one (EN-58)
  before <- list.files(outer, recursive = TRUE)
  expect_error(qda_backup(path = lock, quiet = TRUE), "nicht beschreibbar")
  expect_equal(list.files(outer, recursive = TRUE), before)
  # the app takes the project folder and says so
  .jellyqda_env$in_app <- TRUE
  on.exit(.jellyqda_env$in_app <- FALSE, add = TRUE)
  expect_warning(z2 <- qda_backup(path = lock, quiet = TRUE), "nicht beschreibbar")
  expect_equal(basename(dirname(dirname(z2))), "projekt")
})

test_that("backup rotation keeps only the newest `keep` snapshots", {
  new_project()
  on.exit(qda_close(), add = TRUE)
  bdir <- tempfile("qda-backups-")
  for (i in 1:3) {
    Sys.sleep(1.1)  # distinct timestamps
    qda_backup(path = bdir, keep = 2, quiet = TRUE)
  }
  zips <- list.files(bdir, pattern = "\\.zip$", full.names = TRUE)
  expect_equal(length(zips), 2)
})

test_that("auto-snapshot fires after n actions", {
  p <- new_project(auto_snapshot = 3)
  on.exit(qda_close(), add = TRUE)
  qda_code_add("A")   # event 2 (project_create is 1)
  qda_code_add("B")   # event 3 -> threshold reached on next logged action
  qda_code_add("C")   # triggers auto snapshot
  ev <- DBI::dbGetQuery(qda_con(), "SELECT action FROM events")$action
  expect_true("auto_snapshot" %in% ev)
  zips <- list.files(default_backup_dir(), pattern = "\\.zip$", full.names = TRUE)
  expect_gte(length(zips), 1)
})

test_that("a project directly in R's temp folder keeps its backups inside (nothing left in tempdir)", {
  p <- file.path(tempfile("qda-tmpproj-"), "x.jellyqda")
  qda_open(p); on.exit(qda_close(), add = TRUE)
  before <- list.files(tempdir())
  z <- qda_backup(default_backup_dir(), quiet = TRUE)
  expect_equal(normalizePath(dirname(dirname(z))), normalizePath(dirname(p)))
  expect_false("jellyqda-backups" %in% setdiff(list.files(tempdir()), before))
})

test_that("qda_matrix(): counts per code, rows are paths (same label under two parents)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(transcript_file(turns = 6), segments = "speaker")
  # before 0.11.0.9002: "factor level [4] is duplicated" (counted by label)
  m0 <- qda_matrix()                                     # no codings yet: one row per code
  expect_equal(nrow(m0), 0)
  qda_code_add("Beruf"); qda_code_add("Team")
  qda_code_add("Positiv", parent = "Beruf"); qda_code_add("Positiv", parent = "Team")
  m0 <- qda_matrix()
  expect_equal(m0$code, c("Beruf", "Team", "Beruf / Positiv", "Team / Positiv"))
  expect_equal(sum(as.matrix(m0[, -1])), 0)
  cs <- qda_codes()
  qda_code(1, cs$id[cs$path == "Beruf / Positiv"], segment = 2)
  qda_code(1, cs$id[cs$path == "Team / Positiv"], segment = 3)
  qda_code(1, cs$id[cs$path == "Team / Positiv"], segment = 4)
  m <- qda_matrix()
  expect_equal(nrow(m), 4)
  expect_equal(m[[2]][m$code == "Beruf / Positiv"], 1L)
  expect_equal(m[[2]][m$code == "Team / Positiv"], 2L)
  expect_equal(m[[2]][m$code == "Beruf"], 0L)
})

test_that("qda_stats(): per_code chars count overlapping codings of a code once", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(transcript_file(turns = 6), segments = "speaker")
  qda_code_add("X"); qda_code_add("Y")
  qda_code(1, "X", start = 10, end = 29); qda_code(1, "X", start = 20, end = 39)   # overlap 20-29
  qda_code(1, "Y", start = 50, end = 59)
  st <- qda_stats()
  # before 0.11.0.9002: 40 (20 + 20); the union is 10-39 = 30 characters
  expect_equal(st$per_code$chars[st$per_code$label == "X"], 30L)
  expect_equal(st$per_code$chars[st$per_code$label == "Y"], 10L)
  expect_equal(st$per_source$coded_chars, 40L)               # 10-39 and 50-59
})

test_that("a backup holds only the originals of its own project (RV-3)", {
  d <- tempfile("two-"); dir.create(d); on.exit(qda_close(), add = TRUE)
  f <- file.path(tempfile(), "Anna.txt"); dir.create(dirname(f)); writeLines("Anna lives in Kiel.", f)
  files_in <- function(zip_file) { found <- zip::zip_list(zip_file)$filename; sort(found[!grepl("/$", found)]) }
  qda_open(file.path(d, "A.jellyqda"), auto_snapshot = Inf); qda_import(f)
  expect_equal(files_in(qda_backup(default_backup_dir(), quiet = TRUE)), c("A.jellyqda", "originals/Anna.txt"))
  qda_close(); qda_open(file.path(d, "B.jellyqda"), auto_snapshot = Inf)
  expect_equal(files_in(qda_backup(default_backup_dir(), quiet = TRUE)), "B.jellyqda")            # empty project
  qda_import(f, pseudonyms = c("Anna" = "[P]"))
  # a prepared project file must not pull in files from elsewhere
  writeLines("secret", file.path(d, "secret.txt"))
  DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = json_set(meta_json, '$.original', '../secret.txt')")
  expect_equal(files_in(qda_backup(default_backup_dir(), quiet = TRUE)), "B.jellyqda")
})

test_that("damaged details of one document do not stop the backup", {
  new_project(); on.exit(qda_close(), add = TRUE)
  folder <- tempfile(); dir.create(folder)
  for (name in c("a", "b")) { f <- file.path(folder, paste0(name, ".txt")); writeLines(name, f); qda_import(f) }
  for (damage in c("", "{broken")) {
    DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = ? WHERE id = 1", params = list(damage))
    expect_warning(zip_file <- qda_backup(path = tempfile("backup"), quiet = TRUE), "a.txt", fixed = TRUE)
    found <- zip::zip_list(zip_file)$filename
    expect_true("originals/b.txt" %in% found); expect_false("originals/a.txt" %in% found)
  }
})

test_that("projects with the same file name in neighbouring folders keep their own backups (EN-1)", {
  outer <- tempfile("qda-outer-"); shared <- file.path(outer, "backups")
  on.exit({qda_close(); unlink(outer, recursive = TRUE)}, add = TRUE)
  first <- file.path(outer, "a", "study.jellyqda"); second <- file.path(outer, "b", "study.jellyqda")
  old_style <- file.path(shared, "study_20260101-120000.zip")   # written by an older version
  dir.create(shared, recursive = TRUE); file.create(old_style)
  qda_open(first); kept <- qda_backup(path = shared, keep = 1, quiet = TRUE); qda_close()
  qda_open(second); other <- qda_backup(path = shared, keep = 1, quiet = TRUE)
  expect_true(all(file.exists(c(kept, other, old_style))))
  # rotation still works for one project
  Sys.sleep(1.1); newest <- qda_backup(path = shared, keep = 1, quiet = TRUE)
  expect_equal(file.exists(c(kept, other, newest)), c(TRUE, FALSE, TRUE))
})

test_that("two projects exported into one folder within a second keep their files (EN-62)", {
  folder <- tempfile("exports-")
  written <- lapply(c("anna", "ben"), function(name) {
    qda_open(file.path(tempfile(), paste0(name, ".jellyqda"))); on.exit(qda_close())
    qda_code_add(name)
    # both at the start of a second
    if (name == "anna") while (as.numeric(Sys.time()) %% 1 > 0.2) Sys.sleep(0.02)
    qda_export(c("codebook", "audit"), folder)$file
  })
  expect_length(list.files(folder), 6L)
  codes_in <- function(files) readr::read_csv(grep("codebook.*csv$", files, value = TRUE), show_col_types = FALSE)$label
  expect_equal(vapply(written, codes_in, character(1)), c("anna", "ben"))
})

test_that("the message about a failed automatic backup has one full stop after the reason (F-31)", {
  text <- jellyqda:::.backup_problem_text("No space left on the disk: x.zip was not written.")
  expect_match(text, "not written. ", fixed = TRUE)
  expect_no_match(text, "..", fixed = TRUE)
})
