# Text typed in the app and its saved state (F-20, F-21). The drafts themselves live in the
# browser (inst/app/www/js/21-drafts.js); here only what the server sends.

test_that("summary grid: after undo the field shows the saved text (F-21)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_summary_set("A", 1, "alter Stand")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    session$setInputs(sum_text = "neuer Stand", sum_save_btn = 1)
    expect_match(output$sum_detail$html, "neuer Stand", fixed = TRUE)
    session$setInputs(undo_btn = 1)
    expect_match(output$sum_detail$html, "alter Stand", fixed = TRUE)
  })
})

test_that("summary grid: the field says which cell it belongs to, for the drafts (F-20)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(sum_cell = list(code = 1L, source = 1L))
    expect_match(output$sum_detail$html, 'data-sumkey="1_1"', fixed = TRUE)
  })
})

typed <- function(field, owner, text) list(key = paste(field, owner, sep = "|"), field = field, owner = owner, text = text)

test_that("Save also saves text that is being typed, and the backup holds it", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1)
  qda_memo_add("alt", title = "T")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    items <- list(typed("sum_text", "1_1", "Entwurf"), typed("memo_edit_memo_1", "", "neu"),
                  typed("cb_comment", "1", " Kommentar "), typed("cb_para", "1", "Paraphrase"))
    session$setInputs(save_btn = 1, typed_texts = list(items = items))
  })
  check <- function() {
    expect_equal(qda_summaries()$text_, "Entwurf")
    expect_equal(qda_memos()$text_, "neu"); expect_equal(qda_memos()$title, "T")
    expect_equal(qda_codings()$memo, "Kommentar"); expect_equal(qda_codings()$paraphrase, "Paraphrase")
  }
  check()
  backups <- list.files(default_backup_dir(), pattern = "[.]zip$", full.names = TRUE)
  newest <- backups[which.max(file.mtime(backups))]
  folder <- tempfile(); utils::unzip(newest, exdir = folder)
  qda_close(); suppressMessages(qda_open(list.files(folder, "[.]jellyqda$", full.names = TRUE, recursive = TRUE)[1]))
  check()
})

test_that("Save: one text that cannot be saved does not stop the others and is shown", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A")
  result <- jellyqda:::.save_typed_texts(list(typed("cb_comment", "99", "verwaist"), typed("sum_text", "1_1", "da"),
                                              typed("something_else", "", "x")))
  expect_equal(qda_summaries()$text_, "da")
  expect_equal(result$failed, list("cb_comment|99"))
  expect_match(result$problems, "verwaist", fixed = TRUE)
  expect_equal(result$saved, list(list(key = "sum_text|1_1", sent = "da", text = "da")))
})

test_that("Save: a comment typed in the memo panel and in the coding bar keeps both, one undo away", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1)
  jellyqda:::.save_typed_texts(list(typed("cb_comment", "1", "Leiste"), typed("memo_edit_cod_1", "", "Panel")))
  expect_equal(qda_codings()$memo, "Panel")
  qda_undo(); expect_equal(qda_codings()$memo, "Leiste")
})

test_that("Save: the browser sends the texts in a form that Shiny does not flatten", {
  js <- paste(readLines(system.file("app/www/js/21-drafts.js", package = "jellyqda"), encoding = "UTF-8"), collapse = "\n")
  expect_match(js, "setInputValue('typed_texts', {items: typed}", fixed = TRUE)
})

test_that("Ctrl+S clicks the button for real, so typed texts go out before the backup", {
  js <- paste(readLines(system.file("app/www/js/06-shortcuts.js", package = "jellyqda"), encoding = "UTF-8"), collapse = "\n")
  expect_false(grepl("$('#save_btn').click()", js, fixed = TRUE))
  expect_match(js, "saveBtn.click()", fixed = TRUE)
})

test_that("Save: the field knows its saved text before it is drawn again, so typing on is safe (ST-48)", {
  js <- paste(readLines(system.file("app/www/js/21-drafts.js", package = "jellyqda"), encoding = "UTF-8"), collapse = "\n")
  answer <- sub(".*'jellyqdaDraftsSaved'", "", js)
  expect_match(answer, "this.defaultValue = item.text", fixed = TRUE)
  expect_match(answer, "this.setAttribute('data-saved', item.text)", fixed = TRUE)
})

test_that("Save: an old draft does not replace a text that was saved later (EN-35)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 1)
  qda_coding_set_memo(1, "alt"); qda_summary_set("A", 1, "Zeile 1\r\nZeile 2")
  draft <- function(field, owner, text, base) c(typed(field, owner, text), base = base)
  qda_coding_set_memo(1, "neu")
  result <- jellyqda:::.save_typed_texts(list(draft("cb_comment", "1", "alter Entwurf", "alt"),
                                              draft("sum_text", "1_1", "weiter", "Zeile 1\nZeile 2")))
  expect_equal(qda_codings()$memo, "neu")
  expect_equal(result$failed, list("cb_comment|1"))
  expect_match(result$problems, "alter Entwurf", fixed = TRUE)
  expect_equal(qda_summaries()$text_, "weiter")      # only the line breaks differ: saved
  # the coding is gone: the message says that, not that another text is there
  qda_coding_delete(1)
  result <- jellyqda:::.save_typed_texts(list(draft("cb_comment", "1", "alter Entwurf", "neu")))
  expect_match(result$problems, "#1 .*alter Entwurf")
  expect_no_match(result$problems, "inzwischen|by now")
})

test_that("Save: the browser sends the text the draft began with (EN-35)", {
  js <- paste(readLines(system.file("app/www/js/21-drafts.js", package = "jellyqda"), encoding = "UTF-8"), collapse = "\n")
  expect_match(js, "base: jqDrafts[key].base", fixed = TRUE)
})
