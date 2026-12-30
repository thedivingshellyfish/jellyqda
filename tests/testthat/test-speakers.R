# Who speaks in a segment? (R/speakers.R) The cases themselves: test-cases.R

# In: segment texts. Out: who gets each of them, "?" if it is not clear, NA before the first turn
who_speaks <- function(...) {
  turns <- jellyqda:::.turns_of(c(...))
  ifelse(is.na(turns$unknown), turns$speaker, "?")
}

test_that("no way to write a speaker sends the paragraph to the speaker before (ST-106)", {
  others <- c("Interviewer(in):", "Sch\u00fcler/innen:", "Befragte*r 2:", "{B2}:", "<B2>:", "B2?:", "B2\u202f:", "b2 :",
              "B2\uff1a", "Interviewer:Und", "Anna:\u201eJa\u201c", "B2:(laughs)", "B2:20", "{00:03:10} I:", "<00:03:10> I:",
              "[00:03:10 --> 00:03:12] I:", "- B2:", "\u2022 B2:", "12 B2:", "(12) B2:", "B2 laughs:", "B3 lacht laut:",
              "Person mit Hut:", "mr smith:", "Sozialp\u00e4dagogische-Familienhelferin-Nord:")
  for (who in others) {
    expect_equal(who_speaks("B1: One.", "Two.", paste(who, "Not B1."), "Still not B1.", "B3: Three."),
                 c("B1", "B1", "?", "?", "B3"), info = who)
  }
})

test_that("a label alone in its line, or below a time, is a label", {
  expect_equal(who_speaks("B1: One.", "B2:\nTwo.", "Three.", "[00:00:05]\nB3: Four."), c("B1", "B2", "B2", "B3"))
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines(c("B1:", "One.", "", "B2:", "Two."), f)
  qda_import(f, segments = "speaker")
  expect_silent(qda_cases_from_speakers(1, prefix = FALSE))
  expect_equal(qda_case_members("B1")$text, "B1:\nOne.")
  expect_equal(qda_case_members("B2")$text, "B2:\nTwo.")
})

test_that("the beginning of a sentence is no speaker, also if it comes again (EN-73)", {
  sentences <- c("Und dann sagte er: nein.", "Und dann sagte er: ja.", "Zum Beispiel: so.", "Z.B.: so.", "z.B.: so.",
                 "Das hei\u00dft: nein.", "\u201eAnna: komm her\u201c, sagte sie.", "Um 10:30 los.", "12:30", "Es stand 3:1.",
                 "Siehe https://example.org: gut.", "I would say: no.", "Man sagt ja: so ist es.",
                 "Es gab drei Punkte: A, B, C.", "Was ich sagen will: nichts.", "", "(laughs)")
  expect_equal(who_speaks("Anna: One.", "B1: Two.", sentences), c("Anna", rep("B1", length(sentences) + 1)))
})

test_that("if only some turns have a time stamp, the others count as well (A-24)", {
  expect_equal(who_speaks("Project: Care", "Date: May", "[00:00:01] I: A?", "B1: One.", "B2: Two.", "[00:05:00] I: B?", "B1: Three."),
               c("?", "?", "I", "B1", "B2", "I", "B1"))
  expect_equal(who_speaks("B1: Hello.", "[00:00:01] I: A?", "[00:00:09] B2: One.", "B1: Two."), c("B1", "I", "B2", "B1"))
})

test_that("a very long or odd text does not stop or slow down the search for speakers", {
  odd <- c(strrep("A", 3e5), strrep("Ab ", 1e5), paste0(strrep(" \n", 1e5), "x"), strrep("*[(", 1e5), strrep("a:", 1e5),
           strrep("00:01:02 ", 3e4), paste0(strrep("A/a", 30), ":"))
  time <- system.time(found <- jellyqda:::.turns_of(c("B1: One.", odd, "B2: Two.")))[["elapsed"]]
  expect_equal(found$speaker[c(1, 9)], c("B1", "B2"))
  expect_lt(time, 20)
})

# In: a text, its rule for segments. Out: warnings about segments with several speakers
within_of <- function(lines, rule = "speaker") {
  f <- tempfile(fileext = ".txt"); writeLines(lines, f)
  id <- suppressMessages(qda_import(f, segments = rule))$id
  said <- character()
  withCallingHandlers(qda_cases_from_speakers(id, prefix = FALSE),
    jellyqda_speakers_within = function(w) { said <<- c(said, conditionMessage(w)); invokeRestart("muffleWarning") })
  said
}

test_that("a segment with several speakers goes to the first one, with a warning (EN-77)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  said <- within_of(c("B1: One.", "Mr Smith: Two.", "B3: Three."))
  expect_length(said, 1)
  expect_match(said, "Seg 1 (B1, Mr Smith)", fixed = TRUE)
  expect_equal(qda_case_members("B1")$text, "B1: One.\nMr Smith: Two.")
  # what the warning says to do: undo, split, make the cases again
  qda_undo()
  expect_equal(nrow(qda_cases()), 0)
  qda_segment_split(1, 10)
  expect_warning(qda_cases_from_speakers(1, prefix = FALSE), class = "jellyqda_unknown_speaker")
  expect_equal(qda_case_members("B1")$text, "B1: One.")
})

test_that("segments by empty lines hold several speakers more often (EN-77)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  said <- within_of(c("B1: One.", "B2: Two.", "", "I: Three?", "B2: Four."), "blankline")
  expect_match(said, "Seg 1 (B1, B2); Seg 2 (I, B2)", fixed = TRUE)
})

test_that("with time stamps, a speaker without one is found further down in a segment, too (EN-77)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  said <- within_of(c("[00:00:01] I: A?", "B1: Yes.", "", "[00:00:09] B2: No.", "Anna: Yes.", "", "[00:00:20] B2: So.", "Anna: Oh."))
  expect_match(said, "Seg 1 (I, B1); Seg 2 (B2, Anna); Seg 3 (B2, Anna)", fixed = TRUE)
})

test_that("one speaker per segment, and a heading or topic in it, gives no warning (EN-77)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  expect_length(within_of(c("B1: One.", "And then he said: no.", "B1: Two."), "blankline"), 0)
  expect_length(within_of(c("Interview 3", "Project: Care", "[00:00:01] I: A?", "[00:00:05] B2: One.", "Topic: work")), 0)
})

test_that("the app shows both warnings and still makes the cases (EN-77)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines(c("B1: One.", "Mr Smith: Two.", "", "[B2]: Three."), f)
  qda_import(f, segments = "speaker")
  said <- character()
  local_mocked_bindings(showNotification = function(ui, ...) said <<- c(said, as.character(ui)), .package = "shiny")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    rv$src <- 1L
    session$setInputs(case_speakers_btn = 1)
  })
  expect_length(grep("Seg 1 (B1, Mr Smith)", said, fixed = TRUE), 1)
  expect_length(grep("[B2]", said, fixed = TRUE), 1)
  expect_equal(qda_cases()$passages, 1L)
})
