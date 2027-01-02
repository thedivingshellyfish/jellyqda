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

test_that("question marks instead of a label send the paragraph to nobody (A-27)", {
  for (who in c("?:", "??:", "(?):", "[?]:", "**?**:", "[00:01:02] ??:", "(00:01:02) ?:", "??:\n")) {
    expect_equal(who_speaks("B1: One.", "Two.", paste(who, "Not B1."), "Still not B1.", "B3: Three."),
                 c("B1", "B1", "?", "?", "B3"), info = who)
  }
  expect_equal(who_speaks("B1: One.", "Really? Yes: so.", "What?", "(?)"), rep("B1", 4))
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
  # here the click was a step: undo, split, make the cases again
  qda_undo()
  expect_equal(nrow(qda_cases()), 0)
  qda_segment_split(1, 10)
  expect_warning(qda_cases_from_speakers(1, prefix = FALSE), class = "jellyqda_unknown_speaker")
  expect_equal(qda_case_members("B1")$text, "B1: One.")
})

# In: lines of a transcript. Out: a new project with this document and one case per speaker
project_with_cases <- function(lines, rule = "blankline") {
  new_project()
  f <- tempfile(fileext = ".txt"); writeLines(lines, f)
  suppressMessages(qda_import(f, segments = rule))
  suppressWarnings(qda_cases_from_speakers(1, prefix = FALSE))
}

test_that("after a split, a passage with the words of somebody else is named (EN-82)", {
  for (who in c("B2", "Mr Smith", "I")) {
    project_with_cases(c("B1: One.", paste0(who, ": Two."), "", "B3: Three."))
    qda_segments_set(1, "line")
    expect_warning(suppressWarnings(qda_cases_from_speakers(1, prefix = FALSE), "jellyqda_unknown_speaker"),
                   "B1 (\u201eB1: One.", fixed = TRUE, class = "jellyqda_speakers_within", info = who)
    member <- qda_case_members("B1")
    qda_case_unassign("B1", member = member$id[member$chars > 8])
    expect_no_warning(suppressWarnings(qda_cases_from_speakers(1, prefix = FALSE), "jellyqda_unknown_speaker"))
    expect_equal(qda_case_members("B1")$text, "B1: One.", info = who)
    qda_close()
  }
})

test_that("a paragraph without a label that changed its speaker is named, too (EN-82)", {
  project_with_cases(c("B1: One.", "B2: Two.", "", "Still B2.")); on.exit(qda_close(), add = TRUE)
  qda_segments_set(1, "speaker")
  expect_warning(qda_cases_from_speakers(1, prefix = FALSE), "Still B2.", fixed = TRUE, class = "jellyqda_speakers_within")
})

test_that("passages assigned by hand to the right case give no warning (EN-82)", {
  project_with_cases(c("B1: One.", "", "[B1]: Two.", "", "B2: Three.")); on.exit(qda_close(), add = TRUE)
  qda_case_assign("B1", 1, start = 11, end = 20)
  qda_case_add("All", sources = 1)
  expect_no_warning(suppressWarnings(qda_cases_from_speakers(1, prefix = FALSE), "jellyqda_unknown_speaker"))
})

test_that("no message about several speakers says to undo: there may be no step (EN-82)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines(c("Talk", "B1: One.", "", "B1: Two.", "B2: Three."), f)
  suppressMessages(qda_import(f, segments = "blankline"))
  said <- testthat::capture_warnings(qda_cases_from_speakers(1))
  expect_length(said, 2)
  expect_false(any(grepl("Strg+Z", said, fixed = TRUE)))
})

test_that("guests, abbreviations and the interviewer below a heading (EN-83)", {
  for (who in c("gast aus Bonn:", "guest from Bonn:")) {
    expect_equal(who_speaks("B1: One.", paste(who, "Not B1.")), c("B1", "?"), info = who)
  }
  for (words in c("etc.:", "bzw.:", "bspw.:", "vgl.:", "ggf.:", "evtl.:", "ca.:", "sog.:", "vs.:", "cf.:")) {
    expect_equal(who_speaks("B1: One.", paste(words, "so.")), c("B1", "B1"), info = words)
  }
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines(c("Talk", "I: A question?", "B1: One.", "", "I: Another?", "", "B1: Two."), f)
  suppressMessages(qda_import(f, segments = "blankline"))
  expect_warning(qda_cases_from_speakers(1), "Seg 1 (I, B1)", fixed = TRUE)
})

test_that("who leads the interview is no case, however the role is written (EN-79)", {
  for (who in c("Interviewende", "Interviewer_in", "Moderator", "Moderatorin", "moderatorin")) {
    new_project()
    f <- tempfile(fileext = ".txt"); writeLines(c(paste0(who, ": A question?"), "B1: One."), f)
    qda_import(f, segments = "speaker")
    qda_cases_from_speakers(1, prefix = FALSE)
    expect_equal(qda_cases()$name, "B1", info = who)
    qda_close()
  }
})

test_that("the warning does not say that the interviewer gets a case (EN-80)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  said <- within_of(c("I: A question?", "B1: One.", "", "B1: Two."), "blankline")
  expect_match(said, "Seg 1 (I, B1)", fixed = TRUE)
  expect_match(said, "oder an niemanden", fixed = TRUE)
  expect_equal(qda_case_members("B1")$text, "B1: Two.")
})

test_that("labels of the interviewer count in small and capital letters (EN-81)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines(c("INT: A question?", "B1: One.", "i: Another one?"), f)
  qda_import(f, segments = "speaker")
  qda_cases_from_speakers(1, prefix = FALSE)
  expect_equal(qda_cases()$name, "B1")
})

test_that("a long name with titles ends the turn before it (EN-81)", {
  expect_equal(who_speaks("B1: One.", "Prorektorin Prof. Dr. Anna Maria von Berg: Not B1.", "Still not B1."), c("B1", "?", "?"))
})

test_that("a sentence stays with its speaker, also if its first word was taken for a label (EN-81)", {
  expect_equal(who_speaks("Und: so.", "B1: One.", "Und dann sagte er: nein."), c("Und", "B1", "B1"))
})

test_that("with several documents, the warning names the document of the segment (EN-81)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  files <- file.path(tempfile(), c("group_a.txt", "group_b.txt")); dir.create(dirname(files[1]))
  writeLines("B1: One.", files[1]); writeLines(c("B2: Two.", "Mr Smith: Three."), files[2])
  qda_import(files, segments = "speaker")
  expect_warning(qda_cases_from_speakers(1:2), "group_b.txt, Seg 1 (B2, Mr Smith)", fixed = TRUE,
                 class = "jellyqda_speakers_within")
})

test_that("an abbreviation in small letters is a speaker, too (EN-78)", {
  for (who in c("int.:", "befr.:", "[unv.]:")) {
    expect_equal(who_speaks("B1: One.", paste(who, "Not B1."), "Still not B1.", "B3: Three."), c("B1", "?", "?", "B3"), info = who)
  }
  expect_equal(who_speaks("B1: One.", "anna m.: No.", "B1: Two.", "anna m.: No."), c("B1", "?", "B1", "?"))
  expect_equal(who_speaks("B1: One.", "usw.: so.", "z. B.: so.", "usw.: so."), rep("B1", 4))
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

test_that("somebody who was not recognised does not speak for the speaker before (ST-107)", {
  others <- c("?:", "???:", "(?):", "[?]:", "[00:03:10] ?:", "?:\n", "(unverst.):", "[unverst.]:", "unv.:", "int.:",
              "Stimme aus dem Off:", "Unbekannte Stimme aus Reihe 2:", "unknown voice:")
  for (who in others) {
    expect_equal(who_speaks("B1: One.", "Two.", paste(who, "Not B1."), "Still not B1.", "B3: Three."),
                 c("B1", "B1", "?", "?", "B3"), info = who)
  }
  expect_equal(who_speaks("B1: One.", "Really? 3: yes.", "(?)\nB2: Two.", "... and then: no.", "1990?"),
               c("B1", "B1", "B2", "B2", "B2"))
})

test_that("a label below a heading in the first segment is named, as it is in no case (ST-108)", {
  said_for <- function(lines) {
    new_project(); on.exit(qda_close(), add = TRUE)
    f <- tempfile(fileext = ".txt"); writeLines(lines, f); qda_import(f, segments = "blankline")
    said <- character()
    withCallingHandlers(qda_cases_from_speakers(1, prefix = FALSE),
      warning = function(w) { said <<- c(said, conditionMessage(w)); invokeRestart("muffleWarning") })
    said
  }
  said <- said_for(c("Interview, May 3", "B1: One.", "", "B2: Two."))
  expect_length(said, 1); expect_match(said, "Seg 1 (B1)", fixed = TRUE)
  said <- said_for(c("Group", "Anna: One.", "B3: Yes.", "", "Anna: Two."))
  expect_length(said, 1); expect_match(said, "Seg 1 (Anna, B3)", fixed = TRUE)
  expect_length(said_for(c("Interview", "Date: May 3", "Place: Bonn", "", "B1: One.")), 0)
  expect_length(said_for(c("Interview", "I: Question?", "", "I: Well?", "", "B1: One.")), 0)
  # somebody below the interviewer, and labels written in another way (ST-109)
  for (first in list(c("I: Question?", "Anna: One."), "[B1]: One.", "B1 (laughs): One.", "A: One.")) {
    said <- said_for(c("Interview", first, "", "B2: Two."))
    expect_length(said, 1)
    expect_match(said, sub(":.*", "", first[length(first)]), fixed = TRUE, info = first[1])
  }
})

test_that("a label with a question mark does not speak for the speaker before (ST-110)", {
  for (who in c("?:", "??:", "(?):", "B2?:", "(B2?):")) {   # no space after the colon
    expect_equal(who_speaks("B1: One.", paste0(who, "not B1."), "Still not B1.", "B3: Three."), c("B1", "?", "?", "B3"), info = who)
  }
  for (who in c("B1? B2?:", "B1?/B2?:", "? or B2:", "? oder B2:")) {
    expect_equal(who_speaks("B1: One.", paste(who, "Not B1."), "Still not B1.", "B3: Three."), c("B1", "?", "?", "B3"), info = who)
  }
  expect_equal(who_speaks("B1: One.", "Really? 3:yes.", "What? Or: no.", "Is it 10? 11: no."), rep("B1", 4))
})
