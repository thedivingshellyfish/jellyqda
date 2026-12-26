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
  expect_warning(imported <- qda_import(f), "not a readable Word file")
  expect_match(imported$status, "warning")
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

test_that("ST-11: saving a summary whose code is gone gives a message, not a crash", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 2)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    expect_false(is.null(rv$sum_cell))
    qda_code_delete("A"); rv$tick <- rv$tick + 1; session$flushReact()   # as the app does after a delete
    expect_match(as.character(output$sum_detail$html), "Summary-Grid|summary grid")   # cell gone -> hint
    session$setInputs(sum_text = "Text", sum_save_btn = 1)
    expect_null(rv$sum_cell)                       # observer finished, session alive
    expect_equal(nrow(qda_summaries()), 0)
  })
})

test_that("ST-12: empty variable values count as 'no value' in the case comparison", {
  new_project(); on.exit(qda_close())
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(2, "A", segment = 1)
  for (val in c("", "   ")) {
    qda_source_set_var(1, "v", val); qda_source_set_var(2, "v", "x")
    cm <- qda_case_matrix("v")
    groups <- setdiff(names(cm), c("code", "path", "depth"))
    expect_identical(groups, c("x", "(ohne)"))
    expect_equal(cm[["(ohne)"]][cm$code == "A"], 1L)
    expect_no_error(cm[, groups, drop = FALSE])
  }
  qda_source_set_var(1, "w", "   "); qda_source_set_var(2, "w", "y")
  qda_cases_from_variable("w")
  expect_identical(qda_cases()$name, "y")          # no case named "   "
  qda_case_set_var("y", "cv", "")
  cm <- qda_case_matrix("cv", unit = "case")
  expect_identical(setdiff(names(cm), c("code", "path", "depth")), "(ohne)")
})

test_that("ST-13: the panel drag handlers cope with text nodes as event target", {
  js <- readLines(system.file("app", "www", "js", "11-page-load.js", package = "jellyqda"), warn = FALSE)
  from <- grep("addEventListener('dragstart'", js, fixed = TRUE); to <- grep("addEventListener('drop'", js, fixed = TRUE)[1] + 2
  expect_length(from, 1)
  expect_false(any(grepl("e.target.closest(", js[from:to], fixed = TRUE)))
  expect_true(any(grepl("elOf(e.target).closest(", js[from:to], fixed = TRUE)))
})

test_that("ST-11: after Ctrl+Z the app forgets selections that point at removed things", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    qda_code_add("Neu"); id <- qda_codes()$id[qda_codes()$label == "Neu"]
    session$setInputs(sel_code = id)
    session$setInputs(new_memo = list(kind = "code", t = 1))
    expect_equal(rv$memo_new$code, id)
    session$setInputs(sum_cell = list(code = id, source = 1L))
    session$setInputs(undo_btn = 1)                 # removes the code "Neu"
    expect_equal(nrow(qda_codes()), 0)
    expect_null(rv$sel_code); expect_null(rv$memo_new); expect_null(rv$sum_cell)
    session$setInputs(memo_new_save = list(text = "Memo", title = "", t = 2))   # nothing to save, no crash
    session$setInputs(save_memo_entry = list(key = "memo_99", text = "x", title = ""))   # memo gone: message
    session$setInputs(del_memo = 99L)
    expect_equal(nrow(qda_memos()), 0)
  })
})

test_that("A-7: merging keeps the memos of all duplicate codings of an old project", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  qda_code_add("A"); qda_code_add("B")
  qda_code(1, "A", segment = 2, memo = "Memo A")
  qda_code(1, "B", segment = 2, memo = "Memo B1")
  b <- qda_codings(); b <- b[b$code == "B", ]
  # a duplicate as projects from before 0.11.0.9003 can contain it
  DBI::dbExecute(qda_con(), "INSERT INTO codings (source_id, code_id, start, end, memo, paraphrase) VALUES (?, ?, ?, ?, ?, ?)",
                 params = list(b$source_id, b$code_id, b$start, b$end, "Memo B2", "Para B2"))
  qda_code_merge("B", "A")
  cod <- qda_codings()
  expect_equal(nrow(cod), 1)
  expect_identical(cod$memo, "Memo A\nMemo B1\nMemo B2")
  expect_identical(DBI::dbGetQuery(qda_con(), "SELECT paraphrase FROM codings")$paraphrase, "Para B2")
  qda_undo()
  expect_setequal(qda_codings()$memo, c("Memo A", "Memo B1", "Memo B2"))
})

test_that("A-7: identical memos of duplicates are not repeated", {
  expect_identical(jellyqda:::.join_texts("x\ny", "y"), "x\ny")
  expect_identical(jellyqda:::.join_texts(NA, "y"), "y")
  expect_identical(jellyqda:::.join_texts("x", ""), "x")
  expect_identical(jellyqda:::.join_texts("x", "z"), "x\nz")
})

test_that("A-8: the audit trail of the intercoder check uses the decimal comma in German", {
  x <- ic_setup(); on.exit(qda_close(), add = TRUE)
  code_seg("KMU", 2)
  qda_close(); qda_open(x$pb); code_seg("KMU", 2); code_seg("KMU", 3); qda_close(); qda_open(x$pa)
  old <- getOption("jellyqda.lang"); options(jellyqda.lang = "de"); on.exit(options(jellyqda.lang = old), add = TRUE)
  qda_intercoder(x$pb)
  ev <- DBI::dbGetQuery(qda_con(), "SELECT * FROM events ORDER BY id DESC LIMIT 1")
  txt <- paste(unlist(ev), collapse = " ")
  expect_match(txt, "Kappa = (-?[0-9]+,[0-9]{2}|–)")
  expect_false(grepl("Kappa = -?[0-9]+\\.[0-9]", txt))
})

test_that("A-9: qda_code(memo =) on an already coded passage says that the memo was not saved", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  id <- qda_code(1, "A", segment = 2, memo = "erstes")$id
  n <- qda_history()$n_undo
  expect_message(qda_code(1, "A", segment = 2, memo = "zweites"),
                 sprintf("memo was not saved; to add it: qda_coding_set_memo\\(%d", id))
  expect_identical(qda_codings()$memo, "erstes")            # the existing coding stays as it is
  expect_equal(qda_history()$n_undo, n)
  # no memo, or the same memo: no hint
  expect_message(qda_code(1, "A", segment = 2), "nothing added\\.\\s*$")
  expect_message(qda_code(1, "A", segment = 2, memo = "erstes"), "nothing added\\.\\s*$")
})

test_that("ST-14: functions that create things check their arguments", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  msg <- "must be a single value"
  expect_error(qda_memo_add(NA), msg)
  expect_error(qda_memo_add("x", title = NA), msg)
  expect_error(qda_memo_add(c("a", "b")), msg)
  expect_error(qda_memo_add(character(0)), msg)
  expect_error(qda_code(1, "A", segment = 2, memo = NA), msg)
  expect_error(qda_autocode("the", "A", memo = NA), msg)
  expect_error(qda_autocode("the", "A", memo = c("a", "b")), msg)
  expect_error(qda_autocode(NA, "A"), msg)                     # before: silently 0 matches
  expect_error(qda_autocode("the", "A", ignore_case = NA), msg)
  expect_error(qda_segment_split(1, c(5, 30)), msg)
  expect_no_warning(expect_error(qda_segment_split(1, "x"), "must be a number"))
  expect_equal(nrow(qda_codings()), 0); expect_equal(nrow(qda_memos()), 0)
  # normal calls still work
  expect_equal(nrow(qda_memo_add("ok", title = "")), 1)
  expect_gt(nrow(qda_autocode("the", "A")), 0)
})

test_that("ST-15: qda_code_add() and qda_code_guide() check their text arguments", {
  new_project(); on.exit(qda_close())
  qda_code_add("A")
  msg <- "must be a single value"
  expect_error(qda_code_add("B", description = NA), msg)
  expect_error(qda_code_add("B", description = c("a", "b")), msg)
  expect_error(qda_code_add(c("E", "F")), msg)                     # before: "must not be empty"
  expect_error(qda_code_add(character(0)), msg)
  expect_error(qda_code_guide("A", definition = NA), msg)
  expect_error(qda_code_guide("A", anchor = NA), msg)              # before: silently stored as NULL
  expect_error(qda_code_guide("A", rule = c("a", "b")), msg)
  expect_equal(nrow(qda_codes()), 1)
  expect_error(qda_code_add(""), "leer|empty")                     # the label check still applies
  qda_code_guide("A", definition = "D")                            # normal calls work
  expect_identical(qda_codes()$description, "D")
})

test_that("ST-16: setting the same value again is no undo step", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_case_add("Fall")
  same_twice <- function(f) { f(); n <- qda_history()$n_undo; f(); qda_history()$n_undo - n }
  expect_equal(same_twice(function() qda_source_set_var(1, "v", "x")), 0)
  expect_equal(same_twice(function() qda_case_set_var("Fall", "v", "x")), 0)
  expect_equal(same_twice(function() qda_summary_set("A", 1, "Text")), 0)
  expect_equal(same_twice(function() qda_code_guide("A", definition = "D", rule = "R")), 0)
  n <- qda_history()$n_undo; qda_summary_set("A", 1, ""); expect_equal(qda_history()$n_undo, n + 1)  # emptying is a change
  n <- qda_history()$n_undo; qda_code_add("Z"); qda_summary_set("Z", 1, "")
  expect_equal(qda_history()$n_undo, n + 1)                       # empty text on an empty cell: nothing to save
  qda_source_set_var(1, "v", "y"); qda_undo()                      # a real change is still undoable
  expect_identical(qda_source_vars(1)[["v"]], "x")
})

test_that("ST-16: in the app, saving unchanged summary or guideline adds no step", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_summary_set("A", 1, "Text")
  qda_code_guide("A", definition = "D")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    n <- qda_history()$n_undo
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    session$setInputs(sum_text = "Text", sum_save_btn = 1)
    session$setInputs(guide_save = list(id = 1L, def = "D", anchor = "", rule = ""))
    expect_equal(qda_history()$n_undo, n)
    session$setInputs(sum_text = "Neu", sum_save_btn = 2)
    expect_equal(qda_history()$n_undo, n + 1)
  })
})

test_that("ST-17: every setter called twice with the same values adds no second undo step", {
  new_project(); on.exit(qda_close())
  # turns over two lines, so the segment rules give different segments
  f <- tempfile(fileext = ".txt")
  writeLines(c("I: Erste Frage", "geht weiter", "", "B: Erste Antwort", "auch weiter", "", "I: Zweite Frage"), f)
  qda_import(f)
  qda_code_add("A"); qda_code_add("B"); qda_code_add("F")
  qda_code(1, "A", segment = 1); qda_case_add("Fall"); m <- qda_memo_add("Memo")
  setters <- list(
    code_rename      = function() qda_code_rename("B", "B2"),
    code_set_color   = function() qda_code_set_color("A", "#112233"),
    code_move        = function() qda_code_move("B2", parent = "F"),
    code_guide       = function() qda_code_guide("A", definition = "D", rule = "R"),
    coding_set_memo  = function() qda_coding_set_memo(1, "m"),
    coding_summary   = function() qda_coding_set_summary(1, paraphrase = "p", generalization = "g"),
    coding_recode    = function() qda_coding_recode(1, "F"),
    memo_update      = function() qda_memo_update(m$id, text_ = "Memo neu", title = "T"),
    source_set_var   = function() qda_source_set_var(1, "v", "x"),
    case_set_var     = function() qda_case_set_var("Fall", "v", "x"),
    case_update      = function() qda_case_update("Fall", description = "d"),
    case_assign      = function() qda_case_assign("Fall", 1),
    summary_set      = function() qda_summary_set("A", 1, "Text"),
    segments_set     = function() qda_segments_set(1, "line"),
    segment_define   = function() qda_segment_define(1, 1, 5),
    segments_reset   = function() qda_segments_reset(1),
    segment_split    = function() qda_segment_split(1, 3)
  )
  for (nm in names(setters)) {
    expect_no_error(suppressMessages(setters[[nm]]()), message = nm)
    n <- qda_history()$n_undo
    try(suppressMessages(setters[[nm]]()), silent = TRUE)   # a no-op or a clear refusal, both fine
    expect_equal(qda_history()$n_undo, n, label = paste0(nm, ": n_undo after the 2nd call"))
  }
})

test_that("ST-17: the central check keeps real changes and their undo", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 2)
  qda_code_set_color("A", "#112233"); qda_coding_set_memo(1, "m")
  n <- qda_history()$n_undo
  qda_code_set_color("A", "#445566"); qda_coding_set_memo(1, "neu")
  expect_equal(qda_history()$n_undo, n + 2)
  qda_undo(); qda_undo()
  expect_identical(qda_codes()$color, "#112233"); expect_identical(qda_codings()$memo, "m")
  expect_false(jellyqda:::.no_change(NULL))                            # events without snapshots are kept
  expect_false(jellyqda:::.no_change(list()))
})

test_that("F-3: a memo typed in the app for an already coded passage is offered, not lost", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_source = 1)
    session$setInputs(selection = list(start = 10L, end = 40L, text = "..."), memo_field = "")
    session$setInputs(assign_code = 1L)
    id <- qda_codings()$id
    n <- qda_history()$n_undo
    # same passage, same code, now with a memo: nothing stored (A-9) ...
    session$setInputs(selection = list(start = 10L, end = 40L, text = "..."), memo_field = "  neues Memo ")
    session$setInputs(assign_code = NULL); session$setInputs(assign_code = 1L)
    expect_equal(nrow(qda_codings()), 1); expect_identical(qda_codings()$memo, "")
    expect_equal(qda_history()$n_undo, n)
    # ... but the existing coding opens with the memo in its comment field
    expect_equal(rv$clicked, id)
    bar <- as.character(output$clicked_bar$html)
    expect_match(bar, 'id="cb_comment"[^>]*value="neues Memo"')
    # one click on "Save" keeps it as the comment
    session$setInputs(save_coding_fields = list(id = id, memo = "neues Memo", paraphrase = "", generalization = ""))
    expect_identical(qda_codings()$memo, "neues Memo")
    # an existing comment is kept in front of the new memo
    session$setInputs(selection = list(start = 10L, end = 40L, text = "..."), memo_field = "zweites")
    session$setInputs(assign_code = NULL); session$setInputs(assign_code = 1L)
    bar <- as.character(output$clicked_bar$html)
    expect_match(bar, 'value="neues Memo zweites"')
    # the offer is used once: the next redraw shows the stored comment again
    rv$tick <- rv$tick + 1; session$flushReact()
    expect_match(as.character(output$clicked_bar$html), 'value="neues Memo"')
  })
})

test_that("F-4: the German interface writes Code-System throughout", {
  de <- unlist(lapply(ls(asNamespace("jellyqda"), pattern = "^\\.I18N_PAIRS", all.names = TRUE),
                      function(n) { p <- get(n, asNamespace("jellyqda")); p[seq(1, length(p), 2)] }))
  expect_false(any(grepl("Code System|Codesystem", de)))
  expect_true(any(grepl("Code-System", de)))
})

test_that("A-10: a group or document called code, path or depth does not overwrite a label column", {
  new_project(); on.exit(qda_close())
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(2, "A", segment = 1)
  qda_source_set_var(1, "v", "code"); qda_source_set_var(2, "v", "depth")
  cm <- qda_case_matrix("v")
  expect_identical(cm$code, "A")
  expect_identical(cm$depth, 1L)
  expect_identical(attr(cm, "groups"), c("code 1", "depth 1"))
  expect_equal(cm[["code 1"]], 1L)
  expect_equal(cm[["depth 1"]], 1L)
  expect_equal(unname(attr(cm, "n_units")[attr(cm, "groups")]), c(1L, 1L))
  qda_case_add("path", sources = 1); qda_case_add("code", sources = 2)
  cc <- qda_case_matrix(unit = "case")
  expect_identical(cc$path, "A")
  expect_setequal(attr(cc, "groups"), c("path 1", "code 1"))
  # qda_matrix(): a document called "code"
  DBI::dbExecute(qda_con(), "UPDATE sources SET name = 'code' WHERE id = 1")
  m <- qda_matrix()
  expect_identical(m$code, "A")
  expect_identical(names(m), c("code", "code 1", "interview_02.md"))
  expect_equal(m[["code 1"]], 1L)
})

test_that("A-10: a group called code next to the (ohne) group keeps all counts", {
  new_project(); on.exit(qda_close())
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(2, "A", segment = 1)
  qda_source_set_var(1, "v", "code")                       # document 2 has no value
  cm <- qda_case_matrix("v")
  expect_identical(cm$code, "A")
  expect_identical(attr(cm, "groups"), c("code 1", "(ohne)"))
  expect_identical(attr(cm, "no_value"), "(ohne)")
  n <- attr(cm, "n_units")[attr(cm, "groups")]
  expect_false(anyNA(n))
  expect_equal(unname(n), c(1L, 1L))
  qda_case_add("code", sources = 1); qda_case_add("B", sources = 2)
  qda_case_set_var("B", "w", "code")                       # case "code" has no value
  cc <- qda_case_matrix("w", unit = "case")
  expect_identical(attr(cc, "groups"), c("code 1", "(ohne)"))
  n <- attr(cc, "n_units")[attr(cc, "groups")]
  expect_false(anyNA(n))
  expect_equal(unname(n), c(1L, 1L))
})

test_that("F-5: the column for missing values is shown in the user's language", {
  new_project(); on.exit({ qda_close(); options(jellyqda.lang = "de") })
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(2, "A", segment = 1)
  qda_source_set_var(2, "v", "x")
  cm <- qda_case_matrix("v")
  expect_identical(attr(cm, "no_value"), "(ohne)")     # the API keeps the constant
  options(jellyqda.lang = "en")
  expect_identical(jellyqda:::.case_matrix_value_columns(cm)$labels, c("x", "(none)"))
  rep <- qda_export("report", file.path(tempdir(), "f5"))
  txt <- paste(readLines(rep$file[1], warn = FALSE), collapse = "\n")
  expect_true(grepl("(none)<br>(1 docs)", txt, fixed = TRUE))
  expect_false(grepl("(ohne)", txt, fixed = TRUE))
  options(jellyqda.lang = "de")
  expect_identical(jellyqda:::.case_matrix_value_columns(cm)$labels, c("x", "(ohne)"))
})

test_that("ST-18: a real value '(ohne)' or '(none)' is not mixed with 'no value'", {
  new_project(); on.exit({ qda_close(); options(jellyqda.lang = "de") })
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(2, "A", segment = 1)
  qda_source_set_var(1, "k", "(ohne)"); qda_source_set_var(2, "k", "")
  cm <- qda_case_matrix("k")
  expect_identical(attr(cm, "groups"), c("(ohne)", "(ohne) 1"))
  expect_identical(unname(attr(cm, "values")), c("(ohne)", NA))
  expect_identical(attr(cm, "no_value"), "(ohne) 1")
  expect_equal(c(cm[["(ohne)"]], cm[["(ohne) 1"]]), c(1L, 1L))
  expect_equal(unname(attr(cm, "n_units")), c(1L, 1L))
  expect_identical(jellyqda:::.case_matrix_value_columns(cm)$labels, c("(ohne)", "(kein Wert)"))
  options(jellyqda.lang = "en")
  qda_source_set_var(1, "k", "(none)")
  expect_identical(jellyqda:::.case_matrix_value_columns(qda_case_matrix("k"))$labels, c("(none)", "(no value)"))
  # cases: a case variable with the value "(ohne)" next to a case without one
  qda_case_add("P1", sources = 1); qda_case_add("P2", sources = 2)
  qda_case_set_var("P1", "w", "(ohne)")
  cc <- qda_case_matrix("w", unit = "case")
  expect_identical(unname(attr(cc, "values")), c("(ohne)", NA))
  expect_equal(unname(attr(cc, "n_units")), c(1L, 1L))
  # labels follow the value, not the column name (A-10)
  qda_source_set_var(1, "c", "code"); qda_source_set_var(2, "c", "code 1")
  cm <- qda_case_matrix("c")
  expect_identical(jellyqda:::.case_matrix_value_columns(cm)$labels, c("code", "code 1"))
  expect_equal(cm[[attr(cm, "groups")[1]]], 1L)
  expect_identical(cm$code, "A")
})

test_that("ST-19: saving query hits as a new code is one undo step", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  qda_code_add("A"); qda_code(1, "A", segment = 2); qda_code(1, "A", segment = 3)
  n_undo <- qda_history()$n_undo
  qda_query_to_code(qda_query(any = "A"), "Abfrage")
  expect_equal(qda_history()$n_undo, n_undo + 1)
  qda_undo()
  expect_false("Abfrage" %in% qda_codes()$label)
  expect_equal(nrow(qda_codings()), 2)
  qda_redo()
  expect_true("Abfrage" %in% qda_codes()$label)
  expect_equal(nrow(qda_codings()), 4)
})

test_that("ST-20: a project file deleted while open gives a clear message and can be rescued", {
  skip_on_os("windows")                          # an open file cannot be deleted there
  p <- new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  qda_code_add("Vorher"); qda_code(1, "Vorher", segment = 2)
  file.remove(p)
  err <- tryCatch(qda_code_add("Weg"), error = function(e) e)
  expect_s3_class(err, "jellyqda_project_gone")
  expect_match(conditionMessage(err), "gelöscht, verschoben oder", fixed = TRUE)
  expect_no_match(conditionMessage(err), "readonly")
  new <- suppressMessages(qda_rescue(.default_rescue_path()))
  expect_identical(basename(new), "testprojekt (gerettet).jellyqda")
  expect_identical(jellyqda:::project_path(), new)
  expect_identical(qda_codes()$label, "Vorher")
  expect_equal(nrow(qda_codings()), 1)
  expect_equal(nrow(qda_sources()), 1)
  qda_code_add("Danach")                         # saving works again
  qda_undo(); qda_undo()                         # the history came along
  expect_equal(nrow(qda_codings()), 0)
  expect_true("project_rescue" %in% qda_events()$action)
  # a second rescue next to it gets another name; an existing path is refused
  expect_identical(basename(suppressMessages(qda_rescue(.default_rescue_path()))), "testprojekt (gerettet) (2).jellyqda")
  expect_error(qda_rescue(new), "exists already")
})

test_that("ST-20: the app shows a rescue dialog when the project file is gone", {
  skip_on_os("windows")
  p <- new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$elapse(2100)
    expect_false(jellyqda:::.project_gone())
    file.remove(p)
    session$elapse(2100); session$elapse(2100)
    expect_true(jellyqda:::.project_gone())
    expect_true(gone_shown())
    # "Rescue project" writes the new file and continues there
    session$setInputs(rescue_btn = 1)
    expect_false(gone_shown())
    expect_true(file.exists(file.path(dirname(p), "testprojekt (gerettet).jellyqda")))
    expect_equal(nrow(qda_sources()), 1)
  })
})

test_that("F-6: a project file replaced by another file while open is noticed and can be rescued", {
  skip_on_os("windows")                          # an open file cannot be replaced there
  p <- new_project(); on.exit(qda_close())
  skip_if(is.null(jellyqda:::.file_id(p)), "file system without inode numbers")
  qda_import(ext("interview_01.txt"))
  qda_code_add("Vorher")
  expect_false(jellyqda:::.project_gone())
  # cloud sync: another version arrives under a temporary name, renamed over the path
  other <- file.path(dirname(p), "andere.jellyqda")
  local({ qda_close(); qda_open(other); qda_code_add("Andere"); qda_close() })
  qda_open(p); qda_code_add("Offen")
  staging_file <- file.path(dirname(p), ".sync-tmp")
  file.copy(other, staging_file); file.rename(staging_file, p)
  expect_true(file.exists(p))
  Sys.sleep(0.6)                                 # .project_replaced() checks every 0.5 s
  expect_true(jellyqda:::.project_gone())
  err <- tryCatch(qda_code_add("Weg"), error = function(e) e)
  expect_s3_class(err, "jellyqda_project_gone")
  expect_match(conditionMessage(err), "durch eine andere Datei ersetzt", fixed = TRUE)
  expect_no_match(conditionMessage(err), "readonly")
  new <- suppressMessages(qda_rescue(.default_rescue_path()))
  expect_identical(basename(new), "testprojekt (gerettet).jellyqda")
  expect_identical(sort(qda_codes()$label), c("Offen", "Vorher"))
  expect_equal(nrow(qda_sources()), 1)
  expect_false(jellyqda:::.project_gone())       # the rescued file is the open one now
  qda_code_add("Danach")                         # saving works again
  # the file that replaced it is left as it is
  qda_close(); qda_open(p)
  expect_identical(qda_codes()$label, "Andere")
})

test_that("F-6: the app shows the rescue dialog when the project file was replaced", {
  skip_on_os("windows")
  p <- new_project(); on.exit(qda_close())
  skip_if(is.null(jellyqda:::.file_id(p)), "file system without inode numbers")
  qda_import(ext("interview_01.txt"))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$elapse(2100)
    expect_false(gone_shown())
    staging_file <- file.path(dirname(p), ".sync-tmp")
    file.copy(p, staging_file); file.rename(staging_file, p)   # same content, other file
    Sys.sleep(0.6)
    session$elapse(2100); session$elapse(2100)
    expect_true(gone_shown())
  })
})

test_that("ST-21: qda_rescue(path) checks its argument; a folder gets the default name inside", {
  p <- new_project(); on.exit(qda_close())
  qda_code_add("Vorher")
  before <- jellyqda:::project_path()   # as stored (Windows: backslashes, unlike p)
  wd <- tempfile("st21-"); dir.create(wd)
  owd <- setwd(wd); on.exit(setwd(owd), add = TRUE)
  for (bad in list(NA, NA_character_, "", "  ", 123, c("a", "b"), character(0), TRUE)) {
    expect_error(qda_rescue(bad), "single file path", info = deparse(bad))
  }
  expect_length(list.files(wd, all.files = TRUE, no.. = TRUE), 0)   # nothing created
  expect_identical(jellyqda:::project_path(), before)               # still the old project
  dir <- file.path(wd, "rettung"); dir.create(dir)
  new <- suppressMessages(qda_rescue(dir))
  expect_identical(basename(new), "testprojekt (gerettet).jellyqda")
  expect_identical(basename(dirname(new)), "rettung")
  expect_identical(qda_codes()$label, "Vorher")
  new2 <- suppressMessages(qda_rescue(file.path(wd, "anders")))     # .jellyqda is added
  expect_identical(basename(new2), "anders.jellyqda")
})

test_that("ST-22: after a rescue in the app the new path is shown after the reload", {
  skip_on_os("windows")
  env <- jellyqda:::.jellyqda_env
  p <- new_project(); on.exit({ qda_close(); env$rescue_note <- NULL })
  qda_import(ext("interview_01.txt"))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$elapse(2100)
    file.remove(p)
    session$elapse(2100); session$elapse(2100)
    expect_true(gone_shown())
    session$setInputs(rescue_btn = 1)
    expect_false(gone_shown())
  })
  note <- env$rescue_note
  expect_match(note, "testprojekt (gerettet).jellyqda", fixed = TRUE)
  expect_match(note, dirname(jellyqda:::project_path()), fixed = TRUE)
  # the reloaded page (a new server session) shows it once
  shiny::testServer(jellyqda:::.jellyqda_server, {
    expect_null(env$rescue_note)
  })
})

test_that("A-11: qda_words(code) counts words of overlapping codings once", {
  new_project(); on.exit(qda_close())
  qda_import(ext("interview_01.txt"))
  pid <- qda_code_add("Ober")$id
  a <- qda_code_add("Sub A", parent = pid)$id; b <- qda_code_add("Sub B", parent = pid)$id
  qda_code(1, a, segment = 2)
  qda_code(1, b, segment = 2)                    # the same passage, a second subcode
  qda_code(1, pid, segment = 2)                  # and the parent code itself
  once <- qda_words(code = a, n = Inf)          # the passage once
  both <- qda_words(code = pid, n = Inf)
  expect_identical(both$word, once$word)
  expect_identical(both$n, once$n)               # not three times as many
  # overlapping, not identical passages: words in the overlap once
  seg <- qda_codings()[qda_codings()$code_id == a, ][1, ]   # segment 2
  mid <- seg$start + (seg$end - seg$start) %/% 2
  c2 <- qda_code_add("Teil")$id
  qda_code(1, c2, start = seg$start, end = mid)
  qda_code(1, qda_code_add("Teil 2", parent = c2)$id, start = seg$start, end = seg$end)
  w2 <- qda_words(code = c2, n = Inf)
  expect_identical(w2$word, once$word)
  expect_identical(w2$n, once$n)
})

test_that("A-12: qda_words() breaks ties in byte order, whatever the locale", {
  new_project(); on.exit(qda_close())
  f <- tempfile(fileext = ".txt")
  writeBin(charToRaw(enc2utf8("zug \u00e4pfel birne\n")), f)   # UTF-8 bytes on every OS
  qda_import(f)
  w <- qda_words(n = Inf, stopwords = FALSE)
  expect_identical(w$word, c("birne", "zug", "\u00e4pfel"))   # all n = 1: a < z < \u00e4 (bytes)
})

test_that("F-7: the summary pen in the summary grid has a translated label", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  cid <- qda_code_add("Karriere")$id
  qda_code(1, cid, segment = 1)
  qda_summary_set(cid, 1, "Kurz gesagt")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    smx <- htmltools::renderTags(output$sum_matrix)$html
    expect_true(grepl('class="sumpen" aria-label="Zusammenfassung geschrieben"', smx, fixed = TRUE))
    expect_false(grepl('aria-label="summary"', smx, fixed = TRUE))
  })
})

test_that("F-8: qda_intercoder_copy() refuses the open project under another name", {
  p <- new_project(); on.exit(qda_close())
  qda_code_add("A")
  other <- file.path(dirname(p), "Anderer-Name.jellyqda")
  skip_if_not(isTRUE(suppressWarnings(file.link(p, other))), "no hard links here")
  skip_if(is.null(jellyqda:::.file_id(p)), "file system without inode numbers")
  expect_error(qda_intercoder_copy(other, overwrite = TRUE), "cannot replace the active project")
  expect_true(file.exists(other))
  expect_identical(qda_codes()$label, "A")
})

test_that("ST-23: qda_code_guide() returns the same columns whether the guideline changed or not", {
  new_project(); on.exit(qda_close())
  qda_code_add("A")
  changed <- qda_code_guide("A", rule = "R")
  unchanged <- qda_code_guide("A", rule = "R")                     # no-op path (ST-16)
  expect_identical(names(unchanged), names(changed))
  expect_identical(names(changed), c("id", "label", "definition", "anchor", "coding_rule"))
  expect_identical(unchanged$coding_rule, "R")
})

test_that("ST-24: an undoable event without description and without label does not break history or undo", {
  new_project(); on.exit(qda_close())
  qda_code_add("A")
  before <- jellyqda:::.snapshot_rows("codes", 1L)
  DBI::dbExecute(qda_con(), "UPDATE codes SET label = 'B' WHERE id = 1")
  # an undoable action logged without desc and without label in the details
  after <- jellyqda:::.snapshot_rows("codes", 1L)
  jellyqda:::log_event("case_add", list(code_id = 1L),
                       changes = list(jellyqda:::.change_record("codes", before, after)))
  expect_identical(qda_history()$undo, "Fall angelegt")            # before: "subscript out of bounds"
  undone <- qda_undo()
  expect_identical(undone$detail, "Fall angelegt")
  expect_identical(qda_codes()$label, "A")
  expect_identical(qda_history()$redo, "Fall angelegt")            # undo was logged: history not blocked
  # an action name without entry in .ACTION_DE: the name itself, no error
  expect_identical(jellyqda:::.describe_event("no_such_action", "{}"), "no_such_action")
})

test_that("F-10: every undoable action has a German label with an English translation", {
  labels <- jellyqda:::.ACTION_DE
  expect_identical(setdiff(jellyqda:::.UNDOABLE, names(labels)), character())
  expect_identical(setdiff(unname(labels), names(jellyqda:::.I18N_EN)), character())
  old <- options(jellyqda.lang = "en"); on.exit(options(old))
  expect_identical(jellyqda:::.describe_event("case_var_set", '{"key":"Alter"}'), "Case variable set: 'Alter'")
})
