# Variables that look the same are the same (EN-40), and undo keeps the name an
# original has in an unpacked backup (EN-39)

one <- "K\u00f6ln"; two <- "Ko\u0308ln"             # "o" with dots: one character, or two

test_that("a value counts as one group, however its umlaut is stored (EN-40)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_import(ext("interview_02.md")); qda_code_add("A")
  qda_code(1, "A", segment = 1); qda_code(2, "A", segment = 1)
  qda_source_set_var(1, "Ort", one)
  # as an older version stored it
  DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = json_set(meta_json, '$.variables', json_object('Ort', ?)) WHERE id = 2",
                 params = list(two))
  expect_setequal(qda_query(all = "A", vars = list(Ort = one))$source_id, 1:2)
  expect_setequal(qda_query(all = "A", vars = list(Ort = two))$source_id, 1:2)
  expect_equal(sum(names(qda_case_matrix(by = "Ort")) == one), 1)
  expect_false(two %in% names(qda_case_matrix(by = "Ort")))
})

test_that("variables of a survey from a Mac are found by their name (EN-40)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".csv")
  writeLines(enc2utf8(c("id;Gro\u0308\u00dfe;Antwort", "1;ho\u0308her;Text eins")), file, useBytes = TRUE)
  suppressMessages(qda_import_survey(file, text = "Antwort", vars = "Gro\u0308\u00dfe", id = "id"))
  expect_identical(qda_source_vars(1), c("Gr\u00f6\u00dfe" = "h\u00f6her"))
})

test_that("two old names that look the same both keep their value (EN-40)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  DBI::dbExecute(qda_con(), "UPDATE sources SET meta_json = json_set(meta_json, '$.variables', json_object(?, 'a', ?, 'b'))",
                 params = list(one, two))
  qda_source_set_var(1, "Alter", "30")
  expect_setequal(unname(qda_source_vars(1)), c("a", "b", "30"))
  # delete means the one that was named, not the one that looks the same
  qda_source_del_var(1, two)
  expect_setequal(unname(qda_source_vars(1)), c("a", "30"))
})

test_that("variables of cases are one, too (EN-40, ST-57)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_case_add("P1")
  qda_case_set_var("P1", two, two)
  expect_identical(qda_case_vars("P1"), stats::setNames(one, one))
  qda_case_del_var("P1", two)
  expect_length(qda_case_vars("P1"), 0)
})

test_that("undo in an unpacked backup keeps the original (EN-39)", {
  skip_on_os("windows")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- file.path(tempfile(), "a\\b.txt"); dir.create(dirname(file)); writeLines("Text", file)
  qda_import(file); qda_source_set_var(1, "Ort", "X")
  unpacked <- function(zip_file) { dir <- tempfile(); zip::unzip(zip_file, exdir = dir); dir }
  dir <- unpacked(qda_backup(default_backup_dir(), quiet = TRUE)); qda_close()
  qda_open(list.files(dir, "\\.jellyqda$", full.names = TRUE))
  qda_undo()
  expect_length(qda_source_vars(1), 0)
  expect_equal(list.files(file.path(unpacked(qda_backup(default_backup_dir(), quiet = TRUE)), "originals")), "a_b.txt")
})
