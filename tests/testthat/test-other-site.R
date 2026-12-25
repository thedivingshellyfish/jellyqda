# OS-9: with shiny before 1.16.0 a page of another website could read the project.

connection <- function(origin, host = "127.0.0.1:4321", ...) {
  list(request = list(HTTP_ORIGIN = origin, HTTP_HOST = host, ...))
}

test_that("a page of another website is recognised, the app itself is not", {
  before <- Sys.getenv(c("RSTUDIO_PROGRAM_MODE", "RS_SERVER_URL"), names = TRUE)
  on.exit(do.call(Sys.setenv, as.list(before)))
  Sys.setenv(RSTUDIO_PROGRAM_MODE = "", RS_SERVER_URL = "")
  other <- function(session, version = "1.15.0") .from_other_site(session, package_version(version))
  expect_true(other(connection("https://example.org")))
  expect_true(other(connection("http://127.0.0.1:9999")))
  expect_true(other(connection("null")))
  expect_false(other(connection("http://127.0.0.1:4321")))
  expect_false(other(connection(NULL)))
  expect_false(other(connection("https://example.org", HTTP_X_FORWARDED_HOST = "example.org, proxy")))
  # shiny checks by itself since 1.16.0
  expect_false(other(connection("https://example.org"), "1.16.0"))
  Sys.setenv(RSTUDIO_PROGRAM_MODE = "server")
  expect_false(other(connection("https://example.org")))
})

test_that("the app says at the start that shiny is too old", {
  expect_message(jellyqda:::.hint_old_shiny(package_version("1.15.0")), "1.15.0")
  expect_no_message(jellyqda:::.hint_old_shiny(package_version("1.16.0")))
})
