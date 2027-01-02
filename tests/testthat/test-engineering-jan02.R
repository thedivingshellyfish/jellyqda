# Behaviour of 0.12.0.9003 that no test looked at (EN-85)

html_of <- function(output) paste(as.character(output$html), collapse = "")

test_that("list of codings: a filter that leaves nothing says so (EN-85)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  old <- options(jellyqda.lang = "en"); on.exit(options(old), add = TRUE)
  qda_import(c(ext("interview_01.txt"), ext("interview_02.md")))
  qda_code_add("Team"); qda_code(1, "Team", segment = 5)
  qda_source_set_var(2, "role", "nurse")
  filter <- unname(jellyqda:::.var_filter_choices(jellyqda:::.all_source_vars()))
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_source = 1L, var_filter = filter)
    expect_match(html_of(output$seg_panel), "No codings for this selection", fixed = TRUE)
  }))
})

test_that("query: more than 200 hits show 200 rows, each with its own codes (EN-85)", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines(paste("Line", 1:205), file)
  suppressMessages(qda_import(file, segments = "line"))
  qda_code_add("Team"); qda_code_add("Last")
  qda_autocode("Line", "Team", scope = "segment"); qda_code(1, "Last", segment = 200)
  suppressWarnings(shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(q_any = c("Team", "Last"), q_unit = "segment", q_sub = TRUE)
    rows <- strsplit(html_of(output$q_result), "<tr>", fixed = TRUE)[[1]][-1]
    expect_length(rows, 200)
    expect_equal(grep(">Last<", rows, fixed = TRUE), 200L)
  }))
})

test_that("the beginning of a sentence that ends like a role stays with the speaker (EN-85)", {
  who <- function(start) jellyqda:::.turns_of(c("B1: One.", paste(start, "so."), "B2: Two."))$speaker[2]
  for (start in c("Dann meine Frau:", "Hier spricht heute noch eine Frau:", "u.u.:", "m.e.:", "s.o.:", "s.u.:",
                  "i.d.r.:", "u.s.w.:", "a.m.:", "p.m.:")) expect_equal(who(start), "B1", info = start)
  for (start in c("from the audience:", "a loud zwischenruf:")) expect_true(is.na(who(start)), info = start)
})

test_that("a passage that now belongs to the interviewer is named (EN-85)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines(c("B1: One.", "I: Two?", "", "Still the question."), file)
  suppressMessages(qda_import(file, segments = "blankline"))
  suppressWarnings(qda_cases_from_speakers(1, prefix = FALSE))
  qda_segments_set(1, "speaker")
  expect_warning(qda_cases_from_speakers(1, prefix = FALSE), "Still the question.", fixed = TRUE,
                 class = "jellyqda_speakers_within")
})
