# Regression tests for the findings of the robustness stress test of
# 5 December 2026 (ST-1 ... ST-9, fixed in 0.11.0.9004). Each test is the
# minimal reproduction of one finding.

two_codes_same_passage <- function() {
  qda_import(ext("interview_01.txt"))
  qda_code_add("A"); qda_code_add("B")
  qda_code(1, "A", segment = 2)
  qda_code(1, "B", segment = 2)
}

test_that("ST-1: a duplicate top-level code gets a clear message, not an SQLite error", {
  new_project(); on.exit(qda_close())
  qda_code_add("Team")
  expect_error(qda_code_add("Team"), "already exists under this parent")
  qda_code_add("Kind", parent = "Team")
  expect_error(qda_code_add("Kind", parent = "Team"), "already exists under this parent")
  expect_equal(nrow(qda_codes()), 2)
})

test_that("ST-2: merging two codes on the same passage leaves one coding", {
  new_project(); on.exit(qda_close())
  two_codes_same_passage()
  qda_coding_set_memo(2, "memo of B")
  qda_code_merge("B", "A")
  cod <- qda_codings()
  expect_equal(nrow(cod), 1)
  expect_equal(cod$code, "A")
  expect_equal(cod$memo, "memo of B")          # the twin's memo is kept
  expect_equal(qda_stats()$per_code$n_codings[qda_stats()$per_code$label == "A"], 1)
  qda_undo()                                    # one undo step restores both
  expect_equal(sort(qda_codings()$code), c("A", "B"))
  expect_equal(qda_codings()$memo[qda_codings()$code == "B"], "memo of B")
})

test_that("ST-2: recoding onto a code that already has the passage is refused", {
  new_project(); on.exit(qda_close())
  two_codes_same_passage()
  expect_error(qda_coding_recode(2, "A"), "Coding #1")
  expect_equal(sort(qda_codings()$code), c("A", "B"))
})

test_that("ST-3: an empty or blank document has zero segments instead of an error", {
  new_project(); on.exit(qda_close())
  d <- tempfile(); dir.create(d)
  f <- file.path(d, c("empty.txt", "blank.txt", "newlines.txt"))
  file.create(f[1]); writeLines("     ", f[2]); writeLines(c("", "", ""), f[3])
  qda_import(f)
  for (id in qda_sources()$id) {
    segs <- qda_source_segments(id)
    expect_equal(nrow(segs), 0)
    expect_named(segs, c("segment", "start", "end", "text"))
  }
  qda_code_add("A")
  expect_error(qda_code(1, "A", segment = 1), "has no segment")
})

test_that("ST-4: qda_code_add() checks the colour like qda_code_set_color()", {
  new_project(); on.exit(qda_close())
  expect_error(qda_code_add("A", color = "rot"), "hex colour")
  expect_error(qda_code_add("A", color = NA), "hex colour")
  qda_code_add("A", color = "#0072B2")
  expect_equal(qda_codes()$color, "#0072B2")
})

test_that("ST-5: a damaged .docx is imported with a clear warning", {
  new_project(); on.exit(qda_close())
  f <- tempfile(fileext = ".docx"); writeBin(as.raw(1:200), f)
  expect_warning(res <- qda_import(f), "not a readable Word file")
  expect_match(res$status, "warning")
})

test_that("ST-6: actions that change nothing do not add an undo step", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  qda_code_add("A"); qda_code_add("B", parent = "A")
  qda_memo_add("Memo")
  qda_case_add("Fall")
  n <- qda_history()$n_undo
  qda_source_del_var(1, "does-not-exist")
  qda_case_del_var("Fall", "does-not-exist")
  qda_segments_reset(1)                        # no stored segments yet
  qda_code_move("B", parent = "A")             # already there
  qda_memo_update(1, text_ = "Memo")           # same text
  expect_equal(qda_history()$n_undo, n)
})

test_that("ST-7: wrong arguments give clear messages instead of internal errors", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  qda_code_add("A"); qda_code(1, "A", segment = 2)
  qda_memo_add("m"); qda_case_add("Fall")
  msg <- "single value|must be a number|must be text"
  expect_error(qda_coding_set_memo(1, NA), msg)
  expect_error(qda_memo_update(1, text_ = NA), msg)
  expect_error(qda_summary_set("A", 1, NA), msg)
  expect_error(qda_case_add(NA), msg)
  expect_error(qda_code(1, "A", segment = character(0)), msg)
  expect_error(qda_code(1, c("A", "A"), segment = 1), msg)
  expect_error(qda_code_set_color("A", c("#000000", "#FFFFFF")), "hex colour")
  expect_error(qda_code_move("A", parent = character(0)), msg)
  expect_error(qda_segment_merge(1, c(1, 2)), msg)
  expect_error(qda_segment_define(1, 1, character(0)), msg)
  expect_error(qda_case_assign("Fall", 1, start = 1, end = NA), msg)
  expect_error(qda_kwic(c("a", "b")), msg)
  expect_error(qda_words(n = character(0)), msg)
  expect_error(qda_source_set_var(1, c("a", "b"), "x"), msg)
  expect_error(qda_cooccurrence_passages("A", c("A", "A")), msg)
})

test_that("ST-8: no warnings leak from wrong memo ids or non-project files", {
  new_project()
  expect_no_warning(expect_error(qda_memo_delete("text"), "No memo found"))
  qda_close()
  f <- tempfile(fileext = ".jellyqda"); writeLines("no database", f)
  expect_no_warning(expect_error(qda_open(f), "not a jellyqda project file"))
})

test_that("ST-9: moving a code next to a code with the same label gets a clear message", {
  new_project(); on.exit(qda_close())
  qda_code_add("A/B"); qda_code_add("Familie"); qda_code_add("A/B", parent = "Familie")
  expect_error(qda_code_move(1, parent = "Familie"), "schon einen Code")
  expect_error(qda_code_move(3, parent = NULL), "schon einen Code")
  expect_equal(nrow(qda_codes()), 3)
  n <- qda_history()$n_undo
  qda_code_rename("Familie", "Familie")          # same label: no undo step (ST-6)
  expect_equal(qda_history()$n_undo, n)
})

test_that("ST-10: the id 'doc' exists once (the rendered text, not its Shiny output)", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  ui <- as.character(htmltools::renderTags(jellyqda:::.jellyqda_ui())$html)
  expect_true(grepl('id="doc_view"', ui, fixed = TRUE))
  expect_false(grepl('id="doc"', ui, fixed = TRUE))
  html <- jellyqda:::.render_doc_html(1)
  expect_equal(lengths(regmatches(html, gregexpr('id="doc"', html, fixed = TRUE))), 1L)
})
