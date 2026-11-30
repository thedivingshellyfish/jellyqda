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
* local: Pop!_OS 24.04 (Ubuntu-based), R 4.3.3 -- `R CMD check --as-cran
  --no-manual` on the tarball from `dev/cran-build.sh` (the PDF manual is
  built and checked on GitHub Actions, ubuntu-latest R-release)
* win-builder: R-devel (2026-11-17 r90926 ucrt), Windows Server 2022 x64 --
  Status: 1 NOTE (new submission, spelling; see below), incl. the PDF manual

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.
* Possibly misspelled words in DESCRIPTION: names and technical terms
  (Mayring, Krippendorff, Krippendorff's, Prediger, Prediger's, Intercoder,
  pseudonymised, subcodes, scriptable, tibbles) -- all spelled correctly:
  Mayring, Krippendorff and Prediger are authors of the cited methods,
  "intercoder" and "subcodes" are standard terms in qualitative research,
  "pseudonymised" is the British spelling of "pseudonymized".

Locally, a second NOTE "checking for future file timestamps ... unable to
verify current time" appears; it comes from the local network, not from the
package. Redirected URLs reported by the local check (README, DESCRIPTION)
were updated to their targets, and `urlchecker::url_check()` was run.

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
