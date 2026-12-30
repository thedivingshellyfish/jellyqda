# The installation script is not part of the package: it is read from the source folder.

test_that("install_jellyqda.R installs every package of Imports (OC-9)", {
  script <- test_path("..", "..", "install_jellyqda.R")
  skip_if_not(file.exists(script), "only in the source folder")
  calls <- as.list(parse(script, encoding = "UTF-8")[[1]][[2]])   # what stands in local({ ... })
  is_list <- vapply(calls, function(call) is.call(call) && identical(call[[1]], quote(`<-`)) &&
                      identical(call[[2]], quote(needed)), logical(1))
  needed <- eval(calls[is_list][[1]][[3]])
  imports <- read.dcf(test_path("..", "..", "DESCRIPTION"), "Imports")[1]
  imports <- trimws(sub("[(].*", "", strsplit(imports, ",")[[1]]))
  expect_setequal(needed, setdiff(imports, c("stats", "tools", "utils")))   # these come with R
})
