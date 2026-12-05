# Toolbar of qda_app() (since 0.11.0): links to the web extras (assistant,
# converter) and the dark mode button with the diving jellyfish.

test_that("toolbar links to assistant and converter: new tab, no referrer, page language", {
  skip_if_not_installed("shiny")
  for (lang in c("en", "de")) {
    a <- htmltools::renderTags(jellyqda:::.jq_weblink("assistant", lang))$html
    k <- htmltools::renderTags(jellyqda:::.jq_weblink("converter", lang))$html
    suffix <- if (lang == "de") "de/" else ""
    expect_true(grepl(paste0('href="', jellyqda:::.JQ_WEB_ASSISTANT, suffix, '"'), a, fixed = TRUE), info = lang)
    expect_true(grepl(paste0('href="', jellyqda:::.JQ_WEB_CONVERTER, suffix, '"'), k, fixed = TRUE), info = lang)
    for (h in c(a, k)) {
      expect_match(h, 'target="_blank"', fixed = TRUE)
      expect_match(h, 'rel="noopener noreferrer"', fixed = TRUE)
      expect_match(h, "<svg")                     # icon is inline SVG (offline)
    }
  }
  # only the project's own website, over https
  for (u in c(jellyqda:::.JQ_WEB_ASSISTANT, jellyqda:::.JQ_WEB_CONVERTER)) {
    expect_match(u, "^https://thedivingshellyfish\\.github\\.io/jellyqda-[a-z]+/$")
  }
})

test_that("the app's toolbar has both web links and the jellyfish dark mode button", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  html <- htmltools::renderTags(jellyqda:::.jellyqda_ui())$html
  expect_match(html, "jellyqda-assistant/", fixed = TRUE)
  expect_match(html, "jellyqda-converter/", fixed = TRUE)
  expect_match(html, 'class="symbtn divebtn"', fixed = TRUE)
  expect_match(html, 'class="jq-dive"', fixed = TRUE)   # the jellyfish SVG
  expect_match(html, 'aria-pressed="false"', fixed = TRUE)
})

test_that("default layout: memos right, collapsed tables below the browser, togglers are buttons", {
  skip_if_not_installed("shiny")
  new_project(); on.exit(qda_close(), add = TRUE)
  html <- htmltools::renderTags(jellyqda:::.jellyqda_ui())$html
  # panel ids in document order per column
  col <- function(name) {
    a <- regexpr(sprintf('data-pane="%s"', name), html, fixed = TRUE)
    rest <- substring(html, a)
    nxt <- regexpr('class="(colhandle|pane )', substring(rest, 2))
    part <- if (nxt > 0) substring(rest, 1, nxt) else rest
    regmatches(part, gregexpr('id="panel-[a-z]+"', part))[[1]]
  }
  expect_equal(col("left"), c('id="panel-docs"', 'id="panel-codes"'))
  expect_equal(col("center"), c('id="panel-browser"', 'id="panel-segs"', 'id="panel-summary"', 'id="panel-matrix"'))
  expect_equal(col("right"), 'id="panel-memos"')
  for (p in c("segs", "summary", "matrix")) {
    expect_match(html, sprintf('class="panel %s collapsed" id="panel-%s"', p, p), fixed = TRUE)
  }
  expect_match(html, 'class="panel browser" id="panel-browser"', fixed = TRUE)
  # every chevron is a keyboard-reachable button
  n_tog <- lengths(regmatches(html, gregexpr('class="toggler"', html, fixed = TRUE)))
  n_btn <- lengths(regmatches(html, gregexpr('class="toggler" data-toggle="panel-[a-z]+" role="button" tabindex="0"', html)))
  expect_equal(n_tog, 7L)
  expect_equal(n_btn, 7L)
})
