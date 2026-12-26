# Starting the app without a browser: qda_app(), and the two entries of the RStudio
# menu "Addins" (OF-1)

test_that("qda_app() starts on this computer only and opens the page where it was asked to", {
  new_project(); on.exit(qda_close(), add = TRUE)
  language <- jellyqda:::.jq_i18n; old_language <- language$lang; on.exit(language$lang <- old_language, add = TRUE)
  started <- NULL; opened <- character()
  local_mocked_bindings(runApp = function(app, ...) started <<- list(app = app, ...), .package = "shiny")
  local_mocked_bindings(browseURL = function(url, ...) opened <<- c(opened, paste("browser", url)), .package = "utils")
  address <- "http://127.0.0.1:1234"

  expect_null(qda_app(port = 1234, lang = "en"))
  expect_s3_class(started$app, "shiny.appobj")
  expect_equal(started$host, "127.0.0.1"); expect_equal(started$port, 1234)
  expect_equal(language$lang, "en")
  expect_message(started$launch.browser(address), address, fixed = TRUE)
  expect_equal(opened, paste("browser", address))

  # open = FALSE: only started
  qda_app(open = FALSE)
  expect_false(started$launch.browser)

  # the viewer of RStudio, if there is one
  skip_if_not_installed("rstudioapi")
  in_rstudio <- TRUE
  local_mocked_bindings(isAvailable = function(...) in_rstudio,
                        viewer = function(url, ...) opened <<- c(opened, paste("viewer", url)), .package = "rstudioapi")
  qda_app(new_window = FALSE)
  suppressMessages(started$launch.browser(address))
  in_rstudio <- FALSE
  suppressMessages(started$launch.browser(address))
  expect_equal(opened[-1], paste(c("viewer", "browser"), address))
})

test_that("the RStudio addins make a backup and print the numbers, or say that no project is open", {
  expect_message(expect_null(jellyqda:::qda_addin_backup()), "qda_open(path)", fixed = TRUE)
  expect_message(expect_null(jellyqda:::qda_addin_stats()), "qda_open(path)", fixed = TRUE)
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(ext("interview_01.txt"))
  expect_true(file.exists(suppressMessages(jellyqda:::qda_addin_backup())))
  expect_message(jellyqda:::qda_addin_stats(), "n_sources")
  # the menu entries point at functions that exist
  entries <- read.dcf(system.file("rstudio", "addins.dcf", package = "jellyqda"), fields = "Binding")
  for (entry in entries[, "Binding"]) expect_true(is.function(get(entry, asNamespace("jellyqda"))))
})
