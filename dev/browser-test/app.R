# jellyqda :: dev/browser-test/app.R -- start the app on a small invented project
#
#   Rscript dev/browser-test/app.R <port> <source folder of jellyqda> <MB of the original>
#
# Started by dev/browser-test/typing.js. Prints "DB <path>" when the project is
# there. A large original makes the backup of Ctrl+S slow, as in real projects.

a <- commandArgs(trailingOnly = TRUE)
suppressMessages(pkgload::load_all(a[2], quiet = TRUE, helpers = FALSE))
folder <- tempfile("browser-test"); dir.create(folder)
interview <- file.path(folder, "Interview.txt")
writeLines(c("I: Eine erfundene Frage.", "", "P: Eine erfundene Antwort.", "", strrep("Wort ", 200)), interview)
qda_open(file.path(folder, "test.jellyqda"), auto_snapshot = Inf)
qda_import(interview)
qda_code_add("A")
qda_code(1, "A", segment = 1)
qda_memo_add("alt")
original <- list.files(file.path(folder, "originals"), full.names = TRUE)[1]
writeBin(as.raw(sample(0:255, as.numeric(a[3]) * 1e6, replace = TRUE)), original)
cat("DB", file.path(folder, "test.jellyqda"), "\n")
qda_app(port = as.integer(a[1]), open = FALSE, lang = "de")
Sys.sleep(60)   # after quitting: the project goes with R, typing.js reads it first
