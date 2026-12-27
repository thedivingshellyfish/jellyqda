# One name, two ways to write it: "\u00fc" as one letter or as "u" + two dots (EN-9)

one_letter <- "M\u00fcller"
two_characters <- "Mu\u0308ller"
import_text <- function(text) {
  file <- tempfile(fileext = ".txt"); writeLines(text, file, useBytes = TRUE); qda_import(file)
}

test_that("a search term finds both ways of writing (EN-9)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import_text(paste("Frau", one_letter, "kam."))
  for (term in c(one_letter, two_characters)) {
    expect_equal(qda_kwic(term)$start, 6L)
    expect_equal(nrow(jellyqda:::.find_all(paste("Frau", one_letter), term, whole_word = FALSE)), 1L)
  }
})

test_that("two codes cannot look the same, and both ways find the code (EN-9)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import_text("a b c")
  qda_code_add(two_characters)
  expect_identical(qda_codes()$label, one_letter)
  expect_error(qda_code_add(one_letter), "already exists")
  qda_code_add("Other")
  expect_error(qda_code_rename("Other", two_characters), "already exists")
  qda_code(1, two_characters, start = 1, end = 1)
  expect_equal(nrow(qda_query(all = two_characters)), 1L)
})

test_that("codes of an older project with both ways of writing stay apart (EN-9)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  for (label in c(one_letter, two_characters)) {
    DBI::dbExecute(qda_con(), "INSERT INTO codes (label, color) VALUES (?, '#56B4E9')", params = list(label))
  }
  expect_equal(jellyqda:::.resolve_code(one_letter)$id, 1L)
  expect_equal(jellyqda:::.resolve_code(two_characters)$id, 2L)
})

# a project whose only code is stored as `label`, as older versions did, with one coding
old_project <- function(label) {
  path <- new_project(); qda_import(ext("interview_01.txt")); qda_code_add("X")
  DBI::dbExecute(qda_con(), "UPDATE codes SET label = ?", params = list(label))
  qda_code(1, 1, segment = 1); path
}

test_that("codes that look the same are one code for intercoder and merge (ST-51, A-17)", {
  other <- old_project(two_characters); qda_close()
  old_project(one_letter); on.exit(qda_close(), add = TRUE)
  stats <- suppressMessages(qda_intercoder(other))
  expect_equal(stats$only_b[1], 0); expect_equal(sum(stats$scope == "code"), 1)
  suppressMessages(qda_merge(other))
  expect_equal(nrow(qda_codes()), 1); expect_equal(nrow(qda_codings()), 1)
})

test_that("a new code from a merge is stored like any new code (ST-51)", {
  other <- old_project(two_characters); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_merge(other))
  expect_identical(qda_codes()$label, one_letter)
})

test_that("the intercoder comparison of an older project finds its code in both ways of writing (ST-51)", {
  other <- old_project(two_characters); qda_coding_delete(1); qda_code(1, 1, segment = 2); qda_close()
  old_project(two_characters); on.exit(qda_close(), add = TRUE)
  for (term in c(one_letter, two_characters)) expect_gt(nrow(qda_intercoder_diff(other, code = term)), 0)
  there <- qda_intercoder_diff(other); there <- there[there$coded_by == "B", ]
  expect_equal(nrow(qda_intercoder_adopt(other, 1, there$start[1], there$end[1], two_characters)), 1)
})

test_that("moving and merging codes does not make two that look the same (ST-51)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  for (parent in c("Y", "Z")) { qda_code_add(parent); qda_code_add(one_letter, parent = parent) }
  qda_code_add(one_letter)
  DBI::dbExecute(qda_con(), "UPDATE codes SET label = ? WHERE id = 2", params = list(two_characters))
  expect_error(qda_code_move(2, NULL), "ller")
  qda_code_merge("Y", "Z")
  expect_equal(sum(!is.na(qda_codes()$parent_id)), 1)
})

test_that("a code path is found in both ways of writing (A-17)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import_text("a b c"); qda_code_add("Y"); qda_code_add(one_letter, parent = "Y"); qda_code(1, 2, start = 1, end = 1)
  path <- paste("Y /", two_characters)
  hits <- qda_query(all = path)
  expect_equal(nrow(hits), 1L)
  expect_no_error(qda_query_to_code(hits, paste(path, "/ New")))
  expect_equal(nrow(qda_codes()), 3)
  expect_identical(jellyqda:::.resolve_category(path, jellyqda:::.code_categories(), "code"), paste("Y /", one_letter))
})

test_that("in vivo assigns a code of an older project instead of refusing (ST-51)", {
  skip_on_cran()   # slow
  old_project(two_characters); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_source = 1L)
    session$setInputs(selection = list(start = 5L, end = 9L, text = one_letter)); session$setInputs(invivo = 1)
  })
  expect_equal(nrow(qda_codes()), 1); expect_equal(nrow(qda_codings()), 2)
})

test_that("survey: a question code from an older project is found in both spellings (A-16)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  question <- "Was macht U\u0308bung?"; file <- tempfile(fileext = ".csv")
  import <- function(rows) {
    writeLines(enc2utf8(c(paste0("id;", question), rows)), file, useBytes = TRUE)
    suppressWarnings(suppressMessages(qda_import_survey(file, text = question, id = "id", code_questions = TRUE)))
  }
  import("1;gut")
  # as 0.11.0 stored it: "U" + two dots
  DBI::dbExecute(jellyqda:::qda_con(), "UPDATE codes SET label = ? WHERE parent_id IS NOT NULL", params = list(question))
  expect_no_error(import(c("1;gut", "2;neu")))
  expect_equal(nrow(qda_codes()), 2L)
})

test_that("two cases cannot look the same, and both ways find the case (EN-37)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import_text("a b c")
  qda_case_add(two_characters)
  expect_identical(qda_cases()$name, one_letter)
  expect_error(qda_case_add(one_letter), "already exists")
  qda_case_add("Other"); expect_error(qda_case_update("Other", name = two_characters), "already exists")
  qda_case_set_var(two_characters, "age", "40"); expect_equal(qda_case_vars(one_letter)[["age"]], "40")
  # a case of an older version, stored with two characters
  DBI::dbExecute(qda_con(), "UPDATE cases SET name = ? WHERE id = 1", params = list(two_characters))
  expect_error(qda_case_add(one_letter), "already exists")
  qda_source_set_var(1, "person", one_letter)
  qda_cases_from_variable("person")
  expect_equal(nrow(qda_cases()), 2)
  expect_equal(nrow(qda_case_members(1)), 1); expect_equal(qda_case_vars(1)[["person"]], one_letter)
})

test_that("a document is found in both ways of writing its name (EN-37)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  import_as <- function(name, text) {
    file <- file.path(tempfile(), name); dir.create(dirname(file)); writeLines(text, file); qda_import(file)
  }
  expect_identical(import_as(paste0(two_characters, ".txt"), "one")$name, paste0(one_letter, ".txt"))
  expect_identical(import_as(paste0(one_letter, ".txt"), "two")$name, paste0(one_letter, " (2).txt"))
  DBI::dbExecute(qda_con(), "UPDATE sources SET name = ? WHERE id = 1", params = list(paste0(two_characters, ".txt")))
  for (name in c(one_letter, two_characters)) {
    expect_equal(jellyqda:::.resolve_source(paste0(name, ".txt"))$id, 1L)
  }
})

test_that("merge and comparison: cases and documents with the same letters belong together (EN-37)", {
  # two documents with the same text: only the name tells them apart
  project <- function(names, case) {
    path <- new_project()
    for (i in 1:2) DBI::dbExecute(qda_con(), "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES (?, 'txt', 'same text', '{}')",
                                  params = list(names[i]))
    qda_case_add("C"); DBI::dbExecute(qda_con(), "UPDATE cases SET name = ?", params = list(case)); path
  }
  other <- project(c("b.txt", two_characters), two_characters); qda_close()
  project(c(one_letter, "b.txt"), one_letter); on.exit(qda_close(), add = TRUE)
  result <- suppressMessages(qda_merge(other))
  expect_equal(result$already[result$what == "documents"], 2)
  expect_equal(nrow(qda_cases()), 1); expect_equal(nrow(qda_sources()), 2)
})
