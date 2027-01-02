# PDFs can write "fi", "ff", "ffl" ... as one sign (T-253, T-254)

test_that("a word is found and counted if the text writes \"fi\" as one sign", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt")
  text <- "Wir \ufb01nden es, sie finden es. O\ufb03ziell, o\ufb00iziell, offi\u00adziell. Die Ho\ufb00-\nnung."
  writeLines(enc2utf8(text), file, useBytes = TRUE)
  suppressMessages(qda_import(file))
  for (whole_word in c(TRUE, FALSE)) {
    for (term in c("finden", "\ufb01nden")) {
      hits <- qda_kwic(term, whole_word = whole_word)
      expect_equal(hits$match, c("\ufb01nden", "finden"), info = term)
      expect_equal(substring(text, hits$start, hits$end), hits$match)
    }
    expect_equal(qda_kwic("OFFIZIELL", whole_word = whole_word)$match,
                 c("O\ufb03ziell", "o\ufb00iziell", "offi\u00adziell"))
    expect_equal(qda_kwic("Hoffnung", whole_word = whole_word)$match, "Ho\ufb00-\nnung")
  }
  words <- qda_words(stopwords = FALSE)
  expect_equal(words$n[match(c("finden", "offiziell", "hoffnung"), words$word)], c(2L, 3L, 1L))
  qda_code_add("Find")
  expect_equal(nrow(qda_autocode("finden", "Find")), 2)
})

test_that("a hit inside such a sign is the whole sign, and only once", {
  places <- function(text, term, ...) unname(jellyqda:::.find_all(text, term, ...))
  expect_equal(places("a \ufb00 b", "f"), cbind(3L, 3L))
  expect_equal(places("\U0001F642 \ufb01nden", "inden"), cbind(3L, 7L))
  expect_equal(nrow(places("\ufb01nden", "inden", whole_word = TRUE)), 0)
  expect_equal(nrow(places("\ufb01nden", "Finden", ignore_case = FALSE)), 0)
})
