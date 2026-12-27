# Findings of the triage of 2026-12-26, 7th run: stress test (ST-68 to ST-71, ST-73),
# engineering audit (EN-45, EN-46), daily audit (F-28). What happens in the browser only
# (ST-72, F-29, Esc in ST-70) is checked by dev/browser-test/typing.js.

server <- jellyqda:::.jellyqda_server
env <- jellyqda:::.jellyqda_env
language <- jellyqda:::.jq_i18n
forget_kept <- function() { env$rescue_note <- NULL; env$kept_pseudonyms <- NULL }

test_that("only some cases hold both spellings of a variable: the others keep their value (ST-68, EN-45)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext(c("interview_01.txt", "interview_02.md"))); qda_code_add("A")
  qda_code(1, "A", segment = 1); qda_code(2, "A", segment = 1)
  qda_case_add("P1", 1); qda_case_add("P2", 2)
  one <- "T\u00fcr"; two <- "Tu\u0308r"
  json <- as.character(jsonlite::toJSON(list(variables = stats::setNames(list("a", "z"), c(one, two))), auto_unbox = TRUE))
  DBI::dbExecute(jellyqda:::qda_con(), "UPDATE cases SET meta_json = ? WHERE name = 'P1'", params = list(json))
  qda_case_set_var("P2", one, "b")
  expect_equal(names(qda_case_matrix(two, unit = "case"))[-(1:3)], c("b", "z"))
  expect_equal(names(qda_case_matrix(one, unit = "case"))[-(1:3)], c("a", "b"))
  expect_equal(names(qda_case_matrix("nichts", unit = "case"))[-(1:3)], "(ohne)")
})

test_that("an active list of pseudonyms survives 'Rescue project', for one page and not in a file (ST-69)", {
  skip_on_os("windows")   # an open file cannot be deleted there
  path <- new_project(); on.exit({ qda_close(); forget_kept() }, add = TRUE)
  shiny::testServer(server, {
    session$setInputs(pseudo_text = "Anna = [A]", pseudo_word = TRUE, pseudo_case = FALSE)
    session$setInputs(pseudo_ok = 1)
    file.remove(path)
    session$setInputs(rescue_btn = 1)
  })
  expect_match(env$rescue_note, "1 Name(n)", fixed = TRUE)
  shiny::testServer(server, {
    expect_equal(names(rv$pseudo), "Anna"); expect_equal(rv$pseudo_lines, "Anna = [A]")
  })
  shiny::testServer(server, expect_null(rv$pseudo))
  expect_false(any(grepl("Anna", readLines(jellyqda:::project_path(), warn = FALSE, skipNul = TRUE), fixed = TRUE, useBytes = TRUE)))
})

test_that("'Reset layout' and the other language save what is typed and keep the pseudonyms", {
  skip_on_cran()   # slow
  old_lang <- language$lang
  new_project(); on.exit({ qda_close(); forget_kept(); language$lang <- old_lang }, add = TRUE)
  shiny::testServer(server, {
    session$setInputs(pseudo_text = "Anna = [A]", pseudo_word = TRUE, pseudo_case = FALSE)
    session$setInputs(pseudo_ok = 1)
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(rescue_texts = list(memo = list(text = "angefangen", title = ""), loose = "in der Leiste"))
    session$setInputs(layout_reset = 1)
  })
  expect_equal(qda_memos()$text_, "angefangen")
  expect_match(env$rescue_note, "in der Leiste", fixed = TRUE)
  env$rescue_note <- NULL
  shiny::testServer(server, {
    expect_equal(names(rv$pseudo), "Anna")
    session$setInputs(rescue_texts = list())
    session$setInputs(switch_lang = "xx")   # not a language: nothing happens
    expect_null(env$kept_pseudonyms)
    session$setInputs(switch_lang = "en")
  })
  expect_equal(names(env$kept_pseudonyms$key_list), "Anna")
  expect_null(env$rescue_note)              # nothing was typed: no message
  expect_equal(language$lang, "en")
})

test_that("the coding guideline does not close by Esc or a click beside it (ST-70)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_code_add("A"); shown <- NULL
  local_mocked_bindings(showModal = function(ui, ...) shown <<- as.character(ui), .package = "shiny")
  shiny::testServer(server, session$setInputs(guide_code = 1))
  expect_match(shown, "data-bs-backdrop=\"static\"", fixed = TRUE)
  expect_match(shown, "data-bs-keyboard=\"false\"", fixed = TRUE)
})

test_that("'Rescue project' in a second window joins the rescued project (ST-71, EN-46)", {
  skip_on_os("windows")
  path <- new_project(); on.exit({ qda_close(); forget_kept() }, add = TRUE)
  file.remove(path); rescued <- suppressMessages(qda_rescue(.default_rescue_path()))   # the first window
  shiny::testServer(server, {
    session$setInputs(new_memo = list(kind = "project"))
    session$setInputs(rescue_texts = list(memo = list(text = "im zweiten Fenster", title = "")))
    session$setInputs(rescue_btn = 1)
  })
  expect_equal(jellyqda:::project_path(), rescued)
  expect_length(list.files(dirname(path), "[.]jellyqda$"), 1)
  expect_equal(qda_memos()$text_, "im zweiten Fenster")
  expect_match(env$rescue_note, basename(rescued), fixed = TRUE)
})

test_that("qda_rescue() takes the home folder if the folder cannot be written to (ST-73)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_code_add("A")
  home <- tempfile("home"); dir.create(home)
  old_home <- Sys.getenv("HOME"); Sys.setenv(HOME = home); on.exit(Sys.setenv(HOME = old_home), add = TRUE)
  skip_if_not(identical(normalizePath(path.expand("~")), normalizePath(home)), "path.expand() does not follow HOME")
  local_mocked_bindings(.can_write_to = function(folder) FALSE, .package = "jellyqda")
  rescued <- suppressMessages(qda_rescue(.default_rescue_path()))
  expect_equal(normalizePath(dirname(rescued)), normalizePath(home))
  expect_equal(qda_codes()$label, "A")
})

test_that("a folder is tried out without leaving a file behind (ST-73)", {
  folder <- tempfile("[a] "); dir.create(folder)
  expect_true(jellyqda:::.can_write_to(folder))
  expect_length(list.files(folder, all.files = TRUE, no.. = TRUE), 0)
  expect_false(jellyqda:::.can_write_to(file.path(folder, "gone")))
  skip_on_os("windows")
  Sys.chmod(folder, "0555"); on.exit(Sys.chmod(folder, "0755"), add = TRUE)
  skip_if(file.access(folder, 2) == 0, "this user may write everywhere")
  expect_false(jellyqda:::.can_write_to(folder))
})

test_that("comment and Mayring fields saved with one click are one undo step (F-28)", {
  skip_on_cran()   # slow
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 2)
  texts <- function() { row <- qda_codings(); c(row$memo, row$paraphrase, row$generalization) }
  steps <- qda_history()$n_undo
  shiny::testServer(server, {
    session$setInputs(save_coding_fields = list(id = 1L, memo = "k", paraphrase = "p", generalization = "g"))
  })
  expect_equal(qda_history()$n_undo, steps + 1)
  qda_undo(); expect_equal(texts(), c("", "", ""))
  qda_redo(); expect_equal(texts(), c("k", "p", "g"))
  # only one of them has changed: still one step, and the other text stays
  jellyqda:::.save_coding_texts(1, comment = "neu", paraphrase = "p")
  expect_equal(qda_history()$n_undo, steps + 2); expect_equal(texts(), c("neu", "p", "g"))
})

test_that("the Mayring table shows what was saved and coded since the window was opened first", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("A"); qda_code(1, "A", segment = 2)
  shiny::testServer(server, {
    session$setInputs(analysis_btn = 1); invisible(output$mayring_table)
    session$setInputs(mayring_save = list(id = 1L, field = "paraphrase", value = "gespeichert"))
    qda_code(1, "A", segment = 3)
    session$setInputs(analysis_btn = 2)
    expect_match(output$mayring_table$html, "gespeichert", fixed = TRUE)
    expect_match(output$mayring_table$html, "data-mayid=\"2\"", fixed = TRUE)
  })
})
