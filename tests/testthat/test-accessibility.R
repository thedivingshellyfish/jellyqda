# Accessibility of the app: contrast, keyboard, names for screen readers (OT-5, OT-7)

contrast <- function(a, b) {   # WCAG 2.2, contrast ratio of two colours
  luminance <- function(color) {
    channels <- grDevices::col2rgb(color)[, 1] / 255
    linear <- ifelse(channels <= 0.04045, channels / 12.92, ((channels + 0.055) / 1.055)^2.4)
    sum(linear * c(0.2126, 0.7152, 0.0722))
  }
  l <- sort(c(luminance(a), luminance(b)))
  (l[2] + 0.05) / (l[1] + 0.05)
}

test_that("text on every code colour reaches a contrast of 4.5 : 1 (OT-5)", {
  set.seed(1)
  colors <- c(.PALETTE, "#000000", "#ffffff", "#757575", "#767676", "#777777",
              grDevices::rgb(matrix(sample(0:255, 3 * 500, TRUE), ncol = 3), maxColorValue = 255))
  texts <- .text_on(colors)
  expect_true(all(mapply(contrast, colors, texts) >= 4.5))
  expect_equal(.text_on("#0072B2"), "#ffffff")
  expect_match(.code_colors("#0072B2"), "^#0072B2;--t:#ffffff;--s:")
  expect_match(.code_colors("red;}</style>"), "^#E69F00;")            # not from a project file as it is
})

test_that("documents, codes, codings and hits can be reached with the keyboard (OT-7)", {
  skip_on_cran()   # slow
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("Team"); qda_code(1, "Team", segment = 3)
  as_html <- function(x) htmltools::renderTags(x)$html
  reachable <- function(html) lengths(regmatches(html, gregexpr('class="[^"]*keyrow[^"]*" role="button" tabindex="0"', html)))
  shiny::testServer(jellyqda:::.jellyqda_server, {
    expect_equal(reachable(as_html(output$doc_tree)), 1L)
    expect_no_match(as_html(output$doc_tree), "aria-current")
    session$setInputs(open_source = 1L)
    expect_match(as_html(output$doc_tree), 'tabindex="0" aria-current="true">interview_01.txt', fixed = TRUE)
    expect_equal(reachable(as_html(output$code_tree)), 1L)
    session$setInputs(search_q = "small", search_btn = 1)
    expect_gt(reachable(as_html(output$search_results)), 0)
  })
})

test_that("window, text and case fields have names (OT-5)", {
  skip_on_cran()   # slow
  skip_if_not_installed("shiny")
  title <- function() regmatches(html <- as.character(htmltools::renderTags(.jellyqda_ui())$head), regexpr("<title>[^<]*", html))
  expect_equal(title(), "<title>jellyqda")
  new_project(); on.exit(qda_close(), add = TRUE)
  expect_equal(title(), "<title>testprojekt \u2013 jellyqda")
  expect_match(htmltools::renderTags(.jellyqda_ui())$html, '<div class="docarea" tabindex="0" role="region" aria-label="Dokument-Browser">', fixed = TRUE)
  qda_import(ext("interview_01.txt")); qda_source_set_var(1, "person", "P1"); qda_case_add("A")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(cases_btn = 1)
    html <- htmltools::renderTags(output$cases_body)$html
    for (id in c("case_new", "case_var_key", "case_rename")) {
      expect_match(html, sprintf('id="%s-label" for="%s">\\s*<span class="visually-hidden">[^<]+', id, id))
    }
  })
})

test_that("the two lists in the document panel are plain ones with a name (OT-8)", {
  page <- xml2::read_html(as.character(jellyqda:::.jellyqda_ui()))
  for (id in c("import_segrule", "var_doc")) {
    list <- xml2::xml_find_all(page, sprintf("//select[@id='%s']", id))
    expect_length(list, 1)
    expect_no_match(xml2::xml_attr(list, "class"), "selectize|shiny-input-select-hidden")
    expect_length(xml2::xml_find_all(page, sprintf("//script[@data-for='%s']", id)), 0)   # selectize settings
    expect_length(xml2::xml_find_all(page, sprintf("//label[@for='%s']", id)), 1)
  }
})

test_that("each table with clickable cells has one tab stop, hits in context have one each (OT-12)", {
  skip_on_cran()   # slow
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt")); qda_code_add("Team"); qda_code_add("Work"); qda_code(1, "Team", segment = 3)
  as_page <- function(x) xml2::read_html(paste0("<div>", htmltools::renderTags(x)$html, "</div>"))
  stops <- function(x, class) xml2::xml_attr(xml2::xml_find_all(as_page(x), sprintf("//td[starts-with(@class, '%s')]", class)), "tabindex")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    expect_equal(stops(output$sum_matrix, "sumcell"), c("0", "-1"))
    expect_equal(stops(output$matrix_panel, "mxcell"), c("0", "-1"))
    session$setInputs(kwic_q = "small", kwic_src = "", kwic_whole = FALSE)
    page <- as_page(output$kwic_table)
    rows <- length(xml2::xml_find_all(page, "//tr[@data-kwicsrc]"))
    expect_gt(rows, 0)
    expect_length(xml2::xml_find_all(page, "//tr[@data-kwicsrc]//span[@class='keyrow' and @tabindex='0']"), rows)
  })
})
