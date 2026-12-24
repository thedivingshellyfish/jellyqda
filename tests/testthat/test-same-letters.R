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
