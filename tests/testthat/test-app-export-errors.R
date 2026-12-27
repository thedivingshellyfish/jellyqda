# An export or a backup that cannot write shows a message; the session goes on (F-22)

for (button in c("export_codebook_btn", "export_report_btn", "export_btn")) {
  test_that(paste("an export that cannot write does not end the session (F-22):", button), {
    skip_on_cran()   # slow
    path <- new_project(); on.exit(qda_close(), add = TRUE)
    qda_import(ext("interview_01.txt")); qda_code_add("A")
    writeLines("no folder", file.path(dirname(path), "exports"))   # a file where the folder belongs
    shiny::testServer(jellyqda:::.jellyqda_server, {
      before <- rv$tick
      suppressWarnings(do.call(session$setInputs, stats::setNames(list(1), button)))
      session$setInputs(save_btn = 1)          # still alive
      expect_gt(rv$tick, before)
    })
  })
}

test_that("a backup that cannot be written does not end the session (F-22)", {
  new_project(); on.exit(qda_close(), add = TRUE)
  testthat::local_mocked_bindings(.write_backup = function(...) stop("disk full"), .package = "jellyqda")
  shiny::testServer(jellyqda:::.jellyqda_server, {
    before <- rv$tick
    session$setInputs(backup_btn = 1)
    session$setInputs(save_btn = 1)
    expect_gt(rv$tick, before)
  })
})
