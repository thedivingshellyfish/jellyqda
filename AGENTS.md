# Working on jellyqda

Rules for AI assistants, and a short overview for everybody else. More on each point:
[CONTRIBUTING.md](CONTRIBUTING.md).

## Before you start

- Read [Settled decisions](VALIDITY.md#settled-decisions) before you report or change
  behaviour: what stands there is meant to be this way.
- jellyqda works with confidential interviews. Never put real data, names or project
  files (`*.jellyqda`, `originals/`, backups, exports) into code, tests, issues or
  commits. Found a security problem? Not in a public issue: [SECURITY.md](SECURITY.md).
- The app makes no internet connection. Do not add one.

## Rules of the code

- A change to a project and its `log_event()` go together into `.in_one_step()`
  (`R/steps.R`). Otherwise undo does not know the change.
- A frozen text never changes. Positions count characters, not bytes, from 1.
- Read `meta_json` with `.read_details()`, before a change with `.details_to_change()`
  (`R/utils.R`). Never use `jsonlite::fromJSON()` for text from a project: it opens
  web addresses.
- Text from a project goes into HTML through `.html_escape()`, a colour through
  `.safe_color()`.
- Names of projects, documents and codes can hold any character: compare them as plain
  text, never inside a regular expression, and delete files with `expand = FALSE`.
- Make a path that is kept or handed on a full one with `.full_path()`: the working
  directory can change.
- Files in `R/` are ASCII only (`\u00e4` for an umlaut), comments are English. Texts in
  the app are German in `.t("...")` (R) or `jqT('...')` (JavaScript), with the English
  text in `R/i18n_catalog_*.R`.
- A new file in `R/` needs a header comment and an entry in `dev/depmap/groups.json`.
- A function that writes files takes the place from its caller (`.need_path()`) and stops if
  it cannot write there. Only the app chooses a folder itself.
- Whatever a mouse can click in the app also needs a way with the keyboard.

## Before you finish

- Every fix comes with a test that fails without it. Never change a test only to make
  it pass.
- Run, in a UTF-8 locale (e.g. `LC_ALL=C.UTF-8`):

  ```sh
  Rscript -e 'testthat::test_local(".")'
  python3 dev/depmap/build_depmap.py . --check
  python3 dev/ui-map/ui_actions.py . --check
  ```

- After a change to a file in `inst/app/www/` or to code in `R/app_server_*.R` that saves
  text, opens a dialog or sends the browser a message, also run
  `node dev/browser-test/typing.js` ([what it needs](dev/browser-test/README.md)). GitHub
  runs it on the pull request. If you cannot run it yourself, say so.
- A test looks at what comes out, not for a wording in the source. What only a browser
  can show is a check in `dev/browser-test/typing.js`.
- Change the English and the German wiki, README and website together.
- Say what you did not check. Name the AI in the commit (`Co-Authored-By:`). A person
  reads, tests and merges.
- Commit with a real name as author (yours is the name of the AI), never with a
  placeholder such as `t <t@example.invalid>`: GitHub copies the authors of a branch into
  the merged commit. A repository made only for a test gets its name there, not globally.
