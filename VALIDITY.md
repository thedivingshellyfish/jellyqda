# How jellyqda is checked

We follow the [ValidFOSS criteria](https://thedivingshellyfish.github.io/validfoss/)
(v0.1). This is a self-assessment, not a certificate. The evidence below fits the
level **tested**. For **verified**, a second person has to read the tests; that is
still open.

## Purpose (VF-1)

- **For** researchers, students and teachers who analyse interviews, field notes
  or open survey answers.
- **Does:** import and freeze texts, code them, write memos, count and compare
  codings, calculate intercoder agreement, export and report. Offline, in R.
- **Does not:** transcribe recordings, interpret texts, decide which method is
  right for a study, encrypt projects, or guarantee that a pseudonymised text is
  anonymous.

## Tests (VF-2, VF-3)

- Run all tests: `Rscript -e 'testthat::test_local(".")'`
- They run by themselves on pull requests and on `main`:
  [R-CMD-check](.github/workflows/R-CMD-check.yaml) (Linux, macOS, Windows) and
  [testthat](.github/workflows/testthat.yaml). Changes only to the website, the wiki
  or the developer tools skip the package check.
- When the app changes, a real browser types and clicks in it:
  [browser test](.github/workflows/browser-test.yml), about 40 checks
  ([dev/browser-test](dev/browser-test/README.md)).
- Every night, random and damaged input: [dev/fuzz](dev/fuzz/README.md).

What would hurt most if it were wrong, and where it is tested:

| Promise | Test |
|---|---|
| Codings stay at the right place in the text | [`test-freeze-offsets.R`](tests/testthat/test-freeze-offsets.R), [`test-render-offsets.R`](tests/testthat/test-render-offsets.R) |
| Undo restores the state before | [`test-history.R`](tests/testthat/test-history.R) |
| Pseudonymised names do not reach the project | [`test-pseudonymise.R`](tests/testthat/test-pseudonymise.R) |
| Merging loses and mixes up nothing | [`test-merge.R`](tests/testthat/test-merge.R) |
| A prepared project file runs no code in the app or the report | [`test-hostile-project.R`](tests/testthat/test-hostile-project.R) |
| A failed backup never replaces a good one; damaged details do not block a project | [`test-safe-files.R`](tests/testthat/test-safe-files.R) |
| A change and its entry in the audit trail are saved together or not at all | [`test-one-step.R`](tests/testthat/test-one-step.R) |
| Nothing is sent over the network | [`test-offline.R`](tests/testthat/test-offline.R) |

## Known answers (VF-4)

| Calculation | Expected | Source | Test |
|---|---|---|---|
| Krippendorff's alpha, two coders, yes/no, 10 units | 0.095 | Krippendorff (2011), *Computing Krippendorff's Alpha-Reliability*, binary example | [`test-intercoder-stats.R`](tests/testthat/test-intercoder-stats.R) |
| Cohen's kappa for the table 20, 5, 10, 15 | 0.4 | by hand: (0.7 − 0.5) / (1 − 0.5) | same file |
| Kappa after Brennan & Prediger, same table | 0.4 | by hand: 2 × 0.7 − 1 | same file |
| Kappa, alpha and percent agreement for 184 tables | equal to the other program (difference below 1e-12) | R package irr 0.85, [`data-raw/make_irr_fixture.R`](data-raw/make_irr_fixture.R) | [`test-intercoder-irr.R`](tests/testthat/test-intercoder-irr.R) |
| Words for kappa ("moderate", "substantial", …) | limits at .20, .40, .60, .80 | Landis & Koch (1977) | [`test-intercoder-stats.R`](tests/testthat/test-intercoder-stats.R) |
| Colours for alpha | limits at .667 and .800 | Krippendorff (2004) | same file |
| REFI-QDA export | valid against the schema | schema of the standard ([`refi-qda-project.xsd`](tests/testthat/refi-qda-project.xsd)) | [`test-export-qdpx.R`](tests/testthat/test-export-qdpx.R) |

If a code was used by nobody, or by both coders everywhere, jellyqda gives no alpha
("–"), while irr gives 1: without any variation, chance agreement cannot be taken out.

## Settled decisions

Read this before you report a bug or change behaviour. What stands here is meant to
be this way; some of it was once decided differently. It can be changed, but as a new
decision: say what is new, then change this table, the test and `NEWS.md` together.

A line belongs here when a finding turns out to be intended, or when a fix reverses an
earlier decision. It needs a reason, the number of the finding and a test.

| Behaviour | Why | Decided in | Test |
|---|---|---|---|
| "Save hits as code" is one undo step, a newly created code included | Two steps left an empty code behind. **Was two steps before** (A-3) | ST-19 | [`test-query.R`](tests/testthat/test-query.R), [`test-stresstest-regressions.R`](tests/testthat/test-stresstest-regressions.R) |
| Kappa and alpha are rounded half away from zero (0.205 → 0.21), by jellyqda itself | Windows and Linux round values ending in 5 differently. **Was 0.20 for a few hours** | 0.11.0.9001 | [`test-intercoder-stats.R`](tests/testthat/test-intercoder-stats.R) |
| The word and colour for kappa and alpha follow the value shown, not the unrounded one | Readers compare the printed number with the limits | 0.11.0.9001 | same file |
| An action that changes nothing is no undo step | Otherwise Ctrl+Z seems to do nothing | ST-6, ST-16, ST-17 | [`test-stresstest-regressions.R`](tests/testthat/test-stresstest-regressions.R) |
| Steps from before a merge cannot be undone, unless the merge changed nothing | Undoing an older "new code" would delete the merged codings | RV-5 | [`test-merge.R`](tests/testthat/test-merge.R) |
| The backup from before a merge (`_before-merge.zip`) is never deleted automatically, unless the merge changed nothing or was stopped by an error | It is the only way back | EN-3, EN-22, ST-34 | [`test-audit-december.R`](tests/testthat/test-audit-december.R), [`test-safe-files.R`](tests/testthat/test-safe-files.R) |
| Documents of two projects are matched by text, then by name; unclear ones are left out | A wrong guess gives codings to the wrong person | RV-4 | same file |
| The same code on exactly the same passage is stored once; duplicates in old projects stay | They counted twice; old data is not changed without being asked | 0.11.0.9003 | [`test-codes-coding.R`](tests/testthat/test-codes-coding.R) |
| `qda_matrix()` counts a code's own codings; `subcodes = TRUE` gives the numbers of the app | Existing scripts keep their results | F-1 | [`test-app.R`](tests/testthat/test-app.R) |
| `qda_case_matrix()` names the column without a value `(ohne)` in every language; only app, report and export translate it | Scripts need a fixed name | F-5, ST-18 | [`test-stresstest-regressions.R`](tests/testthat/test-stresstest-regressions.R) |
| People whose id is in the project from another survey file are imported all the same, with a warning; only `skip_known_ids = TRUE` or the tick in the dialog leaves them out | Two different surveys can both have the ids 1, 2, 3 | F-18 | [`test-paths-and-names.R`](tests/testthat/test-paths-and-names.R) |
| Skipping known people of a survey needs an id column; people without an id are always imported | A row number does not say who it is: somebody new was left out | EN-32, ST-43 | [`test-survey-skip-known.R`](tests/testthat/test-survey-skip-known.R) |
| R functions that write files have no default place: `path` of `qda_export()`, `qda_export_qdpx()`, `qda_backup()` and `qda_rescue()` must be given; automatic backups and those before a merge need a `backup_dir`. A folder that cannot be written to stops them, too; the RStudio menu asks for one. The app still chooses `exports/`, `jellyqda-backups/` and the place of a rescue itself. **Had defaults before 0.11.0.9035** | CRAN does not allow a default place for files | EN-51, B-18, ST-80, ST-85, OF-5, EN-58, EN-59 | [`test-cran-rules.R`](tests/testthat/test-cran-rules.R), [`test-cran-review.R`](tests/testthat/test-cran-review.R) |
| Project names may hold any character the file system allows; a new project only gets a hint | jellyqda itself writes "(gerettet)", and existing projects must keep opening | EN-30 | same file |
| `qda_intercoder_adopt()` does not copy the other coder's comments, it says so | They are the other coder's own | EN-7 | same file |
| `qda_rescue()` and `qda_intercoder_copy()` stop if the folder holds another project's original with the same name; if ours is gone, the checksum from the import decides. "Rescue project" in the app takes a new folder instead | Backups would take the other project's interview for ours | EN-33, ST-44, ST-50, EN-36 | [`test-rescue-originals.R`](tests/testthat/test-rescue-originals.R) |
| Save (Ctrl+S) does not save a draft if the project holds a newer text; the message shows the draft. A text this window has just sent or saved is not a newer one | An old draft that nobody sees any more replaced the newer text; Ctrl+S right after Enter or another Ctrl+S is no conflict | EN-35, ST-55, EN-43 | [`test-drafts.R`](tests/testthat/test-drafts.R), [`test-stresstest-dec25.R`](tests/testthat/test-stresstest-dec25.R), [`test-typing-goes-on.R`](tests/testthat/test-typing-goes-on.R) |
| The memo being written stays visible, even if the filter or the search of the memo panel would hide it | It vanished while somebody was typing | EN-42, ST-61 | [`test-typing-goes-on.R`](tests/testthat/test-typing-goes-on.R), [`test-stresstest-dec26.R`](tests/testthat/test-stresstest-dec26.R) |
| "Rescue project" saves what is being typed without asking; what belongs to nothing yet (e.g. the memo field of the coding bar) is only shown. Nothing is stored in the browser | The page is loaded again, the fields are empty then; the texts are confidential | ST-65 | [`test-stresstest-dec26.R`](tests/testthat/test-stresstest-dec26.R) |
| "Reset layout" and the EN/DE button save what is being typed in the same way | They load the page again, too | 0.11.0.9033 | [`test-triage-dec26.R`](tests/testthat/test-triage-dec26.R) |
| An applied list of pseudonyms stays active when the app loads the page again itself ("Rescue project", "Reset layout", EN/DE). It is kept in memory only, never in the project or the browser; the page only takes a random ticket along, so that every window gets its own list | Without the list the next import would freeze the real names | ST-69, ST-77 | same file, [`test-two-windows.R`](tests/testthat/test-two-windows.R) |
| The red X saves what is being typed. A text that belongs to nothing yet is shown and the app stays open; the next click quits | The question says that the work is saved, but the text was gone | EN-50 | [`test-quit.R`](tests/testthat/test-quit.R) |
| A case variable called like a column of `qda_cases()` (`id`, `name`, `description`, `documents`, `passages`, `sources`) gets a column of its own there (`id 1`); in `qda_case_matrix()` it keeps its name | It replaced the number of the case: codings were counted for the wrong case, and the wrong case was deleted | A-19 | [`test-case-variable-names.R`](tests/testthat/test-case-variable-names.R) |
| The coding guideline closes only by "Save" or "Cancel", not by Esc or a click beside it | Typed text was gone without a question | ST-70 | same file |
| jellyqda accepts shiny from 1.9.0 on and refuses other websites itself if shiny is older than 1.16.0 | CRAN has no newer ready-made shiny for R 4.4 and older on Windows and macOS | OS-9 | [`test-other-site.R`](tests/testthat/test-other-site.R) |
| Making the cases again ("One case per speaker") takes nothing out of a case. Passages from before that hold words of somebody else, e.g. as a segment was split since, are named in a warning | Cases are the user's own, and a passage may have been assigned by hand | EN-82 | [`test-speakers.R`](tests/testthat/test-speakers.R) |
| Names and values of variables are compared as NFC when they are read; if a document holds both spellings of a name, both stay, and the exact spelling is looked up first | The same word counted as two; no value may get lost or out of reach | EN-40, ST-57, ST-66 | [`test-same-variables.R`](tests/testthat/test-same-variables.R), [`test-stresstest-dec26.R`](tests/testthat/test-stresstest-dec26.R) |
| A search term also runs over the end of a line and over empty lines, unless a label such as "B2:" follows the empty line | PDFs with wide spacing have an empty line after every line. A missing hit is not noticed, a wrong one is in the list | A-31, EN-84 | [`test-search-lines.R`](tests/testthat/test-search-lines.R) |
| Search, "keyword in context" and automatic coding take "ß" and "ss" for different letters, like the word count | "Maße" and "Masse" are two words; a wrong hit would be coded without notice | A-33, ST-111 | [`test-words-sharp-s.R`](tests/testthat/test-words-sharp-s.R) |
| Save (Ctrl+S) keeps the text in the memo field of the coding bar, but does not save it | It can become a memo or a comment on the next coding | ST-49, F-25 | [`test-typed-memo.R`](tests/testthat/test-typed-memo.R) |
| A paragraph without a label belongs to the case of the speaker before it. After words that look like a speaker but are no label of one word, the paragraphs go to nobody, with a warning | They were missing without a word; a guess would give them to the wrong person | A-22, A-23, A-27, A-29, A-32, EN-73, EN-78, ST-106, ST-107, ST-110 | [`test-cases.R`](tests/testthat/test-cases.R), [`test-speakers.R`](tests/testthat/test-speakers.R), [`test-audit-jan02.R`](tests/testthat/test-audit-jan02.R) |
| A segment with several speakers goes to the case of the first one, with a warning that names it; jellyqda does not split it itself | Segments are the user's own; a silent split would change them | EN-77 | [`test-speakers.R`](tests/testthat/test-speakers.R) |
| If the label in the first segment stands below a heading, the segment is in no case, with a warning that names it | Only the label at the start of a segment counts; the heading is nobody's words | ST-108, ST-109 | [`test-speakers.R`](tests/testthat/test-speakers.R) |
| A name that runs over an empty line is replaced on both sides of it | Keeps the paragraphs apart and leaves no part of the name | F-11, F-14 | [`test-pseudonymise.R`](tests/testthat/test-pseudonymise.R) |

## Review (VF-5)

The maintainer reads and tests every change made with AI before it is merged; the
commits name the AI ([CONTRIBUTING.md](CONTRIBUTING.md#ai-assisted-changes)). Tests
are never changed only to make them pass. **Open:** a second person has not read the
tests yet.

## Known limits (VF-6)

- Most tests check the app without a real browser. The browser test covers typing and
  saving, narrow windows, dragging and the report dialog; the rest is clicked by hand or
  with scripts, not on every change.
- Exports to MAXQDA, ATLAS.ti and NVivo are not yet tested with real files.
- Pseudonymising replaces the names in your list, nothing else: "Annas" or a
  misspelling needs a line of its own. Read the result.
  It does not change projects and backups made before.
- When projects are merged, documents with the same text and different names can be
  impossible to match. They are left out and named, never guessed.
- A survey file in an unusual encoding can be read with wrong characters; unreadable
  ones become "?". Look at the preview.
- Accessibility: checked with axe-core (WCAG 2.0 A/AA, December 2026), not yet with
  screen reader users. Marking text still needs a mouse.
- Speed was measured with up to 150 interviews, for version 0.9.0
  ([results](dev/stress-test-results.md)).

## Handover (VF-7)

Build, test, release and what happens if maintenance ends:
[MAINTAINING.md](MAINTAINING.md).

## AI assistants

The rules for AI changes are in [CONTRIBUTING.md](CONTRIBUTING.md#ai-assisted-changes).
Assistants read [AGENTS.md](AGENTS.md) by themselves; `CLAUDE.md` points to it.
