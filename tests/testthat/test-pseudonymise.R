# Pseudonymisation at import (R/pseudonymise.R, qda_import(pseudonyms = ),
# qda_import_survey(pseudonyms = ))

test_that("key lists are read from vectors, lines and CSV; longest names first", {
  k <- qda_pseudonyms(c("Anna = [Person A]", "Anna Schmidt = [Person A]", "", "Hamburg=[City 1]"))
  expect_equal(names(k), c("Anna Schmidt", "Hamburg", "Anna"))
  expect_equal(unname(k[["Hamburg"]]), "[City 1]")
  f <- tempfile(fileext = ".csv")
  writeLines(enc2utf8(c("original;replacement", "M\u00fcller;[Person B]", "Ben;[Person C]")), f, useBytes = TRUE)
  k2 <- qda_pseudonyms(f)
  expect_equal(names(k2), c("M\u00fcller", "Ben"))
  expect_identical(qda_pseudonyms(k2), k2)                         # already a key list
  expect_equal(names(qda_pseudonyms(c("Ben" = "[P]"))), "Ben")
})

test_that("replacement: whole words, case, no chains, counts", {
  k <- qda_pseudonyms(c("Anna" = "[Anna-Ersatz]", "Ersatz" = "X", "Ina" = "[I]"))
  r <- jellyqda:::.pseudo_apply("Anna and Martina met Ina. ANNA left.", k)
  expect_equal(r$text, "[Anna-Ersatz] and Martina met [I]. ANNA left.")   # "Ersatz" inside a replacement stays
  expect_equal(unname(r$counts[c("Anna", "Ina")]), c(1L, 1L))
  ki <- qda_pseudonyms(c("Anna" = "[A]"), ignore_case = TRUE)
  expect_equal(jellyqda:::.pseudo_apply("ANNA, anna", ki)$text, "[A], [A]")
  kp <- qda_pseudonyms(c("Ann" = "[A]"), whole_word = FALSE)
  expect_equal(jellyqda:::.pseudo_apply("Anna", kp)$text, "[A]a")
})

test_that("pseudonymised import: text and name replaced, no original copy, no names in the project", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  f <- file.path(tempfile(), "interview_Anna_Schmidt.txt"); dir.create(dirname(f))
  writeLines(c("I: Anna Schmidt, how did you start in Hamburg?", "B: Anna is fine. I came from Hamburg with Ben."), f)
  key <- c("Anna Schmidt" = "[Person A]", "Anna" = "[Person A]", "Schmidt" = "[Person A]",
           "Hamburg" = "[City 1]", "Ben" = "[Person B]")
  prev <- qda_pseudonymise_preview(f, key)
  expect_equal(prev$n[prev$original == "Hamburg"], 2L)
  expect_equal(prev$n[prev$original == "Anna"], 2L)              # in the text + in the file name
  expect_message(imported <- qda_import(f, pseudonyms = key), "not copied")
  expect_match(imported$status, "pseudonymised \\(7 replacements\\)")
  s <- qda_sources()
  expect_equal(s$name, "interview_[Person A]_[Person A].txt")
  txt <- qda_source_segments(1)$text
  expect_false(any(grepl("Anna|Hamburg|Ben|Schmidt", txt)))
  expect_match(txt[1], "[Person A], how did you start in [City 1]", fixed = TRUE)
  expect_false(dir.exists(file.path(dirname(p), "originals")) && length(list.files(file.path(dirname(p), "originals"))) > 0)
  con <- DBI::dbConnect(RSQLite::SQLite(), p); on.exit(DBI::dbDisconnect(con), add = TRUE)
  all_text <- paste(unlist(lapply(DBI::dbListTables(con), function(t) DBI::dbGetQuery(con, sprintf("SELECT * FROM %s", t)))), collapse = " ")
  expect_false(grepl("Anna|Hamburg|Schmidt", all_text))          # not in any table, not in the audit trail
})

test_that("pseudonymised survey import", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- file.path(tempfile(), "survey.csv"); dir.create(dirname(f))
  writeLines(c("id,answer,city", "Anna,My colleague Ben helped me a lot in the first weeks.,Hamburg",
               "Ben,Nothing to add really. Anna knows more than I do.,Kiel"), f)
  qda_import_survey(f, text = "answer", vars = "city", id = "id",
                    pseudonyms = c("Anna" = "[P1]", "Ben" = "[P2]", "Hamburg" = "[City 1]"))
  s <- qda_sources()
  expect_equal(s$name, c("survey_[P1]", "survey_[P2]"))
  expect_match(qda_source_segments(1)$text, "My colleague [P2] helped", fixed = TRUE)
  expect_equal(qda_source_vars(1)[["city"]], "[City 1]")
  expect_equal(length(list.files(file.path(dirname(project_path()), "originals"))), 0L)
})

test_that("a key list that cannot be read stops the import before anything is stored (RV-1)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  f <- file.path(tempfile(), "interview.txt"); dir.create(dirname(f)); writeLines("Anna lives in Kiel.", f)
  s <- file.path(dirname(f), "survey.csv"); writeLines(c("id,answer", "1,Anna helped me a lot in the first weeks."), s)
  bad_lists <- list("missing.csv", character(), "", c("Kiel = [City]", "Anna [Person A]"), " = [Person A]")
  for (key in bad_lists) {
    expect_error(qda_import(f, pseudonyms = key), "Zuordnungsliste")
    expect_error(qda_import_survey(s, text = "answer", id = "id", pseudonyms = key), "Zuordnungsliste")
  }
  expect_equal(nrow(qda_sources()), 0L)
  expect_false(dir.exists(file.path(dirname(p), "originals")))
})

test_that("survey: file name, questions and variable names are replaced everywhere (RV-2)", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  s <- file.path(tempfile(), "Anna.csv"); dir.create(dirname(s))
  writeLines(c("id,What did Anna say?,Team Anna,Team Ben", "P1,It went well at work for all of us.,yes,no"), s)
  qda_import_survey(s, text = "What did Anna say?", id = "id", vars = c("Team Anna", "Team Ben"), code_questions = TRUE,
                    pseudonyms = c("Anna" = "[P]", "Ben" = "[P]"))
  expect_equal(qda_sources()$name, "[P]_P1")
  expect_equal(qda_source_vars(1), c("Team [P]" = "yes", "Team [P] 1" = "no"))   # both variables stay apart
  tables <- lapply(DBI::dbListTables(qda_con()), function(table) DBI::dbReadTable(qda_con(), table))
  expect_false(grepl("Anna|Ben", paste(unlist(tables), collapse = " ")))
})

test_that("app: an unreadable line keeps the dialog's list off and says so (RV-1)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(pseudo_text = "Anna [Person A]", pseudo_word = TRUE, pseudo_case = FALSE)
    expect_match(as.character(output$pseudo_preview$html), "Original = Ersatz")
    session$setInputs(pseudo_ok = 1)
    expect_null(rv$pseudo); expect_equal(rv$pseudo_lines, "")      # not taken over
    session$setInputs(pseudo_text = "Anna = [Person A]"); session$setInputs(pseudo_ok = 2)
    expect_equal(names(rv$pseudo), "Anna")
  })
})

# In: the bytes of a key list. Out: the path of a CSV file with them.
key_file <- function(bytes) { f <- tempfile(fileext = ".csv"); writeBin(bytes, f); f }

test_that("key lists in the encodings Excel writes are read correctly", {
  expected <- c("M\u00fcller", "Anna")
  text <- "M\u00fcller;[P]\r\nAnna;[Q]\r\n"                  # no header: a byte order mark would stick to the name
  as_bytes <- function(encoding) iconv(text, "UTF-8", encoding, toRaw = TRUE)[[1]]
  expect_silent(plain <- qda_pseudonyms(key_file(as_bytes("UTF-8"))))
  expect_silent(marked <- qda_pseudonyms(key_file(c(as.raw(c(0xef, 0xbb, 0xbf)), as_bytes("UTF-8")))))
  expect_silent(utf16 <- qda_pseudonyms(key_file(c(as.raw(c(0xff, 0xfe)), as_bytes("UTF-16LE")))))
  expect_warning(windows <- qda_pseudonyms(key_file(as_bytes("windows-1252"))), "M\u00fcller")
  for (key in list(plain, marked, utf16, windows)) {
    expect_equal(names(key), expected); expect_equal(unname(c(key)), c("[P]", "[Q]"), ignore_attr = TRUE)
  }
  # these bytes do not exist in Windows-1252; the same answer on every system
  # (iconv() on Windows accepts them)
  for (byte in c(0x81, 0x8d, 0x8f, 0x90, 0x9d)) {
    expect_error(qda_pseudonyms(key_file(c(charToRaw("M"), as.raw(byte), charToRaw("ller;[P]\n")))), "nicht lesbar",
                 info = sprintf("byte 0x%x", as.integer(byte)))
  }
})

test_that("a missing key file with = in its path stops the import, an existing one is read", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".txt"); writeLines("Anna lives in Kiel.", f)
  folder <- file.path(tempfile(), "a=b"); key <- file.path(folder, "key.csv")
  expect_error(qda_import(f, pseudonyms = key), "Zuordnungsliste")
  expect_equal(nrow(qda_sources()), 0L)
  dir.create(folder, recursive = TRUE); writeLines("Anna,[P]", key)
  qda_import(f, pseudonyms = key)
  expect_match(DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text, "^\\[P\\] lives")
})

test_that("umlauts written as two characters (Mac) are replaced everywhere", {
  new_project(); on.exit(qda_close(), add = TRUE)
  name <- stringi::stri_trans_nfd("M\u00fcller"); key <- c("M\u00fcller" = "[P]")
  folder <- tempfile(); dir.create(folder)
  # the names are given as arguments: some file systems change them
  f <- file.path(folder, "f.txt"); writeLines(paste(name, "lives in Kiel."), f, useBytes = TRUE)
  qda_import(f, names = paste0(name, ".txt"), pseudonyms = key)
  question <- paste0("What did ", name, " say?"); variable <- paste("Team", name)
  s <- file.path(folder, "s.csv")
  writeLines(c(paste("id", question, variable, sep = ","),
               paste(name, paste(name, "helped me a lot in the first weeks."), name, sep = ",")), s, useBytes = TRUE)
  qda_import_survey(s, text = question, id = "id", vars = variable, name = paste0(name, ".csv"),
                    code_questions = TRUE, pseudonyms = key)
  expect_equal(qda_sources()$name, c("[P].txt", "[P]_[P]"))
  tables <- lapply(DBI::dbListTables(qda_con()), function(table) DBI::dbReadTable(qda_con(), table))
  expect_false(grepl("ller", paste(unlist(tables), collapse = " ")))
})

test_that("app: a key list in Windows encoding is loaded into the dialog", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- key_file(iconv("M\u00fcller;[P]\n", "UTF-8", "windows-1252", toRaw = TRUE)[[1]])
  loaded <- NULL
  testthat::local_mocked_bindings(updateTextAreaInput = function(session, inputId, value, ...) loaded <<- value,
                                  .package = "shiny")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    expect_silent(session$setInputs(pseudo_file = list(name = "key.csv", datapath = f)))
  })
  expect_equal(loaded, "M\u00fcller = [P]")
})

test_that("app: messages stand in the dialog, red only after Apply", {
  new_project(); on.exit(qda_close(), add = TRUE)
  windows <- key_file(iconv("M\u00fcller;[P]\n", "UTF-8", "windows-1252", toRaw = TRUE)[[1]])
  one_column <- key_file(charToRaw("Anna\n"))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    preview <- function() as.character(output$pseudo_preview$html)
    session$setInputs(pseudo_btn = 1, pseudo_word = TRUE, pseudo_case = FALSE, pseudo_text = "Anna = [P]\n\nBe")
    expect_match(preview(), "Zeile 3"); expect_no_match(preview(), "error")
    session$setInputs(pseudo_ok = 1)
    expect_match(preview(), "jq-note error"); expect_null(rv$pseudo)
    session$setInputs(pseudo_file = list(name = "key.csv", datapath = windows))
    expect_match(as.character(output$pseudo_note$html), "jq-note warn.*Windows-1252")
    session$setInputs(pseudo_file = list(name = "key.csv", datapath = one_column))
    expect_match(as.character(output$pseudo_note$html), "jq-note error")
    session$setInputs(pseudo_btn = 2); expect_null(output$pseudo_note$html)          # opened again: gone
    # typed text is never read as a file, "=" and a file ending in the replacement are fine
    session$setInputs(pseudo_text = "Anna = liste.csv"); session$setInputs(pseudo_ok = 2)
    expect_equal(c(rv$pseudo), c(Anna = "liste.csv"), ignore_attr = c("jq_pseudonyms", "whole_word", "ignore_case"))
  })
})
