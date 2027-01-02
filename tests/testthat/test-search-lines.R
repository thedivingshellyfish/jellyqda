# Search terms in PDFs with wide spacing: an empty line after every line (EN-84)

places <- function(text, term, ...) {
  found <- jellyqda:::.find_all(text, term, ...)
  if (nrow(found)) substring(text, found[, 1], found[, 2]) else character()
}

test_that("a term that runs over an empty line is found, coded and counted (EN-84)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt")
  writeLines(enc2utf8("B1: Without social\n\nwork it fails, the workl-\n\noad is\n\nhigh. Social work, a work\u00ad\n\nload."),
             file, useBytes = TRUE)
  suppressMessages(qda_import(file))
  expect_equal(qda_kwic("social work")$match, c("social\n\nwork", "Social work"))
  expect_equal(nrow(qda_kwic("workload")), 2)
  words <- qda_words(stopwords = FALSE)
  expect_equal(words$n[words$word == "workload"], 2L)
  qda_code_add("Work")
  expect_equal(nrow(qda_autocode("social work", "Work")), 2)
})

test_that("a term does not run into the turn of somebody else or over the end of a sentence (EN-84)", {
  expect_length(places("We are a team\n\nLeader: yes.", "team leader"), 0)
  expect_length(places("It is social.\n\nWork is hard.", "social work"), 0)
  expect_length(places("work\n\nload, work load", "workload"), 0)
})

test_that("a hyphen also is the one Word does not break (EN-84)", {
  expect_length(places("An e-mail, an e\u2011mail, an e-\n\nmail, an e mail", "e-mail", whole_word = TRUE), 3)
})

test_that("many lines without words do not stop the search (EN-84)", {
  for (line in c("\n", " \n", "\u00ad\n", "-\n", "\u00a0\n\u00ad")) {
    text <- paste0("a", strrep(line, 3000), "x")
    for (term in c("ab", "a b", "a-b")) {
      expect_lt(system.time(places(text, term))[["elapsed"]], 2)
    }
  }
})

test_that("a space is never a hit of no length (EN-84)", {
  found <- jellyqda:::.find_all("a\nb c \ufb01", " ", whole_word = TRUE)
  expect_true(all(found[, 1] <= found[, 2]))
  expect_length(places("x\nb", "x ", whole_word = TRUE), 0)   # as in "x b"
  expect_length(places("x b", "x ", whole_word = TRUE), 0)
})
