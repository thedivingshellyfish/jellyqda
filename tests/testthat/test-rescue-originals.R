# Originals of another project must not get into our backups (ST-44, ST-50, EN-36).

# a file interview.txt with this text, in a folder of its own
import_file <- function(text) {
  file <- file.path(tempfile(), "interview.txt"); dir.create(dirname(file)); writeLines(text, file); file
}

test_that("a rescued project does not take over originals of another project (ST-44)", {
  original <- function(text) { f <- file.path(tempfile(), "interview.txt"); dir.create(dirname(f)); writeLines(text, f); f }
  other <- dirname(new_project()); qda_import(original("other project")); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(original("my interview"))
  expect_error(qda_rescue(file.path(other, "mine.jellyqda")), "interview.txt")
  expect_false(file.exists(file.path(other, "mine.jellyqda")))
  expect_no_error(qda_code_add("A"))   # the project is still open
})

test_that("a blind copy does not take over originals of another project (ST-50)", {
  other <- dirname(new_project()); qda_import(import_file("other project")); qda_close()
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(import_file("my interview"))
  expect_error(qda_intercoder_copy(file.path(other, "copy.jellyqda")), "interview.txt")
  expect_false(file.exists(file.path(other, "copy.jellyqda")))
  expect_true(file.exists(qda_intercoder_copy(file.path(dirname(path), "copy.jellyqda"))))
})

test_that("rescue from a deleted folder: another project's original is noticed, ours is not refused (EN-36)", {
  other <- dirname(new_project()); qda_import(import_file("other project")); qda_close()
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  mine <- import_file("my interview"); qda_import(mine)
  unlink(dirname(path), recursive = TRUE)
  expect_error(qda_rescue(file.path(other, "mine.jellyqda")), "interview.txt")
  expect_false(file.exists(file.path(other, "mine.jellyqda")))
  # our own file is there already, copied by hand: known by its checksum
  target <- tempfile(); dir.create(file.path(target, "originals"), recursive = TRUE)
  file.copy(mine, file.path(target, "originals"))
  expect_no_warning(suppressMessages(qda_rescue(file.path(target, "mine.jellyqda"))))   # nothing is missing
})

test_that("rescue without a path works even if the home folder holds other originals (EN-36)", {
  skip_on_os("windows")
  home <- tempfile("home"); dir.create(file.path(home, "originals"), recursive = TRUE)
  writeLines("other project", file.path(home, "originals", "interview.txt"))
  old_home <- Sys.getenv("HOME"); on.exit(Sys.setenv(HOME = old_home), add = TRUE)
  path <- new_project(); on.exit(qda_close(), add = TRUE, after = FALSE)
  qda_import(import_file("my interview")); unlink(dirname(path), recursive = TRUE)
  Sys.setenv(HOME = home)
  rescued <- suppressWarnings(suppressMessages(qda_rescue(.default_rescue_path())))
  expect_false(dirname(rescued) == normalizePath(home))
  expect_true(startsWith(rescued, normalizePath(home)))
})
