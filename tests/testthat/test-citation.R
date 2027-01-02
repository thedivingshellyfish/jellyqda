test_that("the citation names the year of the installed version, not always 2026 (OL-3)", {
  year <- function(...) {
    entry <- utils::readCitationFile(system.file("CITATION", package = "jellyqda"),
                                     meta = list(Version = "9.9", Encoding = "UTF-8", ...))
    entry$year
  }
  expect_identical(year(Packaged = "2027-01-08 10:00:00 UTC; runner"), "2027")
  expect_identical(year(Packaged = "2027-12-30 10:00:00 UTC; runner",
                        `Date/Publication` = "2028-01-02 10:00:00 UTC"), "2028")
  expect_identical(year(), "2027")   # installed from the source folder: change it every January (B-30)
})
