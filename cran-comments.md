## Submission

First submission of jellyqda (version 0.11.0) to CRAN.

## Licence file

The repository keeps the full MIT text in `LICENSE` (so that GitHub shows the
licence); the tarball for CRAN is built with `dev/cran-build.sh`, which puts the
two-line stub from `dev/cran/LICENSE` in its place. Check that tarball, not the
source folder.

## Test environments

* GitHub Actions (`R CMD check --as-cran` on every push): ubuntu-latest
  (R-release, with the PDF manual; R-devel), macos-latest (R-release),
  windows-latest (R-release)
* local: Linux (Ubuntu), R 4.x -- `R CMD check --as-cran` on the tarball from
  `dev/cran-build.sh`   <!-- fill in: R version -->
* win-builder: R-devel and R-release   <!-- fill in after devtools::check_win_devel() / check_win_release() -->
* R-hub v2 (GitHub Actions): linux, macos, macos-arm64, windows   <!-- fill in after rhub::rhub_check() -->

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.
* Possibly misspelled words in DESCRIPTION: names and technical terms
  (Mayring, Krippendorff, Prediger, QDA, REFI, intercoder, subcodes,
  scriptable, tibbles) -- all spelled correctly.

(Locally, "unable to verify current time" and "'qpdf' is needed" appear only
because the build machine is offline and has no qpdf.)

## Notes for the reviewers

* All examples run in a temporary folder (`file.path(tempfile(), ...)`);
  nothing is written to the user's home directory or the working directory.
  Backups of projects inside `tempdir()` stay inside that folder.
* `qda_app()` starts a local 'shiny' app; its example is wrapped in
  `if (interactive())`. 'shiny', 'bslib' and 'fontawesome' are suggested
  and checked with `requireNamespace()` before use; the same holds for
  'readxl', 'writexl', 'xml2' and 'rstudioapi'.
* The package never opens a network connection; the app binds to 127.0.0.1.
* Messages follow the user's language (English by default, German in a
  German locale).
