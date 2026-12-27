# A prepared project file must not bring code or foreign pages into the app,
# the report or qda_view() (SECURITY.md; EN-14)

hostile_name <- "a\" data-hit=\"1\" onmouseover=\"b' data-hit='1"

test_that("quotation marks in names stay inside the attributes of report and view", {
  skip_if_not_installed("xml2")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines(c("hello world", "", "second part"), file)
  qda_import(file)
  qda_code_add(hostile_name); qda_code_add("Other"); qda_code_add("Sub", parent = "Other")
  qda_code(1, hostile_name, segment = 1); qda_code(1, "Other", segment = 1); qda_code(1, "Sub", segment = 2)
  report <- grep("html$", qda_export("report", .export_dir())$file, value = TRUE)
  pages <- list(xml2::read_html(report), xml2::read_html(qda_view(1, open = FALSE)),
                xml2::read_html(.render_doc_html(1)))
  for (page in pages) {
    expect_length(xml2::xml_find_all(page, "//*[@data-hit or @onmouseover]"), 0)
    titles <- xml2::xml_attr(xml2::xml_find_all(page, "//mark"), "title")
    expect_true(any(grepl(hostile_name, titles, fixed = TRUE)))        # the whole name is shown
  }
})

test_that("a colour that is no #RRGGBB never leaves the project file", {
  hostile_color <- "red;background:url(http://example.org/x)\" data-hit=\"1"
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines("hello world", file)
  qda_import(file); qda_code_add("Top"); qda_code_add("Sub", parent = "Top")
  qda_code(1, "Top", segment = 1); qda_code(1, "Sub", segment = 1)
  DBI::dbExecute(qda_con(), "UPDATE codes SET color = ?", params = list(hostile_color))
  expect_equal(qda_codes()$color, rep(.PALETTE[1], 2))
  report <- grep("html$", qda_export("report", .export_dir())$file, value = TRUE)
  html <- c(readLines(report, encoding = "UTF-8", warn = FALSE), qda_view(1, open = FALSE), .render_doc_html(1),
            as.character(qda_plot_network()), as.character(qda_plot_cooccurrence()), as.character(qda_plot_portrait()))
  expect_false(any(grepl("example.org", html, fixed = TRUE)))
  # merging does not take it over either
  qda_close(); new_project()
  suppressMessages(qda_merge(p))
  expect_equal(DBI::dbGetQuery(qda_con(), "SELECT color FROM codes")$color, rep(.PALETTE[1], 2))
})

test_that("a good colour and ordinary text stay as they are", {
  expect_equal(.safe_color(c("#56B4E9", "#abcdef", "red", NA, "#12345")),
               c("#56B4E9", "#abcdef", .PALETTE[1], .PALETTE[1], .PALETTE[1]))
  expect_equal(.html_escape("a < b & \"c\" 'd'\n"), "a &lt; b &amp; &quot;c&quot; &#39;d&#39;\n")
  expect_equal(.html_escape(character()), character())
})

test_that("app: the delete button of a case variable passes any name as text", {
  skip_on_cran()   # slow
  skip_if_not_installed("xml2")
  new_project(); on.exit(qda_close(), add = TRUE)
  file <- tempfile(fileext = ".txt"); writeLines("hello", file); qda_import(file)
  name <- "Role \"new\" ');stop();//"
  qda_case_add("Case"); qda_case_set_var("Case", name, "x")
  shiny::testServer(.jellyqda_server, {
    session$setInputs(cases_btn = 1, case_sel = as.character(qda_cases()$id[1]))
    page <- xml2::read_html(as.character(output$cases_body$html))
    click <- xml2::xml_attr(xml2::xml_find_first(page, "//button[contains(@onclick, 'case_var_del')]"), "onclick")
    argument <- sub("^Shiny\\.setInputValue\\('case_var_del', (.*), \\{priority: 'event'\\}\\)$", "\\1", click)
    expect_equal(jsonlite::fromJSON(argument), name)
  })
})
