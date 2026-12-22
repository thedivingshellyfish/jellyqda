# Fuzzing

Random input for the parts of jellyqda that must never break. Both programs run
every night and by hand (`.github/workflows/fuzz.yml`), not on every pull
request: a random find must not block somebody else's work.

| What | File | Rules it checks |
|---|---|---|
| Browser helpers | `js/helpers.fuzz.test.js` (fast-check) | escaped text holds no HTML characters and can be read back; character positions of the browser and of R never drift |
| Importers | `fuzz_import.R` | a damaged file is imported or refused with a clear error; R does not crash, the project stays whole, documents imported before keep their text |

## Run it

```bash
npm ci --ignore-scripts --prefix dev/fuzz/js
```

```bash
node --test "dev/fuzz/js/*.test.js"
```

`npm ci` installs exactly the versions in `js/package-lock.json` and checks
their checksums. Dependabot suggests new versions.

The importer fuzzer needs the package installed (`R CMD INSTALL .`). The first
number is how many cases, the second the seed; the same seed gives the same
cases again:

```bash
FUZZ_OUT=fuzz-out Rscript dev/fuzz/fuzz_import.R 500 1
```

Messages such as `PDF error: Couldn't find trailer dictionary` come from
poppler and are no find: the damaged PDF was refused.

## When a run is red

1. *Actions → fuzz → the run → Artifacts*: download `fuzz-failures`. It holds
   the file that caused the problem, also when R itself crashed.
2. The number of the run is the seed. Repeat it with the command above.
3. The file becomes a test in `tests/testthat/` before the bug is fixed.

The damaged files are made from `inst/extdata/` only (invented examples), so no
interview data can get into the artifacts.

## Found so far

- Survey import: bytes that do not exist in the encoding of the file, and a
  quotation mark in the header that is never closed, crashed R inside
  readr / vroom 1.7.1. `.read_survey()` now handles both.

## Not covered yet

- Damaged `.jellyqda` files in `qda_open()` and `qda_merge()`.
- Random clicking in the app with hostile texts in every field (XSS).
- OpenSSF Scorecard recognises fast-check in JavaScript, but no fuzzing in R.
