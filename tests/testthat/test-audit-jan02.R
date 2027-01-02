# Findings of the audit of 2 January 2027: speakers, words with invisible characters

test_that("a voice described in two or more words goes to nobody (A-29)", {
  speakers_with <- function(who) {
    jellyqda:::.turns_of(c("B1: One.", paste(who, "Not B1."), "Still not B1.", "B3: Three."))$speaker
  }
  for (who in c("weibliche Stimme:", "eine Frau:", "zweiter Interviewer:", "aus dem Publikum:",
                "Zwischenruf aus dem Publikum:", "male voice:", "Unidentified speaker:", "tn 3:", "n.n.:",
                "ein Mann:", "mann 2:", "a man:", "another man:", "a woman:", "woman at the back:")) {
    expect_equal(speakers_with(who), c("B1", NA, NA, "B3"), info = who)
  }
  for (start in c("Und dann sagte meine Frau:", "z.B.:", "v.a.:", "Ich dachte nur:", "Hier sagt man:")) {
    expect_equal(speakers_with(start), c("B1", "B1", "B1", "B3"), info = start)
  }
})

test_that("a soft hyphen does not hide a word from search and word count (A-30)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt")
  text <- enc2utf8("Die Arbeits\u00adbelastung ist hoch. Die Arbeitsbelastung bleibt (so\u200b).")
  writeLines(text, file, useBytes = TRUE)
  qda_import(file)
  words <- qda_words()
  expect_equal(words$n[words$word == "arbeitsbelastung"], 2L)
  expect_false(any(c("arbeits", "belastung") %in% words$word))
  hits <- qda_kwic("arbeitsbelastung")
  expect_equal(hits$match, c("Arbeits\u00adbelastung", "Arbeitsbelastung"))
  expect_equal(substring(text, hits$start, hits$end), hits$match)
  expect_equal(nrow(qda_kwic("Arbeits")), 0)
  expect_equal(nrow(qda_kwic("belastung")), 0)
  expect_equal(nrow(qda_kwic("(so)", whole_word = FALSE)), 1)
  qda_code_add("Load")
  expect_equal(nrow(qda_autocode("Arbeitsbelastung", "Load")), 2)
})
