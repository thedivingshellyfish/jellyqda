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
