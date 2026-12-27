# Two windows have the same project open: a variable the other one has just set
# must not be lost (EN-23)

# run `change` while another program sets the variable `role` in `table`, in the
# moment before the step begins
with_other_window <- function(path, table, change) {
  begin <- jellyqda:::.begin_step
  testthat::with_mocked_bindings(change, .package = "jellyqda", .begin_step = function() {
    other <- DBI::dbConnect(RSQLite::SQLite(), path); on.exit(DBI::dbDisconnect(other))
    details <- jsonlite::parse_json(DBI::dbGetQuery(other, sprintf("SELECT meta_json FROM %s", table))$meta_json)
    details$variables$role <- "lead"
    DBI::dbExecute(other, sprintf("UPDATE %s SET meta_json = ?", table),
                   params = list(as.character(jsonlite::toJSON(details, auto_unbox = TRUE))))
    begin()
  })
}

test_that("variables of a document: the other window's change stays (EN-23)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_source_set_var(1, "city", "Kiel")
  with_other_window(path, "sources", qda_source_set_var(1, "age", "34"))
  expect_identical(qda_source_vars(1)[c("age", "role")], c(age = "34", role = "lead"))
  qda_undo()                                   # takes back only the own change
  expect_setequal(names(qda_source_vars(1)), c("city", "role"))
  with_other_window(path, "sources", qda_source_del_var(1, "city"))
  expect_identical(qda_source_vars(1), c(role = "lead"))
})

test_that("variables of a case: the other window's change stays (EN-23)", {
  path <- new_project(); on.exit(qda_close(), add = TRUE)
  qda_case_add("Person A")
  with_other_window(path, "cases", qda_case_set_var("Person A", "age", "34"))
  expect_identical(qda_case_vars("Person A")[c("age", "role")], c(age = "34", role = "lead"))
})

test_that("two windows that load again at the same time keep their own pseudonyms and message (ST-77)", {
  skip_on_cran()   # slow
  env <- jellyqda:::.jellyqda_env; server <- jellyqda:::.jellyqda_server
  new_project(); on.exit(qda_close(), add = TRUE)
  leave <- function(ticket, list_text, loose) shiny::testServer(server, {
    if (nzchar(list_text)) session$setInputs(pseudo_text = list_text, pseudo_word = TRUE, pseudo_case = TRUE, pseudo_ok = 1)
    session$setInputs(rescue_texts = list(loose = loose, ticket = ticket)); session$setInputs(layout_reset = 1)
  })
  leave("1-2", "Anna = [A]", "im ersten")
  leave("3-4", "", "im zweiten")   # before the first page is back
  leave("5-6", "Berta = [B]", "im dritten")
  first <- jellyqda:::.take_kept("1-2")
  expect_equal(names(first$kept_pseudonyms$key_list), "Anna"); expect_match(first$rescue_note, "im ersten", fixed = TRUE)
  expect_true(attr(first$kept_pseudonyms$key_list, "ignore_case"))   # the ticks come along (EN-47)
  second <- jellyqda:::.take_kept("3-4")
  expect_null(second$kept_pseudonyms); expect_match(second$rescue_note, "im zweiten", fixed = TRUE)
  expect_null(jellyqda:::.take_kept("1-2"))   # handed out once
  # a window without a ticket gets nothing from the others
  shiny::testServer(server, expect_null(rv$pseudo))
  expect_equal(names(jellyqda:::.take_kept("5-6")$kept_pseudonyms$key_list), "Berta")
  expect_length(env$kept_pages, 0)
})
