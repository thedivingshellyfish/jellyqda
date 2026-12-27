# Lists of the app act on exactly what they show: search hits, variables,
# variable filter, segment bar (findings BH-02 to BH-06 of the bug hunt)

# In: named texts. Out: nothing; an open project with one document per text and the code "K".
project_with <- function(...) {
  new_project(); texts <- c(...); folder <- tempfile("texts-"); dir.create(folder)
  for (name in names(texts)) {
    f <- file.path(folder, paste0(name, ".txt")); writeLines(texts[[name]], f, useBytes = TRUE); qda_import(f)
  }
  qda_code_add("K")
}
html_of <- function(rendered) as.character(rendered$html)
count <- function(pattern, text) lengths(regmatches(text, gregexpr(pattern, text)))

test_that("deleting a variable with | in its name deletes that one (BH-02)", {
  project_with(Alpha = "First source."); on.exit(qda_close(), add = TRUE)
  for (name in c("Team", "Team|Ort", "Team|Ort|2")) qda_source_set_var(1, name, "x")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(del_var = "1|Team|Ort")
    expect_equal(names(qda_source_vars(1)), c("Team", "Team|Ort|2"))
    session$setInputs(del_var = "1|Team")
    expect_equal(names(qda_source_vars(1)), "Team|Ort|2")
  })
})

test_that("the announced number of hits is the number coded, also over 200 (BH-03)", {
  skip_on_cran()   # slow
  on.exit(qda_close(), add = TRUE)
  for (n in c(199L, 200L, 201L, 202L)) {
    project_with(Beta = "moon", Gamma = paste(rep("Moon", n - 1L), collapse = " "))
    shiny::testServer(jellyqda:::.jellyqda_server, {
      session$setInputs(search_q = "Moon", search_btn = 1)
      html <- html_of(output$search_results)
      expect_match(html, sprintf("Alle %d Treffer", n), fixed = TRUE)
      expect_equal(count("data-gotopos", html), min(n, 200L))
      expect_equal(grepl(sprintf("200 von %d Treffern", n), html, fixed = TRUE), n > 200L)
      session$setInputs(autocode = list(code = 1, scope = "match"))
      expect_equal(nrow(qda_codings()), n)
      qda_undo(); expect_equal(nrow(qda_codings()), 0L)
    })
    qda_close()
  }
  new_project()
})

test_that("documents imported after the search are not coded along (BH-03)", {
  skip_on_cran()   # slow
  project_with(Beta = "Moon"); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(search_q = "Moon", search_btn = 1)
    f <- file.path(tempfile(), "late.txt"); dir.create(dirname(f)); writeLines("Moon Moon", f); qda_import(f)
    session$setInputs(autocode = list(code = 1, scope = "match"))
    expect_equal(qda_codings()$source_id, 1L)
  })
})

test_that("the variable filter tells = in names and values apart (BH-04)", {
  project_with(Alpha = "First.", Beta = "Second.", Gamma = "Third."); on.exit(qda_close(), add = TRUE)
  qda_source_set_var(1, "Group", "A=B"); qda_source_set_var(2, "Group", "A"); qda_source_set_var(3, "Group=A", "B")
  for (source in 1:3) qda_code(source, "K", start = 1, end = 3)
  choices <- jellyqda:::.var_filter_choices(jellyqda:::.all_source_vars())
  expect_equal(names(choices), c("Group=A", "Group=A=B", "Group=A=B"))   # same label, different pairs
  expect_equal(anyDuplicated(choices), 0L)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(open_source = 1)
    shown_for <- function(name, value) {
      session$setInputs(var_filter = as.character(jsonlite::toJSON(c(name, value))))
      html <- html_of(output$seg_panel); c("Alpha", "Beta", "Gamma")[vapply(c("Alpha", "Beta", "Gamma"), grepl, logical(1), html)]
    }
    expect_equal(shown_for("Group", "A=B"), "Alpha")
    expect_equal(shown_for("Group", "A"), "Beta")
    expect_equal(shown_for("Group=A", "B"), "Gamma")
    session$setInputs(var_filter = ""); expect_equal(count("data-goto=", html_of(output$seg_panel)), 3L)
  })
  expect_length(jellyqda:::.var_filter_choices(list(`1` = character())), 0L)
})

test_that("a jump to another document takes no cursor position along (BH-05)", {
  skip_on_cran()   # slow
  project_with(Alpha = "First source with sun.", Beta = "Second source. Moon and stars."); on.exit(qda_close(), add = TRUE)
  qda_code(2, "K", start = 1, end = 6)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    # every way to another document: list of codings, search hit, keyword in context / graphics, code matrix
    jumps <- list(list(goto_coding = 1), list(goto_pos = list(src = 2, pos = 16)),
                  list(kwic_goto = list(src = 2, pos = 16)), list(mx_cell = list(source = 2, code = 1)))
    for (jump in jumps) {
      session$setInputs(open_source = 1); session$setInputs(caret = list(pos = 9, t = stats::runif(1)))
      expect_match(html_of(output$segbar), "data-segact=\"split\"", fixed = TRUE)
      do.call(session$setInputs, jump)
      expect_equal(as.integer(rv$src), 2L, info = names(jump))
      expect_null(output$segbar$html, info = names(jump))
      session$setInputs(seg_action = list(act = "split", t = stats::runif(1)))
      expect_equal(DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM segments")$n, 0L, info = names(jump))
    }
    session$setInputs(caret = list(pos = 15, t = 1)); session$setInputs(seg_action = list(act = "split", t = 2))
    expect_equal(jellyqda:::.segments_for(2)$start, c(1L, 16L))           # after a click in Beta it works
  })
})

test_that("the places shown are the places coded: overlaps count once (BH-06)", {
  skip_on_cran()   # slow
  project_with(Alpha = "Banana", Beta = "\u0130stanbul ana"); on.exit(qda_close(), add = TRUE)
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(search_q = "ana", search_btn = 1)
    html <- html_of(output$search_results)
    shown <- as.integer(gsub("\\D", "", regmatches(html, gregexpr("data-pos=\"[0-9]+\"", html))[[1]]))
    expect_equal(shown, c(2L, 10L))
    session$setInputs(autocode = list(code = 1, scope = "match"))
    expect_equal(qda_codings()$start, shown)
  })
})
