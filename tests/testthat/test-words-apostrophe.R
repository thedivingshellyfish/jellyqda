# jellyqda :: test-words-apostrophe.R -- curved apostrophes in word frequencies (A-20)

test_that("words with a curved apostrophe count like those with a straight one (A-20)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- file.path(project_dir(), "word.txt")
  writeLines(enc2utf8("P: I don\u2019t know, she didn\u2019t say. The nurse\u2019s shift, the nurse's break."), file, useBytes = TRUE)
  qda_import(file)
  words <- qda_words()
  expect_false(any(c("don", "didn", "don't") %in% words$word))
  expect_equal(words$n[words$word == "nurse's"], 2L)
  expect_false("nurse's" %in% qda_words(stopwords = "nurse\u2019s")$word)
})

test_that("the searches find a word with both apostrophes, at the right place (A-20)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- file.path(project_dir(), "word.txt")
  writeLines(enc2utf8("P: The nurse\u2019s shift, the nurse's break."), file, useBytes = TRUE)
  qda_import(file); qda_code_add("A")
  # a click on "nurse's" in the word frequencies opens this
  for (term in c("nurse's", "nurse\u2019s")) {
    hits <- qda_kwic(term)
    expect_equal(hits$match, c("nurse\u2019s", "nurse's"))
    expect_equal(hits$start, c(8L, 27L))
  }
  qda_autocode("nurse's", "A")
  expect_equal(nrow(qda_codings()), 2)
})
