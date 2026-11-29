# Byte order marks and UTF-16 at import (R/import.R: .read_text_file,
# .normalize_text) and in the REFI-QDA export of older projects
# (R/export_qdpx.R).

bom_file <- function(bytes, ext = ".txt") {
  f <- tempfile(fileext = ext); writeBin(bytes, f); f
}
body_utf8 <- "B: Schön – 😀 und Größe.\r\nI: Ende."

test_that("a UTF-8 byte order mark is not part of the frozen text", {
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(bom_file(c(as.raw(c(0xef, 0xbb, 0xbf)), charToRaw(enc2utf8(body_utf8)))))
  t <- DBI::dbGetQuery(jellyqda:::qda_con(), "SELECT frozen_text FROM sources")$frozen_text
  expect_false(startsWith(t, "\ufeff"))
  expect_identical(t, "B: Schön – 😀 und Größe.\nI: Ende.")
})

test_that("UTF-16 LE and BE files with byte order mark are decoded", {
  new_project(); on.exit(qda_close(), add = TRUE)
  le <- iconv(body_utf8, "UTF-8", "UTF-16LE", toRaw = TRUE)[[1]]
  be <- iconv(body_utf8, "UTF-8", "UTF-16BE", toRaw = TRUE)[[1]]
  qda_import(c(bom_file(c(as.raw(c(0xff, 0xfe)), le)), bom_file(c(as.raw(c(0xfe, 0xff)), be))))
  t <- DBI::dbGetQuery(jellyqda:::qda_con(), "SELECT frozen_text FROM sources ORDER BY id")$frozen_text
  expect_identical(t, rep("B: Schön – 😀 und Größe.\nI: Ende.", 2))
})

test_that("qdpx export of a text frozen with a byte order mark: positions still hit the text", {
  # \u escapes, not literals: the test must not depend on the locale
  new_project(); on.exit(qda_close(), add = TRUE)
  qda_import(bom_file(charToRaw(enc2utf8("Hallo Welt. Gr\u00f6\u00dfe z\u00e4hlt."))))
  con <- jellyqda:::qda_con()
  # simulate a project frozen by an older version (BOM kept as character 1)
  DBI::dbExecute(con, "UPDATE sources SET frozen_text = ? WHERE id = 1", params = list("\ufeffHallo Welt. Gr\u00f6\u00dfe z\u00e4hlt."))
  qda_code_add("A")
  qda_code(1, "A", start = 2L, end = 6L)        # "Hallo"
  qda_code(1, "A", start = 14L, end = 18L)      # "Groesse"
  f <- qda_export_qdpx(file.path(tempdir(), "bom.qdpx"))
  d <- tempfile(); utils::unzip(f, exdir = d)
  txt <- readLines(list.files(file.path(d, "sources"), full.names = TRUE), encoding = "UTF-8", warn = FALSE)
  expect_identical(txt, "Hallo Welt. Gr\u00f6\u00dfe z\u00e4hlt.")
  qde <- paste(readLines(file.path(d, "project.qde"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  pos <- regmatches(qde, gregexpr('startPosition="[0-9]+" endPosition="[0-9]+"', qde))[[1]]
  s <- as.integer(sub('startPosition="([0-9]+)".*', "\\1", pos)); e <- as.integer(sub('.*endPosition="([0-9]+)"', "\\1", pos))
  expect_identical(substring(txt, s + 1L, e), c("Hallo", "Gr\u00f6\u00dfe"))
})
