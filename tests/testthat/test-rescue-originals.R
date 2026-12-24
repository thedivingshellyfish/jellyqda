# Regression test for the stress test of 2026-12-24, 5th run (ST-44).

test_that("a rescued project does not take over originals of another project (ST-44)", {
  original <- function(text) { f <- file.path(tempfile(), "interview.txt"); dir.create(dirname(f)); writeLines(text, f); f }
  other <- dirname(new_project()); qda_import(original("other project")); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(original("my interview"))
  expect_error(qda_rescue(file.path(other, "mine.jellyqda")), "interview.txt")
  expect_false(file.exists(file.path(other, "mine.jellyqda")))
  expect_no_error(qda_code_add("A"))   # the project is still open
})
