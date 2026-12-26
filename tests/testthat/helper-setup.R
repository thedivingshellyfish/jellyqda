# Most tests check German UI texts (the source language of the catalogue);
# test-i18n.R switches to English explicitly.
# no cache of bslib in the home folder (CRAN, EN-56)
options(jellyqda.lang = "de", sass.cache = FALSE)

ext <- function(f) system.file("extdata", f, package = "jellyqda")

new_project <- function(auto_snapshot = Inf) {
  d <- tempfile("qda-test-")
  dir.create(d, recursive = TRUE)
  p <- file.path(d, "testprojekt.jellyqda")
  qda_open(p, auto_snapshot = auto_snapshot, backup_dir = file.path(d, "jellyqda-backups"))
  p
}
