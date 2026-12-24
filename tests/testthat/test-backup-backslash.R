# A backslash in a file name does not stop backups and merges (ST-46)

# import a file with this name; its text is the name
import_named <- function(name) {
  file <- file.path(tempfile(), name); dir.create(dirname(file)); writeLines(name, file)
  qda_import(file)
}
unpacked <- function(zip_file) { dir <- tempfile(); zip::unzip(zip_file, exdir = dir); dir }

test_that("originals with a backslash are in the backup, each with its own text (ST-46)", {
  skip_on_os("windows")
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  for (name in c("C\\int.txt", "C_int.txt", "plain.txt")) import_named(name)
  dir <- unpacked(qda_backup(quiet = TRUE))
  expect_setequal(list.files(file.path(dir, "originals")), c("C_int.txt", "C_int (2).txt", "plain.txt"))
  expect_identical(readLines(file.path(dir, "originals", "C_int.txt")), "C_int.txt")
  expect_identical(readLines(file.path(dir, "originals", "C_int (2).txt")), "C\\int.txt")
  expect_true(file.exists(file.path(dirname(path), "originals", "C\\int.txt")))   # not renamed
})

test_that("a project name with a backslash: the backup opens (ST-46)", {
  skip_on_os("windows")
  suppressMessages(qda_open(file.path(tempfile(), "a\\b.jellyqda"))); on.exit(qda_close(), add = TRUE)
  qda_code_add("Motivation")
  dir <- unpacked(qda_backup(quiet = TRUE))
  qda_close()
  qda_open(file.path(dir, "a_b.jellyqda"))
  expect_identical(qda_codes()$label, "Motivation")
})
