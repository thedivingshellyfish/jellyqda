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

test_that("a word or phrase that runs over the end of a line is found and counted (A-31)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt")
  text <- enc2utf8(paste0("Die Arbeits-\n  belastung ist hoch. Die Arbeitsbelastung bleibt. Eine E-\nMail an die Team\n",
                          "leitung. Vor-\nund Nachteile im Team\n\nLeitung: ja. Die Arbeits\u00ad\nbelastung."))
  writeLines(text, file, useBytes = TRUE)
  qda_import(file)
  hits <- qda_kwic("arbeitsbelastung")
  expect_equal(nrow(hits), 3)
  expect_equal(substring(text, hits$start, hits$end), hits$match)
  expect_equal(nrow(qda_kwic("E-Mail")), 1)
  expect_equal(nrow(qda_kwic("Team Leitung")), 1)   # over one line break, not into the next paragraph
  words <- qda_words(stopwords = FALSE)
  expect_equal(words$n[words$word == "arbeitsbelastung"], 3L)
  expect_true(all(c("e-mail", "vor", "und") %in% words$word))
  expect_false(any(c("arbeits", "belastung", "vorund") %in% words$word))
  qda_code_add("Load")
  expect_equal(nrow(qda_autocode("Arbeitsbelastung", "Load")), 3)
})

test_that("\"Ma\u00dfe\" does not find \"Masse\" (A-33)", {
  for (whole_word in c(TRUE, FALSE)) {
    hits <- jellyqda:::.find_all("Masse und Ma\u00dfe", "ma\u00dfe", whole_word = whole_word)
    expect_equal(hits[, 1], 11, ignore_attr = TRUE)
  }
})

test_that("a role with a number or letter behind it goes to nobody (A-32)", {
  for (who in c("m\u00e4nnliche Person 2:", "female respondent 2:", "weibliche Stimme B:")) {
    turns <- jellyqda:::.turns_of(c("B1: One.", paste(who, "Not B1."), "Still not B1.", "B3: Three."))
    expect_equal(turns$speaker, c("B1", NA, NA, "B3"), info = who)
  }
})

test_that("qda_export() writes what is named next to \"all\" (F-38)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  written <- qda_export(c("all", "qdpx"), tempfile(), report_documents = FALSE)
  expect_true(all(c("segments", "codings", "codebook", "audit", "report", "qdpx") %in% written$what))
})
