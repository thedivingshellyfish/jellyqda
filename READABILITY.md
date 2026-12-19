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

Measured on 19 December 2026 (0.11.0.9013) over all R, JavaScript and
Python files of the repository.

* **RC-1, nesting (at most 3 levels):** counted are `if`, `for`, `while`,
  `repeat` (JavaScript also `do`, `switch`, `try`; Python also `with`,
  `try`) inside one function; the function itself is not a level and
  `else if` stays on the level of its `if`. In `R/` and `inst/app/www/js/`
  no code is deeper than 3 levels. Before 0.11.0.9013 four files were:
  the Word codebook (`R/export.R`, now `.codebook_docx_entries()` and
  `.codebook_docx_heading()`), the anchor numbers of the report
  (`R/render.R`, now `anchor_badge()`), the cells of the co-occurrence
  heatmap (`R/plot_cooccurrence.R`, now `cell_marks()`) and
  `scrollToChar()` (`inst/app/www/js/01-helpers.js`, now with
  `scrollToCharInNode()` and `scrollableAncestor()`).
  Still deeper, and not shipped with the package: the developer tools
  `dev/depmap/extra_rpkg.js`, `dev/depmap/map_tools.py`,
  `dev/depmap/map_website.py`, `dev/depmap/maplib.py`,
  `dev/screenshots/shoot.js` and `website/shared/family_footer.py`
  (4 levels, `maplib.py` 5). They are next in line.
  Counting each anonymous function (`function(x) ...` in `vapply()`,
  callbacks in JavaScript) as a level as well, 7 files in `R/` and 2 in
  `inst/app/www/js/` reach 4 or 5 levels. Nearly all of these places
  build HTML with `sprintf()` inside `vapply()` (above all `.report_html()`
  in `R/export.R`); they go away with the move of the HTML to templates
  (RC-5a below).
* **RC-5, one language per file, and RC-5a, long strings in code:**
  since 0.11.0.9013 the CREATE statements of the database are in
  `inst/sql/schema.sql` and the CSS of the report and of `qda_view()` in
  `inst/report/report.css` and `inst/report/view.css`; the output is byte
  for byte the same as before. Still written as strings inside R
  functions: short SQL queries passed to `DBI::dbGetQuery()` /
  `DBI::dbExecute()` (with `?` parameters, the usual way with DBI), HTML of
  the report (`R/export.R`, `R/report_*.R`), of the app (`R/app_server*.R`,
  `R/app_ui.R`) and of `qda_view()`, SVG (`R/plot_*.R`) and REFI-QDA XML
  (`R/export_qdpx.R`). Of the 4,730 string literals in `R/` (without the
  translation catalogues) 653 contain another language; 99 are longer than
  120 characters or span lines (51 HTML, 21 SQL, 20 German texts for
  `.t()`, 5 SVG, 2 XML). Moving the HTML to template files in `inst/` is
  planned. Strings are never split, because a split string is harder to
  search and to translate. The app JavaScript has 29 short HTML strings in
  4 files and no string longer than 120 characters.
* **RC-3, file length:** many files have more than about 120 lines of code.
  The translation catalogues (`R/i18n_catalog_*.R`) are data, not logic. For
  the others (largest: `R/export.R`, `R/utils.R`, `R/analysis.R`,
  `R/app_server_coding.R`, `R/app_server_memos.R`) a split by topic is
  planned; each file states its topic in its header.
* **RC-4, long functions:** `qda_export_qdpx()` (`R/export_qdpx.R`),
  `.report_html()` (`R/export.R`), `qda_import_survey()`
  (`R/import_survey.R`) and `qda_merge()` (`R/merge.R`) each do one task,
  but in many steps. They are next in line for splitting.
* **RC-2, names outside `R/`:** the vague names `tmp`, `res`, `df` and `val`
  in the installer, the demos, `data-raw/`, `dev/` and the tests have
  speaking names since 0.11.0.9013. Short names that remain in the tests
  (`f` for a file, `p` for a project path, `d` for a folder) only live for
  a few lines of one `test_that()` block.
* **Single-letter names that stay:** see "Conventions" above.

## How renames and merges were checked

Renaming must not change behaviour. Every rename was checked by a script
that parses the old and the new version of each function and compares them
with all local names replaced by placeholders (per scope): the result must
be identical. Functions passed as values (e.g. to `lapply()`) and argument
names in calls were checked by hand. After each step the whole test suite
ran (226 test blocks, 1548 expectations, no failures; since 0.11.0.9013:
228 blocks, 1555 expectations).

Duplicated helpers were merged only after that, one at a time, each with an
equivalence check of old against new on many kinds of input (NULL, empty,
NA, long, multi-line text, ...): `.or()`, `.text_or_empty()`, `.shorten()`,
`.select_box()`, `.segment_at()`, `.resolve_source(with_text = FALSE)`.

The moves of 0.11.0.9013 were checked the same way, old against new:
the Word codebook, the HTML report, the document view and eight variants of
the co-occurrence heatmap are identical; `sqlite_master` of a new project,
of a second open and of an upgraded old project file is identical;
`scrollToChar()` scrolls to the same place in the browser.
