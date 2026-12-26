test_that("a case variable called like a column of qda_cases() overwrites nothing (A-19)", {
  for (variable in c("id", "name", "description", "documents", "passages", "sources", "case", "source")) {
    new_project()
    qda_import(ext(c("interview_01.txt", "interview_02.md"))); qda_code_add("A")
    qda_code(1, "A", segment = 1); qda_code(2, "A", segment = 1)
    qda_case_add("P1", 1); qda_case_add("P2", 2)
    before <- qda_cases()
    qda_case_set_var("P1", variable, "z")
    expect_equal(lapply(as.list(qda_cases())[1:6], identity), lapply(as.list(before), identity), info = variable)
    expect_equal(unlist(qda_case_matrix(unit = "case")[1, c("P1", "P2")], use.names = FALSE), c(1, 1), info = variable)
    expect_equal(unlist(qda_case_matrix(variable, unit = "case")[1, c("z", "(ohne)")], use.names = FALSE), c(1, 1), info = variable)
    members <- jellyqda:::.cases_table()
    expect_equal(members$case, c("P1", "P2"), info = variable)
    expect_true("z" %in% unlist(members), info = variable)
    html <- jellyqda:::.report_cases_html(jellyqda:::.code_tree(qda_codes()), jellyqda:::.html_escape)
    expect_match(html, "<b>P2</b>", fixed = TRUE, info = variable)
    expect_match(html, "<td>z</td>", fixed = TRUE, info = variable)
    qda_close()
  }
})

test_that("cases built from a document variable called \"id\" keep their codings and stay apart in the app (A-19)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext(c("interview_01.txt", "interview_02.md", "interview_03.docx"))); qda_code_add("A")
  qda_code(1, "A", segment = 1); qda_code(2, "A", segment = 1); qda_code(2, "A", segment = 2)
  for (i in 1:3) qda_source_set_var(i, "id", c("3", "1", "2")[i])
  qda_cases_from_variable("id")
  expected <- c(`1` = 2, `2` = 0, `3` = 1)
  expect_equal(unlist(qda_case_matrix(unit = "case")[1, names(expected)]), expected)
  expect_equal(unlist(qda_case_matrix("id", unit = "case")[1, names(expected)]), expected)
  cases <- qda_cases()
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(case_sel = "0")   # the app ignores the first choice after the start
    session$setInputs(case_sel = as.character(cases$id[cases$name == "3"]))
    session$setInputs(case_delete_btn = 1)
  })
  expect_equal(qda_cases()$name, c("1", "2"))
})
