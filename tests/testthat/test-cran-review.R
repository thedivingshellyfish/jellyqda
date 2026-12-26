# Rules CRAN checks by hand (review of 0.11.0, December 2026); R CMD check does not
# report them (T-168, OF-7). How the functions behave without a path: test-cran-rules.R

description <- function() gsub("\\s+", " ", utils::packageDescription("jellyqda")$Description)

test_that("references in DESCRIPTION read: authors (year) <doi:...>", {
  wrong <- regmatches(description(), gregexpr("\\([^()<>]*[A-Za-z] [0-9]{4}\\) <[^>]*>", description()))[[1]]
  expect_equal(wrong, character())
  expect_match(description(), "\\([0-9]{4}\\) <doi:")
})

test_that("only names of software and packages stand in single quotes", {
  quoted <- regmatches(description(), gregexpr("(?<![A-Za-z])'[^' ]+'", description(), perl = TRUE))[[1]]
  expect_equal(setdiff(quoted, c("'Word'", "'Excel'", "'SQLite'", "'shiny'", "'RStudio'")), character())
})

test_that("no function writes to the console with print() or cat()", {
  calls_console <- function(code) {
    if (is.call(code)) {
      name <- if (is.name(code[[1]])) as.character(code[[1]]) else ""
      # print(x, target = file) of officer writes a file; capture.output() catches the rest
      if (name %in% c("print", "cat") && !any(c("target", "file") %in% names(code))) return(TRUE)
      if (identical(code[[1]], quote(utils::capture.output))) return(FALSE)
    }
    if (is.call(code) || is.pairlist(code) || is.expression(code)) {
      return(any(vapply(as.list(code), function(part) !missing(part) && calls_console(part), logical(1))))
    }
    FALSE
  }
  space <- asNamespace("jellyqda")
  functions <- Filter(function(name) is.function(get(name, space)), ls(space, all.names = TRUE))
  found <- Filter(function(name) calls_console(body(get(name, space))), functions)
  expect_equal(found, character())
})

test_that("functions that write files have no default path", {
  for (name in c("qda_export", "qda_export_qdpx", "qda_backup", "qda_rescue")) {
    expect_true(identical(formals(name, envir = asNamespace("jellyqda"))$path, quote(expr = )), label = name)
  }
})

test_that("README.md links to no file that is missing in the package (EN-60)", {
  readme <- test_path("..", "..", "README.md")
  skip_if_not(file.exists(readme))   # R CMD check runs the tests without the source folder
  text <- paste(readLines(readme, encoding = "UTF-8", warn = FALSE), collapse = "\n")
  links <- regmatches(text, gregexpr("(?<=\\]\\()[^)# ]+", text, perl = TRUE))[[1]]
  expect_equal(grep("^(https?|mailto):", links, invert = TRUE, value = TRUE), character())
})
