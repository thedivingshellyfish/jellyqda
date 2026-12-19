# Readability of the R code

jellyqda follows the ClearFOSS readability rules (RC-1 to RC-7). This file
records what the rules leave open: which short names are allowed, which
conventions the code uses, and where the code does not (yet) keep a rule,
and why. Every exception is listed here, openly.

## Allowed abbreviations

| Name | Meaning |
|---|---|
| `qda_` | prefix of every exported function (qualitative data analysis) |
| `con` | the database connection (`qda_con()`) |
| `ic` | intercoder (agreement between two coders), e.g. `.ic_stats()` |
| `kwic` | keyword in context (`qda_kwic()`) |
| `cooc` | co-occurrence of codes (`qda_cooccurrence()`) |
| `qdpx`, `refi` | the REFI-QDA exchange format (`.qdpx` files) |
| `svg` | the vector graphics of `qda_plot_*()` |
| `id` | the id column of a table |

## Conventions

* **Shiny server parts** (`R/app_server*.R`): `rv` is the reactive state of
  the session, `bump()` re-renders everything that depends on `rv$tick`,
  `esc()` escapes text for HTML, `fa()` is `fontawesome::fa()` (Font
  Awesome icons), `req` is the HTTP request Shiny passes to the UI.
  `shared` is the list of helpers several parts use.
* **Conditions:** `e` is the condition in `tryCatch(..., error = function(e) ...)`.
* **Loop indices:** `i` and `j` count rows or columns in short loops and
  `vapply(seq_len(n), function(i) ...)`.
* **2x2 table of the intercoder statistics** (`R/intercoder_stats.R`): the
  formula notation of the literature is kept on purpose, so the code can be
  checked against it: `a` both coders, `b` only A, `c` only B, `d` neither,
  `n` units, `po` observed and `pe` expected agreement, `m` = 2n pairable
  values and `n1`/`n0` how often "present" / "absent" was assigned
  (Krippendorff's alpha), `S` = n^2 times the expected agreement (exact
  kappa from the counts).
* **SVG geometry** (`R/plot_*.R`): `x0`/`y0` origin, `cx`/`cy` centre;
  in the force layout of the network `dx`/`dy` distances and `vx`/`vy`
  velocities.
* **Comments:** each file starts with
  `# jellyqda :: <file> -- purpose`; each function says what goes in and
  what comes out (roxygen `@param`/`@return`, or `In:`/`Out:` lines, or a
  `# in: ...; out: ...` line above a local helper). Comments are in English;
  texts shown to users are German and translated by `.t()`
  (`R/i18n_catalog_*.R`).

## Exceptions and outliers

* **RC-5a, long strings in code:** HTML, CSS, SVG, XML and SQL are still
  written as strings inside R functions, above all in `R/export.R` (the
  report), `R/export_qdpx.R` (REFI-QDA XML), `R/view.R`,
  `R/report_*.R`, `R/plot_*.R` (SVG templates) and the `sprintf()` calls of
  `R/app_server*.R` and `R/app_ui.R`. Moving them to template files in
  `inst/` is planned. Nearly all lines longer than 120 characters are such
  strings (or German UI texts inside `.t()`); strings are never split,
  because a split string is harder to search and to translate.
* **RC-3, file length:** many files have more than about 120 lines of code.
  The translation catalogues (`R/i18n_catalog_*.R`) are data, not logic. For
  the others (largest: `R/export.R`, `R/utils.R`, `R/analysis.R`,
  `R/app_server_coding.R`, `R/app_server_memos.R`) a split by topic is
  planned; each file states its topic in its header.
* **RC-4, long functions:** `qda_export_qdpx()` (`R/export_qdpx.R`),
  `.report_html()` (`R/export.R`), `qda_import_survey()`
  (`R/import_survey.R`) and `qda_merge()` (`R/merge.R`) each do one task,
  but in many steps. They are next in line for splitting.
* **RC-1, nesting:** `.apply_changes()` (`R/history.R`) nests four levels
  (changes -> tables -> rows -> columns).
* **Single-letter names that stay:** see "Conventions" above.

## How renames and merges were checked

Renaming must not change behaviour. Every rename was checked by a script
that parses the old and the new version of each function and compares them
with all local names replaced by placeholders (per scope): the result must
be identical. Functions passed as values (e.g. to `lapply()`) and argument
names in calls were checked by hand. After each step the whole test suite
ran (226 test blocks, 1548 expectations, no failures).

Duplicated helpers were merged only after that, one at a time, each with an
equivalence check of old against new on many kinds of input (NULL, empty,
NA, long, multi-line text, ...): `.or()`, `.text_or_empty()`, `.shorten()`,
`.select_box()`, `.segment_at()`, `.resolve_source(with_text = FALSE)`.
