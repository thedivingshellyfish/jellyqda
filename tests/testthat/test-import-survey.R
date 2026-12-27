# Survey import (R/import_survey.R, R/app_server_survey.R)

survey_file <- function() ext("survey_demo.csv")

test_that("qda_survey_columns() suggests id, open answers, variables, ignore", {
  r <- qda_survey_columns(survey_file())
  role <- stats::setNames(r$role, r$column)
  expect_equal(unname(role["respondent"]), "id")
  expect_equal(unname(role["submitted"]), "ignore")                 # one value per row
  expect_equal(sum(r$role == "text"), 3L)
  expect_true(all(c("age_group", "field_of_study", "semester") %in% r$column[r$role == "variable"]))
  expect_equal(attr(r, "rows"), 12L)
})

test_that("import: one document per respondent, one segment per answer, variables", {
  new_project(); on.exit(qda_close(), add = TRUE)
  imported <- qda_import_survey(survey_file())
  expect_equal(nrow(imported), 11L); expect_equal(attr(imported, "skipped"), 1L)   # DEMO_11 answered nothing
  expect_true(all(imported$format == "survey"))
  expect_equal(imported$name[1], "survey_demo_DEMO_01")
  s <- qda_source_segments(1)
  expect_true(nrow(s) >= 2)
  expect_match(s$text[1], "^Why did you choose your field of study\\?\n")
  v <- qda_source_vars(1)
  expect_true(all(c("age_group", "field_of_study", "semester") %in% names(v)))
  expect_false("submitted" %in% names(v))
  expect_true(file.exists(file.path(project_dir(), "originals", "survey_demo.csv")))
  again <- qda_import_survey(survey_file())                               # nothing twice
  expect_equal(nrow(again), 0L); expect_equal(attr(again, "skipped"), 12L)
})

test_that("pre-coding by question marks exactly the answers (umlauts, line breaks)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  f <- tempfile(fileext = ".csv")
  writeLines(enc2utf8(c("id;gruppe;Was belastet Sie im Studium?;Was würde helfen?",
                        "a1;A;\"Prüfungen übereinander,\r\n\r\nund Nächte ohne Schlaf.\";Mehr Zeit",
                        "a2;B;;Ruhige Lernräume im Gebäude",
                        "a3;A;Gruppenarbeit mit Leuten, die nichts beitragen und spät antworten;")), f, useBytes = TRUE)
  imported <- qda_import_survey(f, text = c("Was belastet Sie im Studium?", "Was würde helfen?"),
                           vars = "gruppe", id = "id", code_questions = TRUE, prefix = "s")
  expect_equal(imported$name, c("s_a1", "s_a2", "s_a3"))
  cd <- qda_codings()
  expect_equal(nrow(cd), 4L)
  expect_true(all(cd$text %in% c("Prüfungen übereinander,\nund Nächte ohne Schlaf.", "Mehr Zeit",
                                  "Ruhige Lernräume im Gebäude",
                                  "Gruppenarbeit mit Leuten, die nichts beitragen und spät antworten")))
  sub <- qda_codes()$path[grepl(" / ", qda_codes()$path, fixed = TRUE)]
  expect_equal(length(sub), 2L); expect_true(all(grepl("^(Fragen|Questions) / ", sub)))
  expect_equal(qda_source_vars("s_a2")[["gruppe"]], "B")
  # the coded answers can be queried by question and group
  q <- qda_query(all = "Was belastet Sie im Studium?", vars = list(gruppe = "A"))
  expect_equal(sort(q$source), c("s_a1", "s_a3"))
  qda_undo()                                                         # codings by question: one step
  expect_equal(nrow(qda_codings()), 0L)
})

test_that("Excel files (with readxl) and errors", {
  new_project(); on.exit(qda_close(), add = TRUE)
  skip_if_not_installed("writexl"); skip_if_not_installed("readxl")
  x <- tempfile(fileext = ".xlsx")
  writexl::write_xlsx(utils::read.csv(survey_file(), check.names = FALSE, colClasses = "character"), x)
  imported <- qda_import_survey(x, prefix = "xl")
  expect_equal(nrow(imported), 11L)
  expect_error(qda_import_survey(survey_file(), text = "gibt es nicht"), "not in the survey")
  bad <- tempfile(fileext = ".sav"); writeLines("x", bad)
  expect_error(qda_survey_columns(bad), "Unsupported")
})

test_that("app: survey dialog suggests roles, previews and imports", {
  skip_on_cran()   # slow
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  as_html <- function(x) htmltools::renderTags(x)$html
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(survey_btn = 1)
    session$setInputs(survey_file = data.frame(name = "survey_demo.csv", size = 1, type = "", datapath = survey_file(),
                                               stringsAsFactors = FALSE))
    setup <- as_html(output$survey_setup)
    expect_true(grepl("12 Personen", setup, fixed = TRUE))
    session$setInputs(survey_id = "respondent", survey_text = c("Why did you choose your field of study?"),
                      survey_vars = "field_of_study", survey_code = TRUE, survey_prefix = "web")
    expect_true(grepl("web_DEMO_01", as_html(output$survey_preview), fixed = TRUE))
    session$setInputs(survey_go = 1)
    expect_equal(nrow(qda_sources()), 11L)
    expect_equal(qda_sources()$name[1], "web_DEMO_01")
    expect_true(nrow(qda_codings()) > 0)
  })
})

# --- fixtures: fictional exports of the survey "Studium und Stress" -------
# (data-raw/make_survey_fixtures.R; one per tool / format)

fx <- function(f) test_path("fixtures", "surveys", f)
roles_of <- function(f) { r <- qda_survey_columns(fx(f)); stats::setNames(r$role, r$column) }

test_that("SoSci Survey CSV: BOM, semicolon, -9 and a rarely answered comment field", {
  r <- roles_of("sosci_de.csv")
  expect_equal(names(r)[1], "CASE")                      # BOM not part of the name
  expect_equal(unname(r["CASE"]), "id")
  expect_equal(names(r)[r == "text"], c("A101_01", "A102_01", "A103_01", "A104_01"))
  expect_equal(names(r)[r == "variable"], c("SD01", "SD02"))
  new_project()
  x <- qda_import_survey(fx("sosci_de.csv"))
  expect_equal(nrow(x), 12L)
  txt <- paste(DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text, collapse = "\n")
  expect_false(grepl("-9", txt, fixed = TRUE))           # "no answer" left out
  expect_true(grepl("\u00f6", txt))                       # umlauts intact
})

test_that("LimeSurvey CSV: 'other' text field and N/A", {
  r <- roles_of("limesurvey_en.csv")
  expect_equal(unname(r[c("id", "G01Q01", "G01Q02", "G01Q02[other]", "G02Q05")]),
               c("id", "variable", "variable", "text", "text"))
  expect_equal(unname(r[c("submitdate", "seed")]), c("ignore", "ignore"))
  new_project()
  qda_import_survey(fx("limesurvey_en.csv"))
  txt <- DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text
  expect_false(any(grepl("N/A", txt, fixed = TRUE)))
})

test_that("Qualtrics CSV: the two extra header rows become question texts", {
  r <- roles_of("qualtrics_en.csv")
  expect_equal(attr(qda_survey_columns(fx("qualtrics_en.csv")), "rows"), 8L)
  expect_equal(unname(r["Response ID"]), "id")
  expect_equal(names(r)[r == "text"], c("Why did you choose your field of study?",
                                        "What causes you stress during your studies?"))
  new_project()
  x <- qda_import_survey(fx("qualtrics_en.csv"))
  expect_equal(nrow(x), 8L)
  expect_false(any(grepl("ImportId|Response ID", x$name)))
  expect_true(all(startsWith(x$name, "qualtrics_en_R_demo")))
})

test_that("Google Forms CSV: the time stamp is no open answer", {
  r <- roles_of("google_forms_en.csv")
  expect_equal(unname(r["Timestamp"]), "ignore")
  expect_equal(sum(r == "text"), 2L)
  expect_equal(unname(r["Which support do you use? (several answers possible)"]), "variable")
})

test_that("Excel CSV (Windows-1252, semicolon, commas in the headers, -99, k. A.)", {
  r <- roles_of("excel_de.csv")
  expect_equal(names(r), c("Nr", "Alter", "Studiengang", "Was hat dich am meisten belastet, und warum?",
                           "Was hat dir geholfen, und was w\u00fcrdest du dir w\u00fcnschen?"))
  expect_equal(unname(r), c("id", "variable", "variable", "text", "text"))
  new_project()
  x <- qda_import_survey(fx("excel_de.csv"))
  expect_equal(nrow(x), 12L)
  txt <- paste(DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text, collapse = "\n")
  expect_false(grepl("-99|k\\. A\\.", txt))
  expect_true(grepl("w\u00fcnschen", txt))
})

test_that("TSV, xlsx and xls give the same columns and documents", {
  skip_if_not_installed("readxl")
  ref <- qda_survey_columns(fx("survey_de.tsv"))
  for (f in c("survey_de.xlsx", "survey_de.xls")) {
    r <- qda_survey_columns(fx(f))
    expect_equal(r$column, ref$column, info = f)
    expect_equal(r$role, ref$role, info = f)
  }
  expect_equal(ref$role, c("id", "ignore", "variable", "variable", "text", "text", "text"))
  expect_equal(qda_survey_columns(fx("survey_de.xlsx"), sheet = "Codebuch")$column[1], "Variable")
  new_project()
  x <- qda_import_survey(fx("survey_de.xlsx"), code_questions = TRUE)
  expect_equal(x$name[1], "survey_de_T01")
  expect_equal(nrow(qda_codings()), 36L)
})

test_that("LibreOffice .ods: a clear hint to save as CSV or xlsx", {
  expect_error(qda_survey_columns(fx("survey_de.ods")), "Unsupported survey format '.ods'.*Save As")
})

test_that("edge cases: doubled ids, empty row, emoji, quotes, doubled column names", {
  r <- roles_of("edge_cases.csv")
  expect_equal(names(r), c("id", "gruppe", "Was belastet dich?", "Was hilft dir?", "Was hilft dir? (2)"))
  expect_equal(unname(r["id"]), "ignore")                # not unique: row numbers instead
  new_project()
  x <- qda_import_survey(fx("edge_cases.csv"))
  expect_equal(nrow(x), 6L); expect_equal(attr(x, "skipped"), 1L)
  txt <- DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources ORDER BY id")$frozen_text
  expect_true(grepl("\U0001F61F", txt[1]))
  expect_true(grepl("\"das wird schon\"", txt[2], fixed = TRUE))
  expect_false(grepl("Was belastet", txt[4]))             # blanks-only answer left out
  # pseudonymised: the name is gone before the text is frozen
  new_project()
  qda_import_survey(fx("edge_cases.csv"), pseudonyms = c(`Maria Schulz` = "P1"))
  txt <- DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources")$frozen_text
  expect_false(any(grepl("Maria Schulz", txt))); expect_true(any(grepl("P1", txt)))
})

test_that("missing = character() keeps every value", {
  r <- qda_survey_columns(fx("sosci_de.csv"), missing = character())
  expect_equal(r$answers[r$column == "A101_01"], 12L)
  expect_equal(.survey_delim("a;b, c;d\n1;2, 3;4\n\"x;y\";2;3\n"), ";")
  expect_equal(.survey_names(c("a", "", "a", "a")), c("a", "column 2", "a (2)", "a (3)"))
})

test_that("the example files in inst/extdata import", {
  skip_if_not_installed("readxl")
  for (f in c("survey_demo.csv", "survey_demo_de.csv", "survey_demo.xlsx")) {
    p <- system.file("extdata", f, package = "jellyqda")
    expect_true(nzchar(p), info = f)
    expect_gt(sum(qda_survey_columns(p)$role == "text"), 0)
  }
})

test_that("app: an Excel file with two sheets gets a sheet chooser", {
  skip_on_cran()   # slow
  skip_if_not_installed("shiny"); skip_if_not_installed("readxl")
  new_project(); on.exit(qda_close(), add = TRUE)
  as_html <- function(x) htmltools::renderTags(x)$html
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(survey_btn = 1)
    session$setInputs(survey_file = data.frame(name = "survey_de.xlsx", size = 1, type = "",
                                               datapath = normalizePath(fx("survey_de.xlsx")), stringsAsFactors = FALSE))
    setup <- as_html(output$survey_setup)
    expect_true(grepl("survey_sheet", setup, fixed = TRUE))
    expect_true(grepl("12 Personen", setup, fixed = TRUE))
    session$setInputs(survey_sheet = "Codebuch")
    expect_equal(rv$survey$sheet, 2L)
    expect_true(grepl("7 Personen", as_html(output$survey_setup), fixed = TRUE))
    session$setInputs(survey_sheet = "Antworten")
    session$setInputs(survey_id = "teilnehmer", survey_text = c("Was belastet dich im Studium?"),
                      survey_vars = "studiengang", survey_code = FALSE, survey_prefix = "xl")
    session$setInputs(survey_go = 1)
    expect_equal(nrow(qda_sources()), 12L)
    expect_equal(qda_sources()$name[1], "xl_T01")
  })
})

test_that("long questions with the same beginning keep their own code, also in later imports (BH-01)", {
  # two respondents, two questions of `length` characters that differ only at the end
  import_wave <- function(questions, ids) {
    survey <- data.frame(id = ids, a = "Good", b = "No"); names(survey)[2:3] <- questions
    f <- tempfile(fileext = ".csv"); utils::write.csv(survey, f, row.names = FALSE)
    qda_import_survey(f, text = questions, id = "id", vars = character(), code_questions = TRUE)
  }
  answers_per_code <- function() unname(lapply(split(qda_codings()$text, qda_codings()$code_id), sort))
  on.exit(qda_close(), add = TRUE)
  for (length in 56:66) {
    new_project(); import_wave(paste0(strrep("x", length - 1), c("A", "B")), c("P1", "P2"))
    expect_equal(answers_per_code(), list(c("Good", "Good"), c("No", "No")), info = length)
    qda_close()
  }
  new_project(); questions <- paste0(strrep("x", 60), c("A", "B"))
  import_wave(questions, c("P1", "P2"))
  labels <- paste0(strrep("x", 59), "\u2026", c("", " (2)"))
  expect_equal(qda_codes()$label[-1], labels)
  # second wave, questions in the other order, same codes
  survey <- data.frame(id = "P3", b = "No", a = "Good"); names(survey)[2:3] <- rev(questions)
  f <- tempfile(fileext = ".csv"); utils::write.csv(survey, f, row.names = FALSE)
  qda_import_survey(f, text = rev(questions), id = "id", vars = character(), code_questions = TRUE)
  expect_equal(answers_per_code(), list(rep("Good", 3), rep("No", 3)))
  # a third question with the same beginning gets a third code
  import_wave(paste0(strrep("x", 60), c("C", "A")), "P4")
  expect_equal(qda_codes()$label[-1], c(labels, paste0(strrep("x", 59), "\u2026 (3)")))
})

test_that("a CSV with bytes that do not exist in its encoding is read, not a crash of R", {
  # Latin-1 / windows-1252 umlauts plus 0x81, which windows-1252 does not define
  f <- tempfile(fileext = ".csv")
  writeBin(c(charToRaw("id;answer\n1;Gr"), as.raw(0xfc), charToRaw("n and sch"), as.raw(0xf6),
             charToRaw("n it was, there is no more to say"), as.raw(0x81), charToRaw("\n")), f)
  survey <- jellyqda:::.read_survey(f)
  expect_equal(names(survey), c("id", "answer"))
  expect_match(survey$answer, "^Gr\u00fcn and sch\u00f6n it was, there is no more to say")
  # cut off inside the header, with and without lines after it
  for (damaged in c("id,\"ans", "id,\"ans\n1,2\n", "id,\"ans\n1,\"x\"\n", "\n\nid,\"ans")) {
    cat(damaged, file = f)
    expect_error(jellyqda:::.read_survey(f), "never closed")
  }
  cat("id,\"an\"\"s\"\n1,5\" screen\n", file = f)             # quotation marks that are fine
  expect_equal(jellyqda:::.read_survey(f), data.frame(id = "1", "an\"s" = "5\" screen", check.names = FALSE))
})
