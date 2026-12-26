# jellyqda :: dev/coverage.R -- which code do the tests run?
#
#   Rscript dev/coverage.R
#
# Prints the share of lines the tests run, for the package and for the ten files
# with the lowest share. Needs the package covr. Nothing is sent anywhere. The
# workflow .github/workflows/coverage.yml runs it once a month and shows the result
# on its page. There is no limit to reach: a low number only says where to look (OF-1).

# The tests run from the source folder: some read the files in R/, which an installed
# package does not have. A failing test stops the script with its message.
run_tests <- sprintf('testthat::test_dir("%s", package = "jellyqda", load_package = "installed")',
                     normalizePath("tests/testthat", winslash = "/"))
coverage <- covr::package_coverage(type = "none", code = run_tests, quiet = TRUE)
shares <- covr::coverage_to_list(coverage)
lowest <- utils::head(sort(shares$filecoverage), 10)

report <- c(
  sprintf("## Test coverage of jellyqda: %.1f %%", shares$totalcoverage),
  "",
  "| File | Lines run by the tests |",
  "|---|---|",
  sprintf("| `%s` | %.0f %% |", names(lowest), lowest)
)
writeLines(report)
summary_file <- Sys.getenv("GITHUB_STEP_SUMMARY")
if (nzchar(summary_file)) cat(report, file = summary_file, sep = "\n", append = TRUE)
