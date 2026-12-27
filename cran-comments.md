## Resubmission

This is a resubmission as version 0.12.0; the first submission was version 0.11.0. Thank you for the
review. What was changed:

* References in `Description` have the form authors (year) <doi:...>.
* Only names of packages and software are in single quotes.
* `R/addins.R` no longer uses `print()`; the statistics are a `message()`. The remaining
  `print(docx, target = )` in `R/export.R` writes a Word file ('officer'), not to the console.
* No function has a default path for writing: `path` of `qda_export()`,
  `qda_export_qdpx()`, `qda_backup()` and `qda_rescue()` must be given, automatic backups
  need `qda_open(backup_dir = )`. A folder that cannot be written to is an error; no other
  one is used instead. The 'RStudio' addin for backups asks for the folder.
* Only the interactive app `qda_app()`, started by the user, chooses folders itself:
  exports go to `exports/` next to the project file, backups to `jellyqda-backups/`
  beside the project folder, unless the user named a `backup_dir` (inside the project
  folder if that place cannot be written to). If the project file is gone and its folder cannot be used,
  "Rescue project" writes to the home folder after a click by the user.
* `qda_import()` keeps a copy of the imported file in the folder of the project file the
  user named (`copy_originals = FALSE` switches this off). Examples, vignette and tests
  write to `tempdir()` only.
* The licence file has only the lines YEAR and COPYRIGHT HOLDER and names the author.

## Licence file

The repository keeps the full MIT text in `LICENSE` (so that GitHub shows the
licence); the tarball for CRAN is built with `dev/cran-build.sh`, which puts the
two-line stub from `dev/cran/LICENSE` in its place. Check that tarball, not the
source folder.

## Test environments

* GitHub Actions (`R CMD check --as-cran` on every push): ubuntu-latest
  (R-release, with the PDF manual; R-devel; R 4.2, the oldest supported version),
  macos-latest (R-release), windows-latest (R-release).
  All tests run there; slow tests of the app are skipped on CRAN
* local: Pop!_OS 24.04 (Ubuntu-based), R 4.3.3 -- `R CMD check --as-cran
  --no-manual` on the tarball from `dev/cran-build.sh` (the PDF manual is
  built and checked on GitHub Actions, ubuntu-latest R-release)
* win-builder: R-devel (2026-12-26 r91163 ucrt), Windows Server 2022 x64 --
  Status: 1 NOTE (new submission, spelling; see below), incl. the PDF manual

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission (resubmission).
* Possibly misspelled words in DESCRIPTION: names and technical terms
  (Mayring, Krippendorff, Krippendorff's, Landis, Prediger, Intercoder, QDA, REFI, SVG,
  CSV, codings, heatmap, pseudonymised, subcodes, tibbles) -- all spelled correctly:
  QDA stands for qualitative data analysis, REFI-QDA is the name of an exchange format,
  Mayring, Krippendorff, Landis and Prediger are authors of the cited methods,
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
  `if (interactive())`. Since 0.11.0.9000 'shiny', 'bslib', 'fontawesome',
  'readxl' and 'writexl' are imported (the app is the main way to use the
  package, and users were left without it after install.packages());
  'xml2' and 'rstudioapi' stay suggested and are checked with
  `requireNamespace()` before use.
* The package never opens a network connection; the app binds to 127.0.0.1.
* Messages follow the user's language (English by default, German in a
  German locale).
