# jellyqda :: test-words-sharp-s.R -- a sharp s is not "ss" in a search (ST-111)

test_that("a word with a sharp s does not find the word with ss (ST-111)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  plain <- "Die Masse kam. Die Ma\u00dfe stimmen. MASSE."
  for (text in c(plain, paste(plain, "Arbeits\u00adzeit"))) {   # with and without an invisible character
    file <- tempfile(fileext = ".txt"); writeLines(enc2utf8(text), file, useBytes = TRUE); qda_import(file)
  }
  for (whole_word in c(TRUE, FALSE)) {
    expect_equal(qda_kwic("Ma\u00dfe", whole_word = whole_word)$match, rep("Ma\u00dfe", 2))
    expect_equal(qda_kwic("masse", whole_word = whole_word)$match, rep(c("Masse", "MASSE"), 2))
  }
  words <- qda_words()
  expect_equal(words$n[match(c("ma\u00dfe", "masse"), words$word)], c(2L, 4L))   # the same numbers
  qda_code_add("Measures")
  expect_equal(nrow(qda_autocode("Ma\u00dfe", "Measures")), 2)
})

test_that("a whole word can hold any character (ST-111)", {
  find <- function(text, term, ...) jellyqda:::.find_all(text, term, ...)[, 1]
  for (term in c("(so)", "a.b", "[x]", "x^2", "a-b", "a\\b", "c#", "#1", "a b", "\U0001f600")) {
    expect_equal(unname(find(paste("y", term, "y"), term, whole_word = TRUE)), 3L, info = term)
  }
  expect_length(find("Ma\u00dfe", "ma\u00dfe", ignore_case = FALSE, whole_word = TRUE), 0)
  expect_length(find("Ma\u00dfe", "Ma\u00df", whole_word = TRUE), 0)
})

test_that("many soft hyphens below each other do not stop the search", {
  text <- paste0("a", strrep("\u00ad\n", 28), "x")
  expect_lt(system.time(hits <- jellyqda:::.find_all(text, "ab"))[["elapsed"]], 5)
  expect_length(hits, 0)
  expect_equal(nrow(jellyqda:::.find_all("Arbeits\u00ad\nbelastung", "Arbeitsbelastung")), 1)
})
