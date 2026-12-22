# Narrow windows (since 0.12.0): view bar, menu button and the hooks that lead
# to the panel in view. The layout itself needs a browser; here: everything
# js/20-narrow-view.js and css/13-narrow-view.css rely on is in the page.

test_that("the view bar has one button per panel, with symbol and text", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  html <- htmltools::renderTags(jellyqda:::.jellyqda_ui())$html
  panels <- sub('id="', "", regmatches(html, gregexpr('id="panel-[a-z]+', html))[[1]], fixed = TRUE)
  views <- sub('data-view="', "", regmatches(html, gregexpr('data-view="panel-[a-z]+', html))[[1]], fixed = TRUE)
  expect_length(views, 7L)
  expect_setequal(views, panels)
  # symbol AND text on every button, no name repeated
  bar <- regmatches(html, regexpr('(?s)<nav class="viewbar".*?</nav>', html, perl = TRUE))
  labels <- regmatches(bar, gregexpr("(?<=<span>)[^<]+", bar, perl = TRUE))[[1]]
  expect_length(labels, 8L)                # 7 panels + "More"
  expect_false(anyDuplicated(labels) > 0)
  expect_equal(lengths(regmatches(bar, gregexpr("<svg", bar, fixed = TRUE))), 8L)
})

test_that("menu button: closed at first, with a name for screen readers", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  html <- htmltools::renderTags(jellyqda:::.jellyqda_ui())$html
  button <- regmatches(html, regexpr('<button class="topmenu"[^>]*>', html))
  expect_match(button, 'aria-expanded="false"', fixed = TRUE)
  expect_match(button, 'aria-label="[^"]+"')
})

test_that("opening a panel and jumping to a passage go through the view", {
  read_part <- function(...) {
    paste(readLines(system.file("app", "www", ..., package = "jellyqda"), encoding = "UTF-8"), collapse = "\n")
  }
  display <- read_part("js", "08-display.js")
  expect_equal(lengths(regmatches(display, gregexpr("if (jqShowView(id)) return;", display, fixed = TRUE))), 2L)
  expect_match(read_part("js", "10-server-messages.js"), "jqNarrowGo('panel-browser')", fixed = TRUE)
  # both files use the same class names
  script <- read_part("js", "20-narrow-view.js")
  style <- read_part("css", "13-narrow-view.css")
  for (name in c("jq-compact", "jq-middle", "jq-narrow", "jq-noside", "jq-menuopen", "jq-pkopen", "inview")) {
    expect_match(script, name, fixed = TRUE)
    expect_match(style, paste0(".", name), fixed = TRUE)
  }
})

test_that("the wide window is untouched: every layout rule names a narrow step", {
  style <- readLines(system.file("app", "www", "css", "13-narrow-view.css", package = "jellyqda"), encoding = "UTF-8")
  text <- gsub("(?s)/\\*.*?\\*/", "", paste(style, collapse = "\n"), perl = TRUE)
  selectors <- trimws(unlist(strsplit(gsub("\\{[^}]*\\}", "\n;;", text), ";;", fixed = TRUE)))
  selectors <- trimws(unlist(strsplit(selectors[nzchar(selectors)], ",(?![^(]*\\))", perl = TRUE)))
  own <- "^(\\[data-bs-theme=\"dark\"\\] )?\\.(viewbar|viewextra|topmenu|pk-more)"
  narrow <- "\\.jq-(compact|middle|narrow|noside)"
  expect_equal(selectors[!grepl(own, selectors) & !grepl(narrow, selectors)], character())
})
