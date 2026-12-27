# Wrong arguments of the graphics get a message of jellyqda, not a raw R error (ST-86)
test_that("qda_plot_*() check `file` and `x` (ST-86)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt")))
  for (plot in list(qda_plot_portrait, qda_plot_network, qda_plot_cooccurrence)) {
    for (file in list(NA, "", c("a.svg", "b.svg"), 1)) expect_error(plot(file = file), "`file` must be")
  }
  for (x in list(1, "interview_01.txt", mtcars)) {
    expect_error(qda_plot_portrait(x), "qda_plot_portrait(source = 1)", fixed = TRUE)
  }
  expect_match(as.character(qda_plot_portrait(source = 1)), "<svg")
})

test_that("network and co-occurrence refuse an `x` they cannot draw (ST-91)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt")))
  for (code in c("A", "B")) { qda_code_add(code); qda_code(1, code, segment = 1) }
  for (plot in list(qda_plot_network, qda_plot_cooccurrence)) {
    for (x in list(1, "interview_01.txt", mtcars, qda_portrait())) expect_error(plot(x), "(source = 1)", fixed = TRUE)
    for (x in list(NULL, qda_cooccurrence(), qda_cooccurrence()[0, ])) expect_match(as.character(plot(x)), "<svg")
  }
})

test_that("qda_plot_*(file = ) creates a missing folder, as qda_export() does (ST-91)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  suppressMessages(qda_import(ext("interview_01.txt")))
  for (plot in list(qda_plot_portrait, qda_plot_network, qda_plot_cooccurrence)) {
    file <- file.path(tempfile("graphics"), "a.svg")
    plot(file = file)
    expect_true(file.exists(file))
  }
})
