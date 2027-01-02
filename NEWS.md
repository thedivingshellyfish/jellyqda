# jellyqda (development version)

## In short

  * **One case per speaker:** paragraphs without a label were missing in the case, so
    comparisons, queries and reports by case could count too little. If you have used it,
    please click the button again and make these results again. If you clicked it with a
    version from 0.12.0.9000 to 0.12.0.9003, some paragraphs may have gone to the wrong person:
    delete these cases first, or take the wrong passages out if the cases have variables or a
    description. If you have split segments after making cases, click the button again, too:
    jellyqda then names passages that still hold the words of somebody else.
  * **Searching and counting words:** search, "keyword in context" and automatic coding missed
    words and phrases that run over the end of a line, as in PDFs, and words with invisible
    hyphens, without a hint. Please search, code and count again if your texts come from a PDF or a
    website, even if you did so with 0.12.0.9003. "Maße" no longer finds "Masse".
  * **Code query, filter by variable:** a variable with " = " in its name gave no hits in the app.
  * The summary grid, the code matrix and "words in context" can be used with the keyboard.

## Words at the end of a line (0.12.0.9004)

  * **Words and phrases that run over the end of a line:** the search, "keyword in context" and
    automatic coding missed words such as "Arbeits-" / "belastung" and phrases such as "social" /
    "work", as in most PDFs, and the word count took one word for two (also in 0.11.0 and
    0.12.0). Now they are found, also if an empty line stands between, as in PDFs with wide
    spacing. **If your texts come from a PDF, please search, code and count again,** even if you
    did so with 0.12.0.9003. No coding went to the wrong place, but some are missing (A-31, EN-84).
  * The price: a heading without a full stop and the paragraph below it can give a hit together.
    Look through the hits before you code them. The word count makes "longterm" of "long-" / "term".
  * **"Maße" is not "Masse":** in 0.12.0.9003, the search of the app and automatic coding took "ß"
    for "ss" in documents with invisible characters: "Maße" (measures) also found "Masse" (mass), and
    "Code" coded both. "Keyword in context" did so with "whole words only" in every document (also
    in 0.11.0 and 0.12.0), and so did `qda_autocode(whole_word = TRUE)`. Now both are words of
    their own, as in the word count. If your texts spell a word in both ways ("Straße", "Strasse"),
    search for both. **If you have coded hits for such a word,** please look through them (A-33, ST-111).
  * **"fi" as one sign:** PDFs can write "fi", "fl" or "ff" as one sign. The search, "keyword in
    context" and the word count now take it for the single letters, so "finden" is found in every
    way. Words with the hyphen that Word does not break ("E-Mail") are found, too (EN-84).
  * **One case per speaker, still the wrong person:** from 0.12.0.9000 to 0.12.0.9003, paragraphs
    after "female respondent 2:", "männliche Person 2:" or "weibliche Stimme B:" went to the speaker
    before without a word if the label was used only once. Now they go to nobody, with a warning.
    **If your transcript has such labels,** delete the cases, make them again and repeat comparisons,
    queries and reports by case. If the cases have variables or a description, keep them and take
    the wrong passages out with "×" (A-32).
  * **Dragging codes:** after a code was dropped beside the code tree, the next thing dragged onto a
    code, such as a panel, moved the first code there (also in 0.11.0 and 0.12.0). Ctrl+Z takes
    such a move back (OF-15).
  * `qda_export(c("all", "qdpx"), ...)` writes the .qdpx, too (F-38). The wiki page about the export
    names the cases (C-28).
  * For contributors: tests for five things of 0.12.0.9003 that none looked at (EN-85).

## Words nobody could find (0.12.0.9003)

  * **Words with invisible hyphens:** texts from a PDF or a website can hold soft hyphens that
    nobody sees. The search, "keyword in context" and automatic coding missed such words without
    a hint, and the word count took one word for two (also in 0.11.0 and 0.12.0). If your texts come
    from there, please search, code and count again (A-30).
  * **One case per speaker, still the wrong person:** from 0.12.0.9000 to 0.12.0.9002, paragraphs
    after "female voice:", "ein Mann:", "tn 3:" or "n.n.:" (A-29) and after "B2?:yes" or "?:yes"
    without a space, "B1? B2?:" and "? or B2:" (ST-110) went to the speaker before without a word.
    Now they go to nobody, with a warning. **If your transcript has such labels,** delete the cases,
    make them again and repeat comparisons, queries and reports by case. If the cases have
    variables or a description, keep them and take the wrong passages out with "×".
  * The price: the short beginning of a sentence that ends like a role, such as "Meine Frau:" ("my
    wife:") or "Das war der Moderator:", now goes to nobody, too. The warning names it.
  * **Several speakers in one segment:** the message said to undo the step with Ctrl+Z. If the
    cases were there before, the click had made no step, and Ctrl+Z undid something else, e.g.
    your last coding. And after splitting the segment and clicking again, the words of the second
    speaker stayed in the case of the first one, too, without a word (also in 0.11.0 and 0.12.0).
    Now jellyqda names these passages: take them out with "×". **If you have split segments after
    making cases,** click the button again and repeat comparisons by case (EN-82).
  * **A label below a heading** in the first segment is also named if it is written as "[B1]:",
    "B1 (laughs):" or "A:", or if a name that is used only once stands below "I:". 0.12.0.9001 named
    the last one, 0.12.0.9002 did not (ST-109).
  * **Code query, filter by variable:** a variable whose name holds " = ", such as the survey
    question "Stress (1 = low / 5 = high)", gave no hits in the app. `qda_query()` in R was
    right. If you have filtered by such a variable, please run the query again (F-33).
  * Saving the same hits as a code twice no longer says that Ctrl+Z undoes it: it would have
    undone an older action (F-32). A code name with a comma is one label in the hits (F-35).
  * The number above the list of codings follows the variable filter (F-36), and the entry of
    a passage memo in the audit trail is in English if the app is (F-34).
  * The README warns that 0.12.0 leaves out paragraphs in "One case per speaker" (B-31).
  * `citation("jellyqda")` names 2027 after an installation with the script, too (B-30).
  * For contributors: tests for three more things about speakers (EN-83), `grDevices` stands in
    `Imports` (B-29), a comment names the right number of files (F-37). MAINTAINING.md names the
    update box, which had the wrong date (OG-6, C-27), and the year for every January.

## Voices nobody recognised (0.12.0.9002)

  * **One case per speaker, still the wrong person:** in 0.12.0.9000 and 0.12.0.9001, paragraphs
    after "??:" or "(?):" (A-27), after abbreviations in small letters such as "int.:" or "befr.:"
    (EN-78) and after words such as "Voice from the back:" (ST-107) went to the speaker before
    without a word. Now they go to nobody, with a warning. **If your transcript has such labels
    and you made the cases with one of these versions,** delete the cases, make them again and
    repeat comparisons, queries and reports by case. Codings and texts were not affected.
  * **Before you delete a case:** its variables and its description go with it. The advice for
    0.12.0.9000 did not say so. If you have added some, keep the case and take the wrong passages
    out with "×", or all passages of a document in R, and make the cases again (A-28):
    `qda_case_unassign("group - B1", "group.txt")`, then `qda_cases_from_speakers("group.txt")`.
  * **A label below a heading:** if the first segment begins with a heading and "B1:" stands
    below it, the segment was left out without a word. It is still in no case, but jellyqda now
    names it and says what to do (ST-108).
  * "Moderator:", "Moderatorin:", "Interviewende:" and "Interviewer_in:" no longer become a case,
    as "Interviewer:" never did. Delete such a case if you have one (EN-79).
  * If a segment begins with the interviewer, the message about several speakers says that it goes
    to nobody (EN-80).
  * What still cannot be told apart: several words that are not all written like a name and are
    used only once ("the guest:", "Everybody at once:") look like the beginning of a sentence and
    stay with the speaker before. Please look through the new cases.
  * The German wiki says that the coding bar shows the coding rule, too (C-25). The lists of
    packages for an installation by hand and for NixOS name `fs` (C-26).
  * For contributors: tests for four things about speakers that none looked at (EN-81). The tests
    run on every pull request, so that they can be a required check (OC-11). The release steps
    in MAINTAINING.md name `cran-comments.md` (OG-5).

## Nobody gets the words of somebody else (0.12.0.9001)

  * **One case per speaker, wrong person:** in 0.12.0.9000, what somebody with an unusual label
    said went to the speaker before without a word, e.g. after "Interviewer*in:", "[Person B]:",
    "Frau von Berg:", "(00:03:10) I:" or "B2:Yes". Now these paragraphs go to nobody, and jellyqda
    says so, in R and in the app. **If you clicked the button with 0.12.0.9000,** delete these
    cases, make them again and repeat comparisons, queries and reports by case: nothing is taken
    out of a case by itself. Codings and texts were not affected (A-23, EN-73, ST-106).
    Deleting a case also deletes its variables and its description: if you have added some, keep
    the case and take the wrong passages out with "×" (A-28).
  * A label that stands alone in its line ("B2:", the text below it) counts as a label. These
    turns were missing before 0.12.0.9000 and went to the speaker before in that version.
  * What still cannot be told apart: a name in small letters that is used only once ("the guest:")
    looks like the beginning of a sentence and stays with the speaker before. Please look through
    the new cases.
  * **Several speakers in one segment:** without an empty line between them, two speakers can be
    in one segment, and all of it goes to the first one. This stays, but jellyqda now names
    these segments and says what to do (EN-77).
  * In a transcript with time stamps, a heading such as "Project: ..." above the first one no
    longer becomes a case (A-24).
  * If no speaker has a label of one word, jellyqda names what it found (A-25, EN-75).
  * Tab reaches the code matrix again after the subcodes with the last cell were folded. New in
    0.12.0.9000 (EN-74).
  * The installation script installs `fs`, too. So far it came along with shiny (OC-9).
  * For contributors: what a speaker is stands in one file, `R/speakers.R` (A-26). Tests for two
    things about the original of a survey (EN-76). Checks on GitHub that hang stop after an hour
    at most (OC-10). MAINTAINING.md no longer says that 0.12.0 was submitted to CRAN (OF-14).

## Cases that hold every paragraph (0.12.0.9000)

  * **One case per speaker** (`qda_cases_from_speakers()`): paragraphs without a label belong
    to the speaker before them, until the next label. They were missing in the case without
    a word, in Word files almost always when a turn had several paragraphs, and comparisons,
    queries and reports by case counted too little. Codings and texts were not affected.
    **In existing projects,** open the document, click the button again (or call the function
    again) and make the comparisons again: missing passages are added, nothing is doubled
    (A-22).
  * If it is not clear who speaks, because more than one word stands before the colon
    ("Mr Smith:", "B1 (laughs):", "B1/B2:"), the paragraphs up to the next label go to nobody,
    and jellyqda says so, in R and in the app. Please assign them yourself (A-22).
  * In a narrow window, a message no longer covers buttons beside it with its empty edge.
  * **Keyboard:** the cells of the summary grid and the code matrix and the lines of "words
    in context" can be used without a mouse: Tab, arrow keys, Enter (OT-12).
  * **Blind copy:** if R had crashed while the older copy was open,
    `qda_intercoder_copy(..., overwrite = TRUE)` could write a damaged copy with the old
    codes. New in 0.12.0 (EN-67).
  * Importing a survey says if the original file was not copied to `originals/`, and no
    document names an original that is not there (ST-104, EN-68).
  * Numbers given as text count as numbers: `qda_open(auto_snapshot = "25")` never made a
    backup, `qda_words(min_chars = "10")` and `qda_plot_cooccurrence(max_codes = "9")` compared
    them as text, `qda_kwic()` and the other graphics stopped with an R error (ST-105, EN-69).
  * README and wiki say that jellyqda does not create a `.gitignore`. Before, they said that
    interview data were excluded from git (C-24).
  * The message about a failed automatic backup has one full stop (F-31). The R example in
    the README runs (C-21, EN-70), its link about names that were left leads to the answer
    (C-22), and it shows umlauts in R files as `\u00e4` (C-23).
  * For contributors: three checks of the browser test no longer fail by chance (EN-71), and
    there are tests for three things none looked at, e.g. that the blind copy holds no
    summaries of the first coder (EN-72). The browser test also writes a summary without a
    mouse and makes cases from speakers.

# jellyqda 0.12.0

## In short

The most important changes since 0.11.0. **Please update**, also from 0.10.0.

  * **Security:** a prepared project file could run code in the app and the report, or
    make jellyqda open a web address. With shiny before 1.16.0, a page of another
    website could read the running app. All three are fixed.
  * **Pseudonymising:** names that run over a line break or stand in the file name are
    replaced, too, and the list no longer switches itself off or loses its ticks. If you
    replaced names at import, please search existing projects and `originals/` for names
    and parts of names.
  * **Cases:** a case variable called `id` mixed up cases in comparisons, reports and
    exports. If you have one, please make them again.
  * **Typed text stays:** summaries, memos, comments and the coding guideline are no
    longer lost by the next action; Save (Ctrl+S) and the red X save them.
  * **Backups:** projects with the same file name in neighbouring folders no longer
    delete each other's backups, and an unfinished or failed backup replaces no good one.
  * **A change and its entry in the audit trail** are saved together or not at all.
  * **Umlauts:** codes, cases, documents and variables that look the same count as one.
    Kappa and case comparisons could be wrong; if a name is listed twice in one of
    yours, please run it again.
  * **Surveys:** jellyqda says before the import that a newer export would add people
    twice, and can skip them.
  * The code matrix, the summary grid and "All codings" are filled when you open them, and
    a click on a coding or a memo shows the place at once, also in another document.
  * Exports: a REFI-QDA file with a relative path is really written, and very long
    codings no longer stop the Excel export.
  * If jellyqda cannot write, it says so and the app goes on. If the project file
    disappears, the app offers to rescue the project (`qda_rescue()`), together with
    what you were just writing.
  * New: the app fits narrow windows, and documents, codes and hits can be used with the
    keyboard.
  * **Scripts: please say where to write.** `qda_export()`, `qda_export_qdpx()`, `qda_backup()`
    and `qda_rescue()` need a `path`, and automatic backups in R need
    `qda_open(..., backup_dir = )`. If that folder cannot be written to, they stop. The
    app works as before.
  * **R 4.2 or newer is needed**, and shiny 1.9.0 or newer (better 1.16.1).

## Jumps that arrive, exports that stay (0.11.0.9037)

  * A click on a coding in the list, on the reference of a memo or on a line of "words in
    context" shows the place at once, also in another document. Before, that document
    opened at its top, and often only a second click went to the place (EN-65).
  * If two projects are exported into the same folder within one second, each keeps its
    files. Before, the second export replaced those of the first without a word (EN-62).
  * `qda_plot_network()` and `qda_plot_cooccurrence()` say if `x` is not the result of
    `qda_cooccurrence()`. Before, they drew "Too few codes", also in a project full of
    codings. `file` in a folder that does not exist creates the folder, as `qda_export()`
    does (ST-91, A-21, EN-63).
  * What you write on a coding is now called a comment in the last two places, too: in the
    list "All codings" and in the window for several codings at one place (F-30, EN-10).
  * If an automatic backup fails, the message also asks whether the folder is
    write-protected, not only whether the disk is full (OF-13).
  * **Pseudonymising from a script:** `qda_import(pseudonyms = )` refuses a table such as the
    result of `read.csv()`. Before, it looked for the column names instead of the names in
    the table: the real names stayed in the project, and only "0 replacements" showed it. If
    you worked this way, please search your projects for names. Files, lines and named
    vectors, and the list in the app, were not affected (ST-92).
  * **Full disk:** a project stays usable when a big file does not fit any more. Before, half
    of the original stayed in `originals/` and took the last space, so nothing else could be
    saved. The message says that there is no space, a failed REFI-QDA export or blind copy
    leaves the older file as it was, and the app says if an original was not copied (ST-100).
    Save no longer says "saved, but without a backup" if the text was not saved (ST-101).
  * Arguments that gave a wrong result without a word are now refused: a folder in
    `qda_merge(backup = )` (no backup was made, ST-93), an id such as `2.9` (it meant 2, also
    when deleting, ST-95) and a `min_overlap` that is no number (all counts were 0, also in
    the intercoder check, ST-96). `qda_query(case = character())` finds nothing instead of
    everything (ST-94).
  * Control characters, as they come with text from PDF files, no longer stop the Word
    codebook and with it the whole export, and graphics with them can be opened (ST-97).
  * More arguments get a message of jellyqda instead of a raw R error, and a memo added while
    another program writes to the project no longer ends in one (ST-98).
  * Two programs that back up one project in the same second no longer stop each other's
    backup (ST-102). On a computer set to Turkish, the id column of a Qualtrics survey is
    found (ST-103).
  * Thousands of codings in one very long document are read about forty times faster (ST-99).
  * Website: the privacy statement lists everything the live demo, the assistant and drift &
    play keep in your browser. Nothing of it leaves the browser (C-20).
  * For contributors: the tests need testthat 3.2.1 or newer, as `DESCRIPTION` now says
    (OF-12). The browser test clicks on codings and memos in other documents, looks at the
    window for several codings and finds three faults it missed before (EN-64). `AGENTS.md`
    says when to run it (EN-66), `MAINTAINING.md` names win-builder before CRAN (OF-9).

## Backups only where you said, and clearer words (0.11.0.9036)

  * **Backups in R go only into the folder you name.** If it cannot be written to,
    `qda_backup()` and `qda_merge()` stop. Before, they took a folder in the project folder
    and only warned. If an automatic backup fails, jellyqda warns once per opened project.
    The app still takes the other folder, so that no backup is lost (EN-58, B-25, ST-88,
    OF-8).
  * The RStudio menu entry "Backup project" asks for the folder, unless you gave one with
    `qda_open(..., backup_dir = )`. Before, it chose `jellyqda-backups/` itself (EN-59,
    B-26, ST-89, OF-9).
  * `qda_plot_portrait()`, `qda_plot_network()` and `qda_plot_cooccurrence()` say what is
    wrong with `file` or `x`. Before, you got an R error such as "argument is of length
    zero" (ST-86).
  * **One word for one thing.** What you write on a coding is a comment everywhere, also in
    "Undo" and when you compare two people's codings; a memo is a text of its own. In the
    German app a survey is an "Umfrage" everywhere (before also "Fragebogen"). The tables
    of the summary after Mayring (analysis, CSV and report) have a column "Document"
    instead of "Case", because that is what it lists. Functions and their columns keep
    their names (EN-10).
  * Links in `README.md` that led to files not in the CRAN package are full addresses (EN-60,
    B-27, ST-90).
  * For contributors: GitHub runs the test in a real browser when the app changes, with new
    checks for narrow windows, dragging, the report and drafts; tests that only searched
    the source for a wording are gone (EN-11). `MAINTAINING.md` says that there is no
    deputy at the moment (OG-2) and to check who a commit names before merging (OT-4).

## What CRAN asked for: you say where files go (0.11.0.9035)

CRAN did not accept 0.11.0 and asked for five changes. All are in this version; 0.12.0 will
be submitted again.

  * **Please adjust your scripts: functions that write files have no default place any
    more.** `qda_export("all", "exports")`, `qda_export_qdpx("project.qdpx")`,
    `qda_backup("backups")` and `qda_rescue("new.jellyqda")` need a path. Without it they
    stop, write nothing and show an example. Before, they wrote next to the project, and
    `qda_backup()` even outside its folder (EN-51, B-18, ST-80, OF-5).
  * **Automatic backups in R scripts are written only with a folder:**
    `qda_open("a.jellyqda", backup_dir = "../backups")`. `qda_merge()` takes this folder
    for its backup, or its own `backup_dir`, and stops before it changes anything if there
    is none. **If your scripts relied on the automatic backups, please add the folder.**
    jellyqda reminds you once per opened project (EN-51, ST-85).
  * **The app works as before** and writes to the same places.
  * Opening a project in R no longer creates the empty folder `jellyqda-backups` outside the
    project folder. `qda_project()$backup_dir` is `NA` if no folder was given (EN-52).
  * The message about a project file that is gone and the overview report name calls that
    work: `qda_rescue("new.jellyqda")`, `qda_export("report", "exports")` (T-161).
  * The argument `auto` of `qda_backup()`, meant for internal use, is gone.
  * The RStudio menu entry "Show coding stats" writes a message that can be suppressed
    (EN-53, B-19, ST-79).
  * `DESCRIPTION` gives references as CRAN wants them and quotes only names of software;
    the licence file of the CRAN package names the author (EN-54, EN-55, B-20 to B-22,
    ST-81 to ST-83).
  * The tests no longer leave a cache of 'bslib' in the home folder (EN-56, OF-6, ST-84), and
    new ones check what CRAN reads by hand (OF-7).
  * README, website, `CITATION.cff` and `MAINTAINING.md` no longer say that 0.11.0 is under
    review at CRAN (B-23, EN-57). The help of `qda_app()` no longer calls shiny, bslib and
    fontawesome suggested packages: they come with jellyqda (B-24).

## Cases stay apart, pseudonyms keep their ticks, quitting saves (0.11.0.9034)

  * **A case variable called `id` no longer mixes up cases.** jellyqda counted codings for
    the wrong case, and "Delete case" deleted another one. The names `name`, `description`,
    `documents`, `passages` and `sources` replaced columns of `qda_cases()` as well. All
    names are written in lower case; 0.10.0 and 0.11.0 are affected, too. Your project is
    fine, but if you have a case variable with one of these names, please make case
    comparisons, reports and QDPX exports again. In `qda_cases()` such a variable now has
    the column `id 1` (A-19).
  * **The dialog for pseudonyms opens with the ticks of the active list.** Before, "ignore
    upper/lower case" was off again and "whole words only" on again when you opened it a
    second time, e.g. to add a name: after "Apply", the next import froze names that would
    have been replaced before. This was so in all versions with this dialog. If you
    changed the ticks and opened the dialog again before an import, please search these
    documents for names (EN-47, ST-74).
  * **Two windows that load again at the same time keep their own list of pseudonyms.**
    Before, one could lose its list without a word, and the next import froze the real
    names (ST-77).
  * **The red X saves what you are just writing**, e.g. a memo or a comment. Before, it
    was gone, although the question says that your work is saved. What belongs to nothing
    yet is shown first; the next click quits (EN-50).
  * What you type right after Ctrl+S in a new memo goes into this memo, also if you then
    click EN/DE or the red X (ST-76). A memo saved with its button is no longer reported
    as "not saved" (ST-78).
  * A double click on EN/DE, "Reset layout" or "Rescue project" no longer saves a new memo
    twice (EN-48, ST-75).
  * After Ctrl+S and Ctrl+Z, a comment that ended with a space is no longer reported as
    "not saved" (EN-49).
  * Word frequencies count "don’t" from Word as one word and leave it out like "don't";
    before, "don" and "didn" were in the list. Searching finds both apostrophes (A-20).
  * The undo message says "Comment of coding #1 changed" instead of "Memo", like the field
    in the app (part of EN-10).
  * README, website and `SECURITY.md` say which security problems 0.10.0 and 0.11.0 have
    (OS-10, OS-11). The German wiki page on the user interface is complete again (C-19).
  * For developers: `11-page-load.js` has one function per topic (OQ-4), and a new workflow
    measures the test coverage once a month (OF-1).

## Pseudonyms and typed text survive a new page (0.11.0.9033)

  * **After "Rescue project", the list of pseudonyms stays active.** Before, it was off
    without a word: the next import froze the real names and copied the original to
    `originals/`. If you did this with 0.11.0.9007 to 0.11.0.9032 while a list was active
    and imported documents afterwards, please search them for names (ST-69).
  * **"Reset layout" and the EN/DE button** save what you are just writing and keep the
    list of pseudonyms, like "Rescue project". Before, both were gone, in 0.10.0 and 0.11.0
    as well: if you clicked one of them while a list was active and imported documents
    afterwards, please search the documents and the folder `originals/` for names (OS-10).
  * **The coding guideline closes only with "Save" or "Cancel".** Esc or a click beside it
    dropped the typed text (ST-70).
  * **The Mayring table shows your saved texts when you open it again**, and passages
    coded since then. Before, it showed the state of the first opening: a saved paraphrase
    looked lost, but it was in the project.
  * "Rescue project" in a second window joins the rescued project; before, it made a second
    copy, and the app went on in that one (ST-71, EN-46).
  * "Rescue project" and `qda_rescue()` take the home folder if the folder of the project
    cannot be written to; before, they stopped with "unable to open database" (ST-73).
  * A space before Ctrl+S or Enter in the comment of a coding stays; before, "one two"
    became "onetwo" (ST-72).
  * Comment and Mayring fields of a coding, saved with one click, are one undo step (F-28).
  * Case comparison by cases: if only one case has a variable in both spellings of an
    umlaut, the other cases keep their values; they stood under "(ohne)" (ST-68, EN-45).
  * The German app says "Datei geladen" instead of "Upload complete" (F-29).
  * For developers: the guides name the browser test (OF-4), which has eight new checks.

## No typed text gets lost, second round (0.11.0.9032)

  * **Ctrl+S twice in a new memo no longer loses text.** What was typed between two quick
    Ctrl+S was gone, although the app said "Saved". The same happened with Ctrl+S and
    then "Save" (ST-60, EN-41).
  * **A memo stays visible while you write it**, even if the filter, the search or "only
    this document" would hide it. Before, it vanished after Ctrl+S, and what was typed
    next was not saved (ST-61, EN-42).
  * **A new memo you have started keeps its text if you choose another kind**, e.g.
    "+ Code"; before, the form was empty (ST-63).
  * **"Rescue project" also saves what you were just writing**: summaries, memos,
    comments, the coding guideline and the Mayring table. Before, the page was loaded
    again and that text was gone. What belongs to nothing in the project yet, e.g. the
    memo field of the coding bar, is shown in the message (ST-65).
  * Ctrl+S right after Enter in a comment or after "Save summary" saves the newer text;
    before, a message said that the project held another text (EN-43). Text typed after
    pressing Enter twice stays as well (ST-64).
  * Removing a comment while another program writes to the project shows a message;
    before, the session ended (ST-62, EN-44).
  * If a document has a variable in both spellings of an umlaut, both values can be found
    again: queries, the case comparison and `qda_cases_from_variable()` look for the exact
    spelling first (ST-66).
  * `qda_case_matrix()` and `qda_cases_from_variable()` give a clear message for `NA` or
    several names (ST-67).
  * The German app no longer says "No file selected" next to "Dateien..." (F-27).
  * The package names REFI as copyright holder of the REFI-QDA schema that comes with the
    tests (OL-4).
  * For developers: `node dev/browser-test/typing.js` types in a real browser and then
    reads the project file (part of EN-11).

## Other websites stay out, typing goes on (0.11.0.9031)

  * **Security: the running app refuses pages of other websites.** With shiny before
    1.16.0 (CVE-2026-123725), a page open in another tab could read the project while the
    app was running, and import text files whose place it knew. jellyqda now refuses such
    connections itself and says at the start that shiny is too old. In RStudio Server it
    cannot check this: there, please update shiny to 1.16.1 or newer. 0.10.0 and 0.11.0 are
    affected (OS-9).
  * The install script updates shiny if it is older than 1.16.1; before, it only added
    missing packages (OC-8).
  * **Writing goes on after Ctrl+S in a new memo and in the coding guideline.** Both
    closed after the backup, and what was typed until then was lost (ST-53). Text typed
    right after Enter in a comment or after "Save summary" stays as well (ST-56).
  * A second Ctrl+S while the first one is still working saves the newer text; before, a
    message said that the project held another text (ST-55).
  * **If jellyqda cannot write to the project file**, the app says so and goes on; before,
    the session ended when coding or deleting, and the text of a memo was lost. If the
    file was moved or deleted, every action leads to "Rescue project" (ST-54).
  * **Variables that look the same are one.** An umlaut can be stored as one character or
    as two (often from a Mac): the case comparison then showed the same value twice, and
    a query left out documents without a word. Old projects are read correctly as well.
    If a value is listed twice in one of your comparisons, please run it again (EN-40,
    ST-57).
  * Undo in a project from an unpacked backup no longer loses the original of a document
    with a backslash in its file name (Linux, macOS; EN-39).
  * Ctrl+M saves the memo also while the cursor is in the memo field of the coding bar
    (ST-59).
  * `qda_query()`, `qda_query_to_code()`, `qda_case_update()` and `qda_intercoder_diff()`
    give a clear message for `NA` or several values (ST-58, A-18).
  * The package description no longer says that every action can be undone: an import and
    a merge cannot (B-17).
  * Wiki, README and website: where the red X is, a picture that shows the import, which
    versions have a DOI, and Codex among the AI tools (C-15 to C-18).
  * 0.12.0 is planned for early January 2027 and does not wait for CRAN. Its release notes
    are the part "In short" above (OF-3).
  * CI: only the last step of the website workflow may publish (OC-3). Tests for undoing
    actions of older versions (OF-1).

## Typing on after Ctrl+S, the same letters are the same name (0.11.0.9030)

  * **Text typed right after Ctrl+S is no longer lost.** In 0.11.0.9029, words in the
    middle of the text were missing if you went on writing at once (ST-48).
  * **An old draft no longer replaces a newer text.** Save (Ctrl+S) leaves a text alone
    that was changed after the draft was typed, and shows the draft instead (EN-35).
  * The memo field of the coding bar keeps its text after Ctrl+S; it is saved with the
    code or with "Save memo" (ST-49, F-25). Names typed in the cases window stay as well
    (F-26).
  * `qda_intercoder_copy()` stops if the folder already holds another project's original
    with the same name; before, backups of the copy contained that file (ST-50).
    `qda_rescue()` now notices this too if the old folder was deleted (EN-36).
  * **Codes that look the same are one code** for the intercoder comparison, for merging
    projects and for moving codes. An umlaut can be stored as one character or as two
    (often from a Mac or a PDF); if the two projects differed in that, kappa was wrong
    and the code was there twice (ST-51, A-17). The same holds for names of cases and
    documents (EN-37). If you compared projects in which a code is listed twice, please
    compare them again.
  * A newer export of a survey can be imported again if a question holds such an umlaut
    and the first import was made before 0.11.0.9029 (A-16).
  * A backup of a project with a backslash in the name of an original (Linux, macOS)
    finds that original again after it was unpacked (EN-38).
  * `qda_intercoder_copy()`, `qda_merge()` and `qda_export()` check their path before
    they write (ST-52).
  * Code maps on the website: screen readers no longer skip the buttons in the graphic
    (OT-10).

## Typed text stays, nobody new is left out (0.11.0.9029)

  * **Typed text no longer disappears.** After Ctrl+S, a click on a coded passage or any
    other action, text that was not saved with the button of its field was gone: in the
    summary grid, while editing a memo and in the fields of a coding. It now stays in
    the field, and **Save (Ctrl+S) saves it** before it writes the backup: summaries,
    memos, the fields of a coding, the coding guideline and the Mayring table. The
    cursor stays where it was. 0.10.0 and 0.11.0 are affected
    (F-20). After Ctrl+Z the summary grid shows the text that is in the project (F-21).
  * **Skipping known people of a survey needs an id column**; people without an id are
    always imported. Before, somebody new could be left out because of the row number
    (EN-32, ST-43).
  * `qda_rescue()` stops if the folder already holds another project's original with the
    same name. Before, later backups contained that file (EN-33, ST-44).
  * An export or backup in the app that cannot write shows a message; before, the
    session ended (F-22).
  * REFI-QDA export: the characters U+FFFE and U+FFFF are left out; one of them made the
    whole file unreadable for other programs (F-24).
  * A backslash in a file name (Linux, macOS) no longer prevents every backup and merge;
    in the ZIP file it becomes `_` (ST-46).
  * `qda_open()`, `qda_backup()` and `qda_export_qdpx()` check their path before they
    write; `NA` or `""` created files such as `NA.jellyqda` (ST-47).
  * Umlauts written as two characters (often from a Mac or a PDF) are found by the
    search, and two codes can no longer look the same (EN-9).
  * Variables of documents and cases: what another window changes at the same moment is
    no longer lost (EN-23).
  * The code tree shows the old name again if a new one is refused (ST-45). The Mayring
    table for Excel has English headings in the English app (F-23). Two lists in the
    document panel work better with screen readers (OT-8).
  * `citation("jellyqda")` names the year of the installed version (OL-3).

## Wiki, website and rules brought up to date (0.11.0.9028)

  * German wiki: the export page names everything the files and the report hold, in the
    order of the report (C-8); the undo page lists all actions that can be undone
    (C-13); all pages say "du" (C-9). Both languages: the report has a chapter with
    graphics.
  * App and wiki say "backup" throughout, no longer "Sicherungspunkt" or "restore
    point" (part of EN-10). Four texts of the app say "du" like all others.
  * The start page no longer promises undo "for everything" (C-10) or that the release
    ZIP installs offline in any case: the other R packages must be there (C-11).
  * New: `AGENTS.md`, the rules of the code for AI assistants and a short overview for
    people (EN-13). `READABILITY.md` lists all 16 long functions (OQ-3), the README
    names Codex (OT-1), `SECURITY.md` keeps ways to report and the CPE apart (OS-6).

## Usable without a mouse, easier to read (0.11.0.9027)

  * **Documents, codes, codings, search hits and memos can be reached with the
    keyboard.** Tab goes from one to the next, a frame shows where you are, Enter or
    space works like a click; on a code, the arrow keys fold its subcodes and F2
    renames it. Screen readers call them buttons and say which one is chosen. Marking
    text still needs a mouse (OT-7).
  * **Text on a code's colour is black or white, whichever reads better.** On blue it
    was hard to read, in the code tree, the coding bar and in coded passages. Every
    colour now reaches the contrast of 4.5 : 1 that the wiki promises, your own
    colours too (OT-5).
  * The browser window has a title: the project, then "jellyqda". The handle between
    two panels says its position, three fields in "Cases" have a name, and the text
    can be scrolled with the keyboard (OT-5).
  * Website: the DOI in the footer is recognisable as a link, and the install lines
    and the example script can be scrolled with the keyboard. On a phone the copy
    buttons have a name for screen readers again (OT-6).

## Files where they belong, surveys without doubles (0.11.0.9026)

  * **A newer export of a survey no longer adds everybody twice without a word.**
    jellyqda knows a survey by its file; a newer export is another file, so all
    people in it counted as new. Now the dialog says before the import how many ids
    are in the project already, and can skip these people; in R:
    `qda_import_survey(skip_known_ids = TRUE)`, and a warning otherwise. They are not
    skipped without asking, because two surveys can both have the ids 1, 2, 3
    (F-18).
  * **`qda_export_qdpx("x.qdpx")` writes the file.** With a path relative to the
    working directory it reported success, but the file was gone. 0.11.0 and earlier
    are affected (ST-38).
  * A new project opened with a relative path no longer counts as deleted after
    `setwd()` (ST-39), and `qda_backup("backups")` works (ST-40, EN-31).
  * **A new backup is never deleted at once.** Since 0.11.0.9025 this happened when a
    script made more backups than `keep` within a second or so (ST-37, EN-29, F-19).
  * Backups of projects with brackets, `+` or similar in the name are rotated too;
    before, they piled up, and a name with `{` stopped the backup (EN-30). A new
    project says which characters of its name can cause problems on other computers;
    letters, digits, `-` and `_` are safest.
  * `qda_backup(keep = 0)` stops with a message; before, it deleted all backups
    (ST-41). What an interrupted backup left behind is removed after a day (ST-42).
  * `qda_rescue()` into another folder takes the original files along and names those
    it cannot copy; before, later backups lacked them (EN-6).
  * `qda_intercoder_adopt()` says when the other coder's codings have memos: they are
    not taken over (EN-7).
  * The warning about a PDF without text no longer says "kept in originals/" when
    names were replaced and nothing was copied (EN-8).
  * **R 4.2 or newer is needed.** jellyqda promised R 4.0, but `readxl` 1.6.0 needs
    4.2, so a new installation on Ubuntu 22.04 failed (OC-6). GitHub now tests with
    R 4.2 as well (OC-7). jellyqda also names the oldest version of shiny it works
    with (1.9.0), so that an older one is updated with it (the install script does
    that only since 0.11.0.9031, OC-8).

## Backups that hold what they promise (0.11.0.9025)

  * **No backup replaces or deletes another one.** The file name holds the time in
    seconds. Two merges within one second shared one file, so the backup from
    before the first was lost; since 0.11.0.9024 it could even be deleted. This
    could happen in scripts with small projects (ST-32, EN-25, F-16).
  * **A backup is complete although another window or program is writing to the
    project.** Before, half a change could end up in the zip file, without a
    message (ST-33).
  * After a backup failed on a full disk, the space is free again. With versions of
    the zip package before 3.0, nothing more could be saved until R was closed
    (EN-24). The next automatic backup is tried after the usual number of actions,
    not after every single one (EN-27).
  * A merge stopped by an error leaves no `_before-merge.zip` behind (ST-34).
  * The clear message "another program is writing" comes for backups and exports
    too (ST-35).
  * Details of a document that are JSON, but not what jellyqda writes, count as
    damaged and no longer stop the document list (ST-36, EN-28).
  * README, website and wiki said that everything can be undone. An import cannot,
    and they say so now (C-10).
  * **Security, for the record:** up to 0.11.0.9023, 0.11.0 included, a prepared
    project file could make jellyqda open a web address. Fixed in 0.11.0.9024
    (OS-8).

## Backups, surveys and clear messages (0.11.0.9024)

  * **A failed backup no longer pushes out a good one.** If writing stopped
    halfway (full disk), the broken zip file stayed, counted as a backup, and the
    rotation deleted a good one instead. A backup now gets its name only when it
    is complete. A failed automatic backup is reported, once per opened project,
    in the console and in the app; before, nothing was said (EN-20).
  * **A survey imported again with a key list no longer adds everybody twice.**
    If the id column holds names from the key list, people who are in the project
    under their real name are recognised; you get the known hint that their
    documents keep the real names. If the same file adds documents again (another
    id column, or the first time with a key list and now without), a warning
    asks you to check for people who are in it twice (ST-28).
  * Clear messages instead of "attempt to write a readonly database" and
    "database is locked": for a write-protected project of an older version, and
    when another program is writing to the project file (EN-21, ST-29, ST-30).
  * Damaged details of one document no longer stop the document list, the import
    and the report. Opening the project names the document or case; its variables
    cannot be changed, so that nothing left of them is replaced (EN-5, ST-31).
  * A merge that changes nothing leaves no `_before-merge.zip` behind (EN-22).
  * Text in a project file that should be JSON is never taken for a file path or
    a web address. A prepared project file could make jellyqda open one.

## Fixes checked against each other (0.11.0.9023)

All commits were read for fixes that a later fix took back. None was lost by
accident; three loose ends are tied up:

  * **A merge that changes nothing keeps the undo history.** Merging the same
    copy a second time cleared it, although nothing was new. The audit trail
    names such a merge `merge_unchanged`.
  * **The open project is recognised under another path** (another spelling,
    a link) by the intercoder comparison and `qda_merge()` too, not only by
    `qda_intercoder_copy()` (completes F-8). Before, a project could be
    compared or merged with itself.
  * A comment in `R/query.R` still described two undo steps for "Save hits as
    code"; it is one since ST-19.
  * `VALIDITY.md` has a new section **Settled decisions**: behaviour that is
    meant to be this way, with the reason and the test. Audits and AI
    assistants read it before they report or change something.

## A change and its entry in the audit trail are saved together (0.11.0.9022)

  * Every action writes two things: the change itself and the entry for the audit
    trail, which undo needs as well. They were saved one after the other. If the
    second one failed (full disk, project file replaced by a cloud service), the
    change was there, but not logged, and undo did not know it. Now both are
    saved or neither, and the error message says that something went wrong. This
    holds for all actions, for undo and redo, import and merge (EN-2).
  * A survey with "one code per question" is imported completely or not at all.
    After a failed import no copy stays behind in `originals/`.
  * The automatic backup waits until the change is saved, so it is in the backup.

## Fixes from the audit and the stress test (0.11.0.9021)

  * **Importing a file again does not remove names, and jellyqda now says so.**
    A document the project already has is skipped. With a key list the app
    still reported "Imported with pseudonyms", and a survey gave no message in
    the console. Now a warning names the way out: a new project (ST-27).
  * **A very long coding no longer stops the export.** From 32,768 characters
    on (about 5,000 words) no Excel file, codebook or report was written, and
    closing the app hung without a backup. The Excel cell is now cut and ends
    in "[...]", the CSV has the full text. Closing makes the backup first, and
    an error in one step stops neither the other one nor closing (EN-15).
  * **Merging: different coding guides are shown.** If a code has another
    definition, anchor example or coding rule in the other project, the preview
    names it and counts a conflict; so do descriptions of cases. An empty
    description of a case is filled in (EN-4).
  * **The backup from before a merge is kept.** It is the only way back, but was
    deleted after ten more backups. Its name ends in `_before-merge.zip`; delete
    it yourself when you no longer need it (EN-3).
  * If the backup fails while saving, the app says so and why (EN-17).
  * A write-protected project gives a clear message and is no longer left half
    open (ST-25).
  * `qda_intercoder_diff()` stops at an unknown code, before it looked like "no
    disagreements"; a label is enough if only one code has it (A-14).
    `qda_query()` stops if `vars` has no names, before it was ignored (A-15).
  * Pseudonymising: the preview in the app counts names in file names too
    (EN-18); a missing replacement (`NA`) stops the import with a clear message
    (ST-26); the help says that "InterviewAnnaSchmidt" is not found (EN-19).
  * Intercoder table: the note under it explains the kappa "–" correctly (A-13).

## Safer project files and backups (0.11.0.9020)

  * **A prepared project file can no longer run code** in the app or the
    report. Quotation marks in code names and names of variables, and colours
    that are none, could add foreign HTML; it was enough to open or merge the
    file. All text from the project now goes through one function, colours are
    checked when they are read. Affects 0.11.0 and older versions too: until
    you have updated, open only project files from people you trust (EN-14).
  * Names with quotation marks work: they are shown completely in tooltips,
    and such a case variable can be deleted.
  * **Backups of projects with the same file name** in neighbouring folders no
    longer delete each other. The name of the ZIP now holds a short key of the
    folder (`study-1a2b3c4d_20261223-120000.zip`). Backups with the old names
    stay; delete them yourself when you no longer need them (EN-1).
  * **Pseudonymising:** where a name runs over an empty line, the two
    paragraphs are no longer joined (F-14).

## Pseudonymisation finds more spellings (0.11.0.9019)

**Please check projects pseudonymised with 0.10.0 up to 0.11.0.9018:** search the
texts for parts of the names (only "Schmidt") and look at the document names.
jellyqda skips a file the project already knows, so import affected documents into
a **new project**. Codings cannot be taken along. The old project and its backups
still hold the names: delete them when you no longer need them.

  * **Names over a line break stay no longer in the text.** "Anna Schmidt" was
    replaced only with one normal space in between. Now it is also found over
    a line break (often in PDFs), with no-break or double spaces, divided at
    the end of a line, and with typographic apostrophes and hyphens. The
    preview counted only the other hits and gave no hint (F-11).
  * **File names:** `Interview_Anna_Schmidt.txt` kept the name as the name of
    the document. Forms with `_`, `-`, `.` or without a space are replaced,
    in upper and lower case; the same holds for the ids of a survey (F-13).
  * **Numbers in the key list** no longer spoil other replacements: an entry
    such as "2" could leave control characters in the text (F-12).

## Narrow windows (0.11.0.9018)

  * **The app fits narrow windows** (RStudio viewer, half a screen, large
    zoom). From 760 to 1099 pixels the text stands next to one side panel;
    below that one panel fills the window, and a bar at the bottom switches
    between documents, text, codes, memos and the tables. A click on a
    document, a coding or a search hit leads to the text. Before, the text
    was a few pixels wide there.
  * Windows from 1100 pixels look as before; the layout you arranged is kept.
    The app still runs on your own computer only, a phone cannot open it.

## Fixes from the review and the bug hunt (0.11.0.9018)

  * **Pseudonymisation is never skipped silently:** a key file that does not
    exist, an empty list or a line without `=` now stops the import before
    anything is stored; the dialog of the app says which line it cannot read.
    Before, the documents were imported with the real names. This also holds
    for a missing key file with `=` in its path.
  * **Key lists from Excel:** a CSV in Windows encoding is read correctly (with
    a warning), and the first name of a CSV in UTF-8 is recognised. Before,
    such names were not replaced.
  * **Clearer dialogs:** messages about the key list stand in the dialog and no
    longer cover its buttons; an unfinished line is red only after "Apply".
    Documents left out when merging are named, not counted as conflicts.
  * **Names from a Mac:** umlauts in file names, ids, questions and variables
    are recognised in both ways of writing them.
  * **Pseudonymised surveys:** the name of the survey file, the questions and
    the names of the variables are replaced as well, in the project and in the
    audit trail.
  * **Backups** hold only the originals of their own project. Before, projects
    in the same folder got each other's files. Damaged details of one document
    lead to a warning, not to a missing backup.
  * **Same answers, different people:** the intercoder comparison and
    `qda_merge()` tell documents with the same text apart by their name.
    Before, codings of the second person counted for the first one. Where
    this is not certain, the document is left out and reported.
  * **Undo after a merge** no longer removes merged codings: steps from before
    the merge cannot be undone any more (restore the backup instead).
  * **Merging notes:** the memo, paraphrase and generalisation of a coding
    both projects have are filled in; different texts count as a conflict.
  * **Long survey questions** (over 60 characters) with the same beginning no
    longer share one code; the second one is called "... (2)". Later imports
    find the right code again.
  * **shiny 1.16** shows spinners and a pulsing bar by default; the app
    switches them off and looks as before.
  * **Damaged CSV files** no longer crash R: a survey file with bytes that do
    not exist in its encoding is read, unreadable characters become "?"; one
    whose first line is cut off inside a quotation is refused with a message.
    Found by the importer fuzzer (`dev/fuzz/`).
  * **Lists of the app act on what they show:** "Delete" next to a variable
    whose name contains `|` deletes that variable; the variable filter works
    with `=` in names and values; "Code all hits" names the total (also over
    200) and codes exactly these places (overlapping hits count once); after
    a jump to another document "Split here" waits for a click in its text.

## Checking and handover (0.11.0.9018)

  * New: `VALIDITY.md` (how jellyqda is checked, sources of the known answers,
    known limits) and `MAINTAINING.md` (build, test, release, handover).
  * **Releases:** from 0.12.0 on at most one a month. 0.12.0 comes once CRAN
    has decided on 0.11.0, later ones do not wait for CRAN. Development
    versions as before, without a tag.
  * README (installed version example), CITATION.cff (status of main) and
    the update box on the website name 0.11.0.9018.
  * The fuzzing installs fast-check with fixed versions and checksums
    (`dev/fuzz/js/package-lock.json`).

## CI and supply chain (0.11.0.9017)

  * App: ids of codes and codings are escaped in the merge dialog and in the list of
    overlapping codings, as a precaution against prepared projects (found by code
    scanning; whether it could be exploited was not tested, OS-4).
  * Workflows: lintr, testthat and CodeQL fixed; all actions pinned to
    commit SHAs; least-privilege tokens; OpenSSF Scorecard badge.
  * README (installed version example), CITATION.cff (status of main) and
    the update box on the website name 0.11.0.9017.

## Undo labels for cases, version plan (0.11.0.9016)

  * **Undo and redo of case actions** show a readable label in the app
    language ("Fall angelegt" / "Case created", "Fallvariable gesetzt:
    'Alter'" ...) instead of the raw action name (`case_add`,
    `case_var_set` ...), also for steps without their own description
    (audit F-10). A test checks that every undoable action has a label
    with an English translation. An unknown action name still shows the
    name itself, without an error (ST-24).
  * **Version plan:** the next release after the CRAN decision on 0.11.0
    is **0.12.0**, not 0.11.1: besides fixes, the development version has
    new functions (e.g. `qda_rescue()`). README, wiki, announcement
    template and CITATION.cff say so; the entries below that still name
    0.11.1 were written before this change.

## Readable code, part 4 (0.11.0.9015)

No change in behaviour: badges, preview images, website and code maps are
the same as in 0.11.0.9014 (compared byte for byte, the website icons
pixel for pixel in screenshots, light and dark).

  * **No pictures in code** (ClearFOSS RC-5a): the icons of the website
    scripts (menu, copy, tick, close) are one sprite,
    `website/assets/icons.svg`; the badge symbols are files in
    `dev/assets/`; the preview images use the logo file.
  * **Long texts out of code** (RC-5a): the explanations of the code maps
    are in `dev/depmap/texts.json` (English and German).
  * **Exception recorded** (RC-5): the family footer files keep their own
    `<style>` block on purpose; `READABILITY.md` names all three files.

## Readable code, part 3 (0.11.0.9014)

No change in behaviour: the app, the website and the code maps look and
work as in 0.11.0.9013 (checked by comparing the output before and after).

  * **Nesting** (ClearFOSS RC-1): reading undo steps back from the
    database (`R/history.R`) and the developer tools (code maps,
    screenshots, family footer) are nested at most three levels deep.
  * **One language per file** (RC-5, RC-5a): the jellyfish of the dark
    mode button is now `inst/app/www/jq-dive.svg`; the page of the code
    maps is split into HTML, CSS and JavaScript files; the early theme
    script of the 404 page is its own file.
  * **Header comments** (RC-6): the entry stylesheets of the website, the
    page frame `baseof.html` and the code map template now say what they
    are for.
  * `READABILITY.md` lists what is left and the deliberate exceptions.

## Readable code, part 2 (0.11.0.9013)

No change in behaviour: the Word codebook, the HTML report, the document
view, the co-occurrence heatmap and the database schema are byte for byte
the same as in 0.11.0.9012.

  * **Nesting** (ClearFOSS RC-1): no code in `R/` and in the app
    JavaScript is nested deeper than three levels. The Word codebook, the
    anchor numbers of the report, the cells of the co-occurrence heatmap
    and the jump to a search hit (`scrollToChar()`) each got small, named
    helpers.
  * **One language per file** (RC-5, RC-5a): the CREATE statements of the
    project database moved from `R/schema.R` to `inst/sql/schema.sql`, the
    CSS of the HTML report and of `qda_view()` to `inst/report/`.
  * **Speaking names outside `R/`** (RC-2): `tmp`, `res`, `df` and `val` in
    the installer, the demos, `data-raw/`, `dev/` and the tests.
  * READABILITY.md lists the measured state of RC-1 and RC-5/RC-5a and the
    places that are still open.

## Stress test and audit, 19 December 2026 (0.11.0.9012)

  * **`qda_code_guide()` always returns the same columns** (stress test
    ST-23): setting an unchanged guideline returned the column `rule`
    instead of `coding_rule`, so a script reading `res$coding_rule` got
    `NULL` on the second call. Now both ways return `id`, `label`,
    `definition`, `anchor` and `coding_rule`; `?qda_code_guide` names them.
  * **History and undo survive an action without a label** (ST-24): an
    undoable event without a stored description whose action has no label
    (such as `case_add`) stopped `qda_history()` and `qda_undo()` with
    "subscript out of bounds"; `qda_undo()` then restored the data but
    wrote no undo entry. Today every undoable action stores a description,
    so this could not happen yet; now the action name is shown instead.
  * Version numbers and dates brought in line in README.de.md and the
    announcements (audit B-14); GLASSBOX.md uses the new name of criterion 2,
    "Free Open source", and names the MIT licence (B-13).

## Readable code (0.11.0.9011)

No change in behaviour: the R scenario (118 steps), the app in the browser
(79 steps) and all exports give the same results as 0.11.0.9010, apart
from time stamps.

  * **Readable names** (ClearFOSS RC-2): short or cryptic names of local
    variables and internal helpers in `R/` are now speaking names (for
    example `.chg()` -> `.change_record()`, `.svg_text_w()` ->
    `.svg_text_width()`). Exported functions and their arguments are
    unchanged.
  * **Comments** (RC-6): missing comments added, wrong ones corrected,
    the remaining German comments translated; internal helpers document
    what goes in and what comes out.
  * **Shared helpers instead of copies**: `.or()` and `.text_or_empty()`
    (utils.R), `.shorten()` and `.select_box()` (app_helpers.R) and
    `.segment_at()` (segments.R) replace several local copies;
    `.source_meta()` is merged into `.resolve_source()`; the unused
    `.with_changes()` is removed.
  * **Long lines** broken to at most 120 characters.
  * **READABILITY.md** lists the abbreviations that remain, the
    conventions, the exceptions and how the equivalence was checked.
  * `dev/ui-map/ui_actions.py` follows the rename of `.chg()`.

## Audit 17 December 2026, afternoon (0.11.0.9010)

  * **Word frequencies within a code count each passage once** (audit
    A-11): `qda_words(code = ...)` and the app tab counted the words of
    every coding, so a passage coded by two subcodes (or by the code and a
    subcode) counted its words twice. Now the union of the coded passages
    per document is counted, as `qda_stats()` does.
  * **Equally frequent words in the same order everywhere** (A-12): ties
    are sorted by their characters (byte order), not by the computer's
    language settings, so the cut-off of `n` picks the same words on every
    computer.
  * **Summary grid for screen readers** (F-7): the pen for a written
    summary is labelled in the app language ("Zusammenfassung
    geschrieben" / "summary written") instead of always "summary".
  * **Blind copy never replaces the open project** (F-8):
    `qda_intercoder_copy()` also recognises the open project file under
    another spelling (case-insensitive file systems on macOS and Windows,
    links) by its device and inode.

## Stress test 17 December 2026 (0.11.0.9009)

  * **`qda_rescue(path)` checks its argument** (ST-21): `NA`, `""`, a
    number or several paths created odd files such as `NA.jellyqda` in the
    working folder or stopped with R's own messages. Now a clear message,
    and nothing is written. An existing folder as `path` gets the default
    name ("… (rescued).jellyqda") inside it instead of `<folder>.jellyqda`
    next to it.
  * **The app says where the rescued project is** (ST-22): the note with
    the new path was lost because the page reloads right after the rescue.
    It is now shown after the reload and stays until it is closed.
  * `GLASSBOX.md` is left out of the package (`.Rbuildignore`), like
    `SECURITY.md`: `R CMD check` noted it as a non-standard top-level file.

## Audit 17 December 2026 (0.11.0.9008)

  * **Project file replaced while open** (audit F-6): a cloud sync often
    puts a newer version in place by renaming it over the project file.
    The path still existed, so jellyqda noticed nothing, then stopped with
    "attempt to write a readonly database", and after closing the work of
    the session was gone. jellyqda now also notices that the path holds
    another file (device and inode, checked at most every half second; `fs`
    is a new import, it came with bslib already): the same clear message
    and the **Rescue project** dialog as for a deleted file. The file that
    replaced it is left as it is. Texts say "can still read the whole open
    project" instead of "complete in memory", which was not exact.
  * `R/jellyqda-package.R` starts with `# jellyqda :: jellyqda-package.R --`
    like every other R file (audit E-4).

## Stress test and audit 15 to 16 December 2026 (0.11.0.9007)

  * **Saving query hits as a new code is one undo step** (ST-19): "Save
    hits as code" created the code and the codings as two steps, so one
    Ctrl+Z left an empty code behind. Now one Ctrl+Z removes both, as the
    message in the app and the NEWS of 0.9.x promised.
  * **Project file deleted or moved while open** (ST-20): jellyqda went on
    reading and then stopped with the SQLite message "attempt to write a
    readonly database"; after closing, the project was gone. Now it says
    what happened, the app shows a dialog with **Rescue project**, and the
    new function `qda_rescue()` writes the open project (with audit trail
    and undo history) into a new file and continues there. Also usable as
    "save as".
  * **A real value "(ohne)" is no longer counted as "no value"** (ST-18):
    in the case comparison, documents or cases whose variable really had
    the value `(ohne)` were added to the column of documents or cases
    without a value; in English a real value "(none)" could not be told
    apart from it. Now "no value" is kept apart: its column is `(ohne)`, or
    `(ohne) 1` next to a real value `(ohne)`, and the app, report and
    export then call it "(kein Wert)" / "(no value)". Column headings show
    the value itself, also when the column name had to change (A-10).
    `qda_case_matrix()` has a new attribute `"values"` (the value behind
    each column, `NA` for no value).
  * **Wiki** (audit C-4 to C-7): the code system allows deeper levels than
    three (shown like the third); a blank line also ends a speaker turn,
    and the time-stamp rule needs two time stamps and the standard
    pattern; coding a passage again with a typed comment is described; the
    German page names the report as a place of the coding comment.
  * The header of `R/app_server.R` lists all 15 server parts (audit B-10).

## Audit 11 to 15 December 2026 (0.11.0.9006)

  * **Case comparison and code matrix keep their label columns** (A-10):
    a document, case or variable value called `code`, `path` or `depth`
    overwrote the label column of the same name in `qda_case_matrix()` and
    `qda_matrix()` -- and with it the table in the app, the report and the
    export. Such a column is now called `code 1` (and so on).
    `qda_case_matrix()` has two new attributes: `"groups"` (the names of the
    value columns) and `"no_value"` (the column of documents or cases
    without a value).
  * **"(ohne)" in English** (F-5): the column for documents or cases without
    a value reads "(none)" in the English app, report and export.
    `qda_case_matrix()` itself still names it `(ohne)`. The case comparison
    in the export showed "Dok." in English as well; now "docs".
  * **A memo typed in the app no longer vanishes** (F-3, app side of A-9):
    coding a passage that already has the code stores nothing, so a memo
    typed in the coding bar was lost with it. Now the existing coding opens
    with the memo in its comment field (after an existing comment), and
    one click on "Save" keeps it.
  * **"Code-System" throughout the German interface** (F-4): the panel,
    tooltips, report and dialogs wrote "Code System" and "Codesystem".
    The German wiki and README follow.
  * **Mayring cited in the wiki** (B-9): the summary after Mayring now
    names its source (Mayring 2014, open access via SSOAR), as DESCRIPTION
    already did.
  * **QualCoder round trip described exactly** (C-3): the ethics page and
    the wiki said every change was tested automatically with QualCoder.
    The round trip runs in the tests of jellyqda-converter (when the
    converter changes, or by hand); the pages now say so.

## Stress test 13 December 2026 (0.11.0.9005)

0.11.0.9005 brings the fixes of this section and of the two below
(stress test and audit of 11 December 2026).

  * **More argument checks** (ST-15): `qda_code_add(description = )` and
    `qda_code_guide()` (`definition`, `anchor`, `rule`) stopped with SQLite
    errors on `NA` or several values, or stored `NA` silently; several
    names in `qda_code_add()` gave the misleading message "must not be
    empty". Now each gives a clear message.
  * **Setting the same value again is no undo step any more** (ST-16):
    `qda_source_set_var()`, `qda_case_set_var()`, `qda_summary_set()`
    (in the app: "Save summary" without a change) and `qda_code_guide()`.
    Before, Ctrl+Z then seemed to do nothing. In the app, saving an
    unchanged summary, guideline or case variable no longer shows a
    "saved"/"Undo" message whose Undo link would have undone an older
    action.
  * **No empty undo steps from any setter** (ST-17): the check now sits
    centrally in the undo history, so an action whose before and after
    snapshots are equal is not recorded at all. This closes the remaining
    cases, among them `qda_coding_set_memo()`, `qda_coding_set_summary()`,
    `qda_code_set_color()`, `qda_code_rename()` with the same name and
    `qda_segments_set()` with the same rule (same segments are no longer
    rewritten). In the app, choosing the same colour or applying the same
    segment rule no longer shows a message with an Undo link.

## Stress test 11 December 2026

  * **Functions that create things check their arguments too** (ST-14;
    ST-7 had covered the functions that change things). `NA`, empty or
    several values in `qda_memo_add()` (`text_`, `title`), `qda_code(memo
    = )`, `qda_autocode()` (`pattern`, `memo`, `ignore_case`,
    `whole_word`) and `qda_segment_split(at = )` stopped with internal R or
    SQLite errors, or leaked a warning; `qda_autocode(NA, ...)` even
    returned no matches without a word. Now each gives a clear message.

## Fixes from the audit of 11 December 2026

  * **Merging codes could lose memos in older projects** (A-7). In a
    project from before 0.11.0.9003 one code can have two codings of the
    same passage. If the other code also had this passage,
    `qda_code_merge()` kept only the memo, paraphrase and generalisation of
    the last of these duplicates; the others were lost (Ctrl+Z brought them
    back). Now all are appended. Texts that are already there are not
    repeated.
  * **`qda_code(memo = )` on a passage that already has the code** dropped
    the memo silently ("nothing added") (A-9). The existing coding still
    stays as it is, but the message now says that the memo was not saved
    and how to add it (`qda_coding_set_memo()`).
  * The audit trail entry of an intercoder check wrote "Kappa = 0.21" also
    in German; now "0,21" as in the app and the report (A-8).

## Stress test 5 December 2026 (0.11.0.9004)

A robustness stress test (thousands of random action sequences with
integrity checks after every step, undo/redo round trips, hostile input
files, several processes and hard kills on one project file) found thirteen
problems. None of them lost data; all are fixed and each has a regression
test (`tests/testthat/test-stresstest-regressions.R`). What held: undo and
redo restore exactly, also across restarts and automatic restore points;
two processes writing to one project at the same time and `kill -9` in the
middle of coding, deleting, merging, importing or a backup leave an intact
file; the blind copy for the intercoder check contains nothing of the first
coder, not even in the raw bytes of the file; report and graphics escape
hostile code names and document texts.

  * **Merging codes counted passages twice** (ST-2). If both codes had
    coded exactly the same passage, `qda_code_merge()` (and "Merge" in the
    code tree) kept both codings, so the passage counted twice in the code
    tree, code matrix, statistics and report. Now the two become one coding;
    memo, paraphrase and generalisation of the disappearing code are
    appended. Undo restores both. Recoding a coding to a code that already
    has this passage (`qda_coding_recode()`, "Re-code" in the app) is
    refused with a message instead. Projects merged before keep their
    duplicates; `qda_codings()` shows them (same `source_id`, `code_id`,
    `start`, `end`), and `qda_coding_delete()` removes one.
  * **A second top-level code with the same name** gave the SQLite message
    "UNIQUE constraint failed" instead of "A code '…' already exists under
    this parent" (ST-1): the check compared with `NULL`, which in SQL is
    never equal. Moving a code (also by drag & drop in the code tree) next
    to a code with the same name gave the same SQLite message and now says
    so in plain words (ST-9).
  * **Empty documents**: an empty file, or one with only spaces or blank
    lines, was imported, but listing its segments (`qda_source_segments()`)
    then failed with "invalid substring arguments" (ST-3). It now has zero
    segments.
  * **`qda_code_add(color = )`** is checked like `qda_code_set_color()`
    (`"#RRGGBB"`); before, any text was stored as colour (ST-4).
  * **A damaged or fake `.docx`** is imported with a clear warning, like a
    damaged PDF, instead of failing with an internal zip or XML error (ST-5).
  * **Actions that change nothing are no undo steps** (ST-6): deleting a
    variable that does not exist (documents and cases), resetting segments
    that are automatic anyway, moving a code to its current parent,
    renaming a code to its own name, saving a memo unchanged. Before, such
    a step was undone "without effect". The app shows the "Ctrl+Z" hint
    after saving a memo only if something changed.
  * **Wrong arguments give clear messages** (ST-7): `NA`, empty or several
    values where one is expected (for example `qda_coding_set_memo(1, NA)`,
    `qda_code(1, "A", segment = character(0))`, `qda_kwic(c("a", "b"))`)
    stopped with internal R or SQLite errors; now with "`memo` must be a
    single value …". The checks sit in the functions that look up
    documents, codes, codings and cases, so they apply everywhere.
  * **No stray warnings** (ST-8): `qda_memo_delete("text")` warned "NAs
    introduced by coercion", and `qda_open()` on a file that is not a
    project warned "Couldn't set synchronous mode" before its error; now
    one clear message each.
  * **App: the id `doc` was used twice** (ST-10, found by the new browser
    part of the stress test): the area of the document view and the
    document text inside it both had `id="doc"`. That is invalid HTML and
    can confuse screen readers. The area is now called `doc_view`; the
    document text keeps `id="doc"`, so selection, scrolling and colours work
    as before.
  * **App crashed after Ctrl+Z or a delete** when a selection still pointed
    at what was gone (ST-11): saving a summary whose code or document no
    longer existed, saving a new code memo after its code was undone, or
    saving or deleting a memo that was undone in the meantime. The
    connection was lost, together with any unsaved input. Now the app
    forgets such selections after every action (open document, selected
    code, summary cell, memo being written or edited, case), and these
    save buttons answer with a message instead.
  * **Empty variable values** (a variable set without a value, or only
    spaces) broke the case comparison in the code matrix ("Can't subset
    columns … empty string"), and `qda_case_matrix()` returned a column
    named `""` (ST-12). Empty values now count as "no value" and go to the
    column `(ohne)`, as documents without the variable do;
    `qda_cases_from_variable()` already skipped them and now skips values
    with only spaces too.
  * **Dragging selected text** in the document gave a JavaScript error in
    the browser console ("e.target.closest is not a function") (ST-13).

## Release 4 December 2026 (0.11.0)

  * **0.11.0 is released** on GitHub and Zenodo with its own version DOI,
    doi:10.5281/zenodo.24848329; the concept DOI 10.5281/zenodo.24657122
    now resolves to it. CRAN has not decided yet: until it does, the CRAN
    version is the one under review, and if CRAN asks for changes they go
    into 0.11.1, so that 0.11.0 stays exactly the archived version.
  * **The release is the submitted package.** The tag `v0.11.0` is on the
    branch `release/0.11.0`, made from the commit submitted to CRAN; only
    CITATION.cff differs (version, date, ORCID). Development versions on
    `main` (0.11.0.9000 and later) are not tagged.
  * **CITATION.cff** on `main` cites 0.11.0 and lists its version DOI next
    to the concept DOI and the DOI of 0.10.0.
  * A first attempt at the release was tagged on `main` (0.11.0.9003)
    instead of the submitted commit; its Zenodo record
    (10.5281/zenodo.24845786) was deleted the same evening and only a
    tombstone page remains. Please cite 10.5281/zenodo.24848329 or the
    concept DOI.
  * **Known problem in 0.11.0:** code matrix, summary grid and "All
    Codings" stay empty when opened (they start collapsed, and opening a
    panel did not tell Shiny). Work-around: open the panel, then reload the
    page (browser reload, in RStudio the refresh button of the viewer); the
    layout is kept and the panel is filled. Fixed in the development
    version (0.11.0.9003, see the patch day below) and in 0.11.1.

## Patch day 4 December 2026 (0.11.0.9003)

  * **Every action of the app checked** (audit B4): the new
    `dev/ui-map/ui_actions.py` lists every action of the app with its R
    function, whether it changes the project and whether it can be undone.
    Result: 102 actions, 43 change the project, 40 of them can be undone;
    the other 3 are explained (save, undo/redo, merge with backup first).
    Every one has a `qda_*()` function. The code-map workflow now runs the
    check, so a new action without undo is noticed. The wiki ("Importing
    documents", EN/DE) now also says what **Switch off** does in the
    pseudonymisation dialog.
  * **"Segment" means one thing** (audit B1). A segment is a unit of a
    document (paragraph, speaker turn); a passage with a code is a coding.
    The code tree tooltip said "click: show segments" and the help listed
    "Summaries" for undo; now "show coded passages" and "summaries". The
    help of `qda_segments()` says what it returns: despite its name the
    codings of a code (the name stays for compatibility; the segments of a
    document are `qda_source_segments()`). The wiki pages "Segments" and
    "R functions" (EN/DE) explain the two words.
  * **App: code matrix, summary grid and "All Codings" stayed empty when
    opened.** In 0.11.0 these panels start collapsed. Shiny does not
    compute an output while it is hidden and learns that it is visible
    again only from a "shown" event; collapsing and opening a panel only
    changed a CSS class, so an opened panel stayed empty (until the window
    was reloaded with the panel open). Opening and closing a panel now
    tells Shiny (`js/08-display.js`). Also in the demo, once it is rebuilt.
  * **Code matrix and summary grid say what they count** (audit F-1). The
    code tree shows a code's own codings and, with Σ, those with its
    subcodes; the code matrix showed only the sum for codes with subcodes,
    the summary grid only the own codings, and `qda_matrix()` counted like
    the grid although it is named like the matrix. Now:
    - the **summary grid** shows first of all whether a summary is written
      (✎, the start of the text on hover); the number of the code's own
      codings stays small and grey, with a note "direct codings (without
      subcodes)". Its header says what it is for: one thematic summary per
      code and document (Kuckartz);
    - the **code matrix** shows, on hover over a cell of a code with
      subcodes, both numbers: "own 2 · with subcodes 7", as the code tree,
      and a note below the table;
    - **`qda_matrix(subcodes = TRUE)`** gives exactly the numbers of the
      app's code matrix; the default (`FALSE`) stays as it was. The help of
      `qda_matrix()`, `qda_stats()` and `qda_summary_set()` names the rule;
    - the **Mayring** fields and tab say "per coding" and point to the
      summary grid for the summary per code and document.
  * **One spelling, German words for actions** (German interface): the
    panel header "Summary Grid" was fixed English text and is now
    translated ("Summary-Grid" / "Summary grid"); "All Codings" →
    "Alle Codings", "Retrieved Segments: …" → "Codierte Stellen: …"
    ("Coded passages: …" in English), "Summary speichern" →
    "Zusammenfassung speichern", and the summary grid detail counts "coded
    passages", not "segments". Wiki (Evaluation & export, Analysis, User
    interface, Team work), READMEs and the website follow.
  * **New: screenshots by script.** `dev/screenshots/shoot.js` (Playwright)
    builds a fictional demo project (`dev/screenshots/project.R`), starts
    the app and takes screenshots 01, 02, 13, 15, 16 and 45 in English and
    German; these are new in `docs/screenshots/`. See
    `dev/screenshots/README.md`.
  * **Survey import: tested with exports of five tools.** Fictional
    exports of one survey ("Studium und Stress") from SoSci Survey,
    LimeSurvey, Qualtrics, Google Forms and Excel, as CSV, TSV, `.xlsx` and
    `.xls` (`tests/testthat/fixtures/surveys/`, written by
    `data-raw/make_survey_fixtures.R`), showed six problems, now fixed:
    a Qualtrics export got two extra "respondents" from its header rows and
    "Q1" as the question (now the question texts are the column names); a
    semicolon CSV from Excel with commas in the questions was split at the
    commas (the separator is now the one that occurs equally often in every
    line); `-9`, `-99`, `N/A`, `k. A.` and other "no answer" values became
    answers (now they count as empty; new argument `missing` in
    `qda_survey_columns()` and `qda_import_survey()`); an optional comment
    field answered by only a few people, and the "Other" text field of
    LimeSurvey, were offered as variables instead of open questions; the
    Google Forms time stamp was offered as an open question; two columns
    with the same name could not be chosen apart (now "question (2)").
    The app asks for the sheet of an Excel file with several sheets; `.ods`
    and `.sav` get a hint how to save them as CSV or `.xlsx`. New examples
    `survey_demo_de.csv` and `survey_demo.xlsx` in `inst/extdata`; the wiki
    ("Importing documents") has a table of what is recognised.
  * **Version 0.11.0 everywhere after the release:** the citation in the
    README (EN/DE) and on the website (and its JSON-LD) said 0.10.0, the
    0.11.0 entry in NEWS still "not yet released". CONTRIBUTING.md
    "Releasing" now lists these places.
  * **App: the page fits the window again.** Collapsing or moving a panel
    saved the width of all columns, the middle one included, in pixels. At
    the next start the page kept that width: in a narrower window it was cut
    off on the right (e.g. the memo panel), in a wider one a gap stayed
    (seen in the demo). Now only the widths of the two side columns are
    remembered (and only once you drag a handle); the middle column takes
    the rest and follows the window, also when it is resized, and the side
    columns shrink for the moment in a narrow window. Layouts saved by older
    versions are corrected when the app starts.
  * **The same code on the same passage only once.** `qda_code()` (and so
    coding in the app) stored a code again if the passage already had it
    with exactly the same start and end; the passage then counted twice in
    `n_codings`, the statistics and the report. Now nothing is added: the
    app says "This passage already has the code", `qda_code()` gives a
    message and returns the existing coding (attribute `existing = TRUE`).
    Query, auto-coding, intercoder adoption and merging already skipped
    such duplicates. Duplicates in existing projects stay; they are marked
    with a dashed outline in the text.
  * **Intercoder report for older comparisons.** Comparisons recorded
    before 0.11.0.9001 kept kappa, alpha and agreement with three decimals,
    so their report could still differ from the app (13 / 2 / 0 / 2: app
    0.60 "moderate", report 0.61 "substantial"). The report now computes
    all values from the counts of each code, which the audit trail has
    always kept, so old comparisons are shown correctly as well; running
    them again is no longer necessary.
  * **Krippendorff's limits cited from the right source.** The wiki page
    "Intercoder agreement" (EN/DE) attributed alpha >= .800 / .667 to
    Krippendorff (2004), but its reference list only had the 2004 article in
    *Human Communication Research*; the limits are in the book *Content
    analysis* (2nd ed., 2004, p. 241). As in the jellyqda assistant, the book
    is now Krippendorff (2004a) and cited with p. 241 for the limits, the
    article is Krippendorff (2004b). `?qda_intercoder` and the intercoder
    report give p. 241 and name Hayes & Krippendorff (2007) for how alpha is
    computed.
  * **DESCRIPTION** cites Landis and Koch (1977) <doi:10.2307/2529310> and
    Krippendorff (2004, ISBN) for the ratings of kappa and alpha, as the
    documentation already did.
  * **Code map** (`dev/depmap/build_depmap.py`): the opening sentence no
    longer fails if fewer than two files are called by others, and `--check`
    now reports a function defined at the top level of two files in `R/`
    (R keeps only one of them; the map used to count it silently for the
    alphabetically first file).
  * Readability: long lines in `analysis.R` and in the case functions split
    up (no change in behaviour). `man/jellyqda.Rd` regenerated (it lacked the
    ORCID from DESCRIPTION); a misplaced `@noRd` in `render.R` that hid part
    of an internal comment from roxygen removed.
  * **Privacy policy (EN/DE):** drift & play no longer loads webR and
    sql.js from jsDelivr / cdnjs, so the "exception" section now says that
    no page of the family loads anything from other servers.
  * README (EN/DE): r-universe builds the development version anew after
    every change on `main`; that takes about a quarter of an hour.
  * **Releasing:** CONTRIBUTING.md has the steps (CITATION.cff, tag
    `vX.Y.Z`, GitHub release, Zenodo DOI); the comment at the top of
    CITATION.cff no longer says to keep it in sync with DESCRIPTION, which
    contradicted the note below it.
  * **Security policy and pull request form.** `SECURITY.md` says how to
    report a vulnerability privately (GitHub "Report a vulnerability" or
    e-mail), what counts and which versions get fixes; the issue chooser
    links to it. `.github/PULL_REQUEST_TEMPLATE.md` gives pull requests a
    short bilingual form with the checklist from CONTRIBUTING.md.
  * **R-CMD-check skips changes outside the package:** a push or pull
    request that only touches the website, the wiki, `dev/` or other files
    left out by `.Rbuildignore` no longer starts the check on all platforms.
    Instead it now also runs every Monday (new versions of the dependencies
    are noticed even in weeks without package changes) and can be started
    by hand (*Run workflow*), e.g. before a CRAN submission.
  * **Website: a 404 page.** Wrong addresses no longer end on GitHub's
    page but on "Lost at sea": the jellyqda jellyfish says something about
    the project (sayings in `website/data/lost.yaml`, EN/DE), five jellyfish
    of the family (jellyqda, demo, assistant, converter, drift & play) swim
    around the mouse pointer and lead to their tools, and the buttons go
    back to the start page (EN/DE) and the wiki. The page carries its style
    and script inside, so it works at any depth; with reduced motion the
    jellyfish stay still.
  * **Website on Hugo, step 4: the wiki.** The wiki stays in `docs/wiki/`
    (EN) and `docs/wiki/de/` (DE), unchanged and readable on GitHub; Hugo
    now reads it directly and builds the pages at the same addresses
    (`/wiki/Coding.html`, `/wiki/de/Kodieren.html`), with the same heading
    anchors. Page text and sidebar are pixel-identical (light and dark,
    4 widths; code blocks differ only in anti-aliasing, pandoc no longer
    wraps every word in a span). The wiki now has the common header
    (diving jellyfish, "Join the bloom", a language button that leads to
    the same page in the other language) with its own small menu
    (Wiki · R functions · GitHub), and the common footer below its own
    line. `dev/wiki/` (pandoc script, Lua filter, template) is gone; the
    screenshots reach `/img/` through Hugo as well. Pull requests that
    change `docs/wiki/` are now checked by `website check`.
  * **Website on Hugo, step 3: the start page.** The start page (EN/DE) is
    built by Hugo from data: all its texts are in
    `website/data/home/{en,de}.yaml` (hero, facts, the 18 gallery cards,
    script, tools, install guide, about), the install commands once in
    `website/data/install.yaml` for both languages; gallery and install
    styles are SCSS. The page body is pixel-identical (light and dark,
    4 widths), the gallery, install tabs, copy buttons and video pop-up
    behave as before. Visible changes: the start page now has the common
    menu with 8 items and the common footer ("Code maps"), and the "new"
    badge in the gallery buttons has the same spacing everywhere. The
    announcement box above the hero is now built by Hugo
    (`website/announcements/` stays the place to write it);
    `dev/announce/build_announcement.py` is gone.
  * **Website on Hugo, step 2: ethics and "Join the bloom".** Both pages
    (EN/DE) are now Markdown with building blocks (`website/content/`,
    listed in `website/README.md`), their styles SCSS; text, look and the
    share/badge script are unchanged (page body pixel-identical, light and
    dark, 4 widths). Both now have the common menu with "Code maps". The
    code map takes its menu and footer from the built code maps overview
    instead of copying them out of the ethics page.
  * **Website on Hugo, step 1: legal notice and code maps.** The legal
    notice & privacy policy (EN/DE) is now Markdown (`website/content/`),
    built by Hugo with Dart Sass; the styles are SCSS in
    `website/assets/scss/` and still build `/assets/style.css` for every
    page. Its text and look are unchanged (screenshots of the page body
    pixel-identical). New: the main menu and the footer come from one place
    (`hugo.toml`, `data/footer.yaml`) with 8 items, "Code maps" leading to a
    new overview of all maps (`/maps/`, `/de/karten/`; the code map keeps
    its address). The legal notice now has the privacy note in its footer,
    like every other page. With 8 items the menu moves behind the menu
    button below 1080 px instead of 900 px. Hugo and Dart Sass are pinned
    and checked by SHA-256 (`dev/website/setup_hugo.sh`); pull requests that
    touch `website/` get a quick check of menu, footer and "nothing from
    other servers" (`website-check.yml`, `dev/website/check_site.py`). The
    other pages follow step by step (`website/README.md`).
  * **Website: menu on phones and tablets.** Below 900 px the header menu
    was hidden without a replacement, so small screens had no navigation
    except the footer. A menu button now opens the same menu below the
    header (all pages, the code map and the wiki; closes on a link, Escape,
    a click outside). On phones (<= 520 px) the GitHub button leaves the
    header to make room; GitHub stays linked in the footer. Desktop
    unchanged (screenshots pixel-identical).

## Fixes from the audit of 3 December 2026 (0.11.0.9002)

  * **`qda_matrix()` no longer stops when two subcodes share a label.** Two
    codes called "Positive" under different parents (allowed by the codebook)
    made it fail with "factor level is duplicated", because it counted codings
    by label. It now counts by code. **Change:** the column `code` holds the
    code path (e.g. "Career path / SME"), as in `qda_cooccurrence()`, instead
    of the label; for top-level codes both are the same.
  * **`qda_stats()`: coded characters per code count overlaps once.**
    `per_code$chars` added up the lengths of all codings, so two overlapping
    codings of the same code counted the shared characters twice (two codings
    10-29 and 20-39 gave 40 instead of 30). Now it is the union of the code's
    codings per document, like `per_source$coded_chars`.
  * **Code names: no " / ", not empty.** `qda_code_add()`, `qda_code_rename()`
    and the app refuse labels that contain " / " (it separates the levels of a
    code path: a top-level code "Career path / SME" had the same path as the
    subcode SME) or consist only of spaces. Existing codes are not touched;
    "Yes/No" without spaces stays allowed.
  * **`qda_query_to_code()`** creates no code when the query has no hits, and
    a path such as "Career path / New" now creates the subcode "New" below
    "Career path" instead of a top-level code with " / " in its name. As
    documented, the codings are one undo step and a newly created code a
    second one (a source comment said "one undo step"; corrected).
  * **Intercoder: exact rounding for the overall row.** The shown values
    (app, audit trail, report) are now rounded exactly from the 2x2 counts.
    The previous tolerance was only safe for up to about 22,000 units, and the
    overall row pools units x codes. A wrong digit needed a value within
    1e-9 of a "...5", so this was rare, but it is now ruled out (for up to
    about 6.7 million pooled units, kappa and alpha alike). The mean kappa has no counts and keeps
    the tolerance. The kappa bars in the app take their width from the shown
    value.
  * README (EN/DE): RStudio link points to docs.posit.co/ide/user/download.html,
    as on the website and in the wiki.
  * **Version status made clear everywhere.** CITATION.cff ("Cite this
    repository"), the README citation, the website and the ethics page named
    0.11.0, which is under review at CRAN and not released yet, while the
    DOI led to 0.10.0. They now cite the latest release, 0.10.0, and README,
    website and NEWS say which version is which: 0.10.0 released, 0.11.0 at
    CRAN, 0.11.0.9002 on main and r-universe.
  * Wiki "Intercoder agreement" (EN/DE): reference list with DOIs (Cohen,
    Brennan & Prediger, Hayes & Krippendorff, Krippendorff, Landis & Koch),
    as in DESCRIPTION.
  * Website announcement: date of the development version corrected
    (3 December 2026, not 5 December).

## Intercoder agreement: rounding (0.11.0.9001)

The formulas were and are correct (checked against a general implementation
on 20,000 random tables and against Krippendorff's published example). The
fixes concern rounding: what is shown, how it is rated and coloured.

  * **Rating and colour use the shown value.** The verbal rating after
    Landis & Koch (1977) and the colour now use the value rounded to two
    decimals, exactly as it is shown. Landis & Koch define their bands on
    two-decimal values (0.00-0.20, 0.21-0.40 ...), and a reader checks the
    printed number against them. Before, a kappa of exactly 0.205 (37 / 25 /
    17 / 27 = 1148/5600) was shown as "0.20" but rated "fair", and a value
    of exactly 0.805 was shown as "0.81" but rated "substantial".
  * **The same numbers on every computer.** jellyqda now rounds itself,
    half away from zero as one rounds by hand (0.205 -> 0.21, 0.125 ->
    0.13), instead of leaving it to the C library of the operating system.
    The libraries disagree on values ending in 5: Windows printed 0.805,
    0.405 and 0.665 as 0.80, 0.40 and 0.66, Linux as 0.81, 0.41 and 0.67,
    so the same analysis could show different values (and ratings) on
    Windows and on Linux. Found by the new tests on the Windows CI.
  * **Report and app show the same numbers.** The audit trail stored kappa
    with three decimals and the HTML report rounded that again to two. This
    double rounding changed the number in about 5 % of all tables (8 / 1 /
    0 / 1: app 0.62, report 0.61) and the rating in about 0.2 % (13 / 2 / 0 /
    2: app "moderate", report "substantial"). The audit trail now keeps the
    values as shown (two decimals; agreement with one decimal in percent).
    Reports from comparisons recorded before this version still use the old
    three-decimal values; run the comparison again for a corrected report.
  * **Krippendorff's alpha gets its own colours.** The alpha card used the
    kappa colours (green from 0.61) although it says "reliable from 0.80".
    Now it follows Krippendorff (2004): green from 0.80 (reliable), amber
    from 0.67 (tentative conclusions only), red below. 0.67 rather than .667
    because .667 is shown as "0.67" and the colour must belong to the shown
    number; a true alpha of .665 to .667 counts as tentative, a difference
    below the two decimals shown.
  * **No more "-0.00".** A kappa just below zero is shown and rated as 0.00
    ("slight") instead of "-0.00" ("poor").
  * New tests for all boundaries, the real example tables above, app =
    report, and rounding against exact integer arithmetic.

## Installation of the app

  * **The app works right after `install.packages("jellyqda")`.** shiny,
    bslib and fontawesome (the app) and readxl and writexl (Excel import and
    export) are now regular dependencies (Imports) instead of suggested
    packages, so they are installed together with jellyqda. Before,
    `qda_app()` stopped with "needs the package 'shiny'" after a plain
    `install.packages()`.

## Installation

  * **Linux: complete list of system libraries.** Website, README, wiki and
    the installation script now name everything R needs to build jellyqda and
    the app packages from source (before, the fonts/images libraries for
    officer -> ragg and cmake/libuv for shiny -> bslib -> sass -> fs were
    missing, so a fresh Linux installation failed). Checked on Ubuntu 24.04.
  * **Linux: ready-made packages.** On Ubuntu, Debian and relatives (Pop!_OS,
    Mint …) `install_jellyqda.R` installs the CRAN packages as binaries from
    the Posit Public Package Manager: nothing is compiled, far fewer system
    libraries are needed. `options(jellyqda.install.binaries = FALSE)` builds
    from source as before. The script restores the repository settings at
    the end and, on Linux, always shows the system-library hint if a package
    fails.
  * The one-line `install.packages()` command on the website and in the
    README uses `dependencies = TRUE`, so the app packages (shiny & co) come
    along.

# jellyqda 0.11.0

Released on 4 December 2026 on GitHub and Zenodo
(doi:10.5281/zenodo.24848329). Submitted to CRAN on 30 November 2026, under
review; once accepted, this is the first release on CRAN.

## REFI-QDA

  * **Exports are checked against the official REFI-QDA Project schema**
    (QDA-XML 1.0) in every test run: the schema from qdasoftware.org (MIT
    licence) now ships with the tests, before the test was skipped unless a
    copy was set with `JELLYQDA_REFI_XSD`. An empty project is checked, too.
  * The export button follows REFI's naming convention:
    **REFI-QDA Project (.qdpx)** / **REFI-QDA-Projekt (.qdpx)**.
  * The wiki ("Evaluation & export") states which parts of the REFI-QDA
    Standard jellyqda supports: export of REFI-QDA Projects; import of
    projects and codebooks with the jellyqda Converter.

## Community, citation and participation

  * **Cite jellyqda with a DOI:** every release is archived on Zenodo
    (concept DOI 10.5281/zenodo.24657122, always the latest version).
    `CITATION.cff` for GitHub's "Cite this repository"; `citation("jellyqda")`
    now shows the full author name and the DOI.
  * **Code of conduct** (Contributor Covenant 2.1) and **issue forms** in
    English and German: report a bug, wish for a feature, share an idea,
    translation. `CONTRIBUTING.md` explains ways to help without code and
    how translations work.
  * **Join the bloom / Tauch mit ein:** a page on the website with five ways
    to help, each with a jellyfish badge as a thank-you; questions and ideas
    go to GitHub Discussions.
  * **Test files for the converter:** people with MAXQDA, ATLAS.ti or NVivo
    can code a fictional test kit and donate the export (CC0), so the
    converter gets tested with real files.

## Look and feel

  * **Dark mode button = a diving jellyfish.** The moon in the toolbar is
    now the little jellyfish from *jellyqda drift & play*: in dark mode it
    turns over and dives into deep blue water, in light mode it surfaces
    again. Pure CSS animation, calm when the system asks for reduced motion;
    the tooltip says what a click will do. Same button on the website.
  * **Assistant and converter in the toolbar.** Two new buttons (compass,
    arrows) open the jellyqda assistant and the converter on the project
    website in a new browser tab, in the language of the interface. They are
    plain links: the app itself still makes no network connection.

  * **New default layout:** documents and code system on the left, the
    document browser in the middle with *All Codings*, summary grid and code
    matrix collapsed below it, memos on the right. *All Codings* opens by
    itself when you click a code. A layout you arranged yourself is kept;
    **Export → Reset layout** switches to the new default.
  * **Click a panel header to collapse or expand it** (before: only the
    small arrow). Buttons in the header keep their function, dragging the
    header still moves the panel. The arrow is now a real button (Tab,
    Enter / Space) and points right when the panel is collapsed.
  * **Adjustable panel heights:** a handle between two open panels of a
    column changes their heights, like the handles between the columns do
    for the width (arrow keys work too, double click = equal heights).
    Heights are saved with the layout.

## Bug fixes

  * **Byte order marks and UTF-16.** A UTF-8 byte order mark at the start
    of a `.txt` / `.md` file was kept as the first character of the frozen
    text, so every REFI-QDA export of that document was off by one character
    in other programs. UTF-16 files with a byte order mark could not be
    imported. Both are fixed; `qda_export_qdpx()` also leaves out the mark
    for documents frozen by older versions and shifts the positions
    accordingly. Found by the round-trip test of jellyqda-converter.

## REFI-QDA export

  * **Memos for QualCoder.** `qda_export_qdpx()` writes document, code and
    project memos also at the end of the description of the document, code
    or project. QualCoder only reads memos there and used to lose them; the
    standard REFI-QDA notes stay as they were.
    jellyqda-converter recognises the copies. The app says so after the
    export, the wiki explains it.
  * Fix: a case with whole documents only got a `<SelectionRef>` to a
    selection that does not exist (and a case with passages only a
    `<SourceRef>` to nothing). Other programs may reject such references.
    A test now checks that every reference of the export points to
    something.

## Website and documentation

  * **Privacy note** on the landing page (footer, linked under Help): no
    cookies, no tracking, nothing loaded from other servers; GitHub Pages logs
    visitors' IP addresses for security.

  * **New live demo in the browser**
    (https://thedivingshellyfish.github.io/jellyqda-demo/): the real app with
    a fictional sample project, running completely in the browser with
    Shinylive / webR, no server. It replaces the demo on shinyapps.io; its
    source is the separate repository jellyqda-demo.

  * **Install from r-universe**: jellyqda is built automatically on
    https://thedivingshellyfish.r-universe.dev, with ready-made packages for
    Windows and macOS: `install.packages("jellyqda", repos =
    c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))`.
    README and website name it next to the installation script.

  * **How jellyqda came about** (README EN + DE, landing page): motivation,
    the AI assistance (Claude, Mistral Vibe) and how it is traceable in the
    commits – honestly, including what is not marked yet –, and a thank-you.
    CONTRIBUTING: every AI-assisted commit names the tool from now on.
  * **Licence shown on GitHub:** `LICENSE` now holds the full MIT text
    (GitHub showed no licence because of the two-line CRAN stub). The stub
    moved to `dev/cran/LICENSE`; `dev/cran-build.sh` builds the CRAN tarball
    with it. README licence badge.

  * **The jellyqda family.** Assistant, Converter and drift & play each have
    their own jellyfish logo in their own colours; the landing page shows
    them next to the tools. App icons for the home screen (iOS / Android)
    and a browser bar in the page colour.

  * **Honest about what is tested.** The converter is described as a tool
    for projects from other QDA software (REFI-QDA), not only MAXQDA, and
    website, README, wiki and the export help say what is tested: exports
    from jellyqda and QualCoder, automatically; real files from MAXQDA,
    ATLAS.ti and NVivo not yet. The converter now also carries cases over.

  * New **install guide** on the landing page, step by step for Debian,
    Ubuntu, Pop!_OS, openSUSE, Fedora, Arch Linux, NixOS, macOS, Windows and
    FreeBSD, with copy buttons; it replaces the five workflow steps.
  * New section introducing **jellyqda drift & play**, the learning game for
    developers, jellyfish fans and game friends.
  * Slimmer README (one screenshot, a feature table with links to the wiki,
    only the latest release notes); fixed the links to converter and
    assistant.

# jellyqda 0.10.0

## New features

  * **Cases independent of documents.** A case -- a person, a team, an
    organisation -- can consist of several whole documents (one person
    interviewed twice) or of passages (the turns of one participant in a
    group interview). Cases have their own case variables. Button
    **Fälle … / Cases …** in the documents panel; `qda_case_add()`,
    `qda_case_assign()`, `qda_case_unassign()`, `qda_case_members()`,
    `qda_case_update()`, `qda_case_delete()`, `qda_cases()`, case variables
    with `qda_case_set_var()` / `qda_case_vars()` / `qda_case_del_var()`.
    Many at once: `qda_cases_from_speakers()` (group interview: one case per
    speaker) and `qda_cases_from_variable()` (one case per value of a
    document variable). Every step is undoable.
  * Cases everywhere: `qda_case_matrix(unit = "case")` and the code matrix
    (columns *Cases* and *Case variable: …*), `qda_query(case = )`, a
    section *Cases* in the report, `cases_<time>.csv` in `qda_export("all")`
    and cases in the REFI-QDA export (`Cases` with `SourceRef` /
    `SelectionRef` and variables).
  * **Merging projects** for team work: `qda_merge()` and **Export → Projekt
    zusammenführen … / Merge projects …** take codings, new codes, memos,
    document and case variables, summary grid cells, cases and -- if wanted
    -- missing documents from a team member's copy. Documents are matched by
    their text, codes by their path; nothing is added twice, and where both
    projects differ the open project keeps its value (counted as a
    conflict). A preview (`dry_run = TRUE`) shows what would happen; a
    backup is written before merging. The other file is only read.
  * **Pseudonymisation at import.** `qda_import(pseudonyms = )` and
    `qda_import_survey(pseudonyms = )` replace names in the text and in the
    document name before the text is frozen; `qda_pseudonyms()` reads a key
    list (CSV / Excel / "A = B" lines / named vector, longest names first,
    whole words), `qda_pseudonymise_preview()` counts the hits per name. In
    the app: **Pseudonymisieren … / Pseudonymise …** under the import button,
    with a preview. The key list is never stored, originals are not copied
    to `originals/`, and the audit trail only records the number of
    replacements.

## Other

  * New tables `cases` and `case_members`; older project files are upgraded
    when they are opened.
  * `qda_case_matrix()`: `by` may be `NULL` with `unit = "case"`; attribute
    `n_units` (the old `n_documents` is kept for documents).
  * Wiki: new pages *Cases* / *Fälle* and *Team work* / *Teamarbeit*, a
    section on pseudonymisation in *Importing documents*; screenshots 46–50.
  * Landing page: the card "Exchange with other software" shows the export
    menu (it showed the document portraits); the German page's
    "Assistenz kennenlernen" jumps to the assistant section.

# jellyqda 0.9.4

Preparation for CRAN; no new features.

  * DESCRIPTION: software names in single quotes ('RStudio', 'QDA', ...),
    references for the methods (Mayring; Cohen; Brennan and Prediger;
    Hayes and Krippendorff) with DOI / URN, survey import mentioned.
  * `qda_app()` reports its address with `message()` instead of `cat()`, so
    it can be silenced with `suppressMessages()`.
  * The English translation table is split into four topic files
    (`R/i18n_catalog_{app,analysis,report,features}.R`, joined in
    `R/i18n_lookup.R`) -- no file in `R/` has more than 500 lines now.
  * Every test file starts with a short comment on what it tests;
    `test-features2.R` is now `test-undo-variables-report.R`.
  * `cran-comments.md` updated (test environments, expected NOTE).
  * GitHub check workflow: R-devel on Linux added, and the Linux job now
    also builds the PDF manual (TinyTeX) -- both are part of CRAN's checks.

# jellyqda 0.9.3

## New features

  * **Code queries (AND / OR / NOT).** New tab **Abfrage / Query** in the
    analysis window and `qda_query()`: passages that contain all of some
    codes, at least one of others and none of a third group, in the same
    segment or document, optionally only in documents with certain variable
    values ("Workload AND Leadership, but NOT Family, only nurses"). Subcodes
    count with their code (can be switched off). Hits are listed with
    "Show", can be **saved as a code** (`qda_query_to_code()`, one undo step)
    and downloaded as CSV.
  * **Survey import.** Open answers from online surveys (SoSci Survey,
    LimeSurvey, Qualtrics, Google Forms ...) as CSV or Excel: button
    **Fragebogen importieren / Import a survey** in the documents panel,
    `qda_survey_columns()` and `qda_import_survey()`. One document per
    respondent, every open answer a segment, chosen columns as document
    variables, optionally pre-coded by question. The dialog suggests the
    column roles and shows a preview. Re-importing skips respondents already
    there. Excel needs the suggested package 'readxl'; CSV works without.
    Fictional example: `inst/extdata/survey_demo.csv`
    (`data-raw/make_survey_demo.R`).

## Other

  * The old German copies in the wiki folder (`docs/wiki/Analysieren.md`
    ...) are removed; the German wiki lives in `docs/wiki/de/`.

# jellyqda 0.9.2

  * **Wiki on the website:** the guide from `docs/wiki/` is built as HTML
    pages in the style of the website (sidebar, light/dark, English and
    German) at <https://thedivingshellyfish.github.io/jellyqda/wiki/>, with
    every push to `main` (`dev/wiki/build_wiki.sh`, pandoc). The wiki source
    stays in `docs/wiki/`; links between pages and screenshots are rewritten
    automatically.
  * **Website:** new section "New in 0.8 and 0.9" (intercoder, graphics,
    REFI-QDA export, report dialog) in English and German; version and links
    to the new web wiki updated; the site icon is loaded from the site itself.
  * **Browser-tab icon:** the app and the report show the jellyqda logo
    (embedded, works offline).
  * **CRAN:** a project lying directly in R's temporary folder (examples,
    tests) keeps its backups inside its folder, so nothing is left behind in
    the temporary folder ("detritus" note of `R CMD check`); the
    `qda_backup()` example no longer writes there either.

# jellyqda 0.9.1

## New features

  * **Report dialog.** The **Report** button opens a dialog with two
    choices and the expected time for this project: **overview** (code
    system, graphics, codebook, memos, coded passages, intercoder -- without
    the documents; a few seconds even with 150 interviews) or **complete**
    (with every document, A4). From 50 documents on the overview is
    preselected.
  * **Progress bar** while the report is built ("Document 87 of 150 ..."),
    in the dialog and for "Save report as HTML file" / "Export everything".
    The report opens in a tab the browser opened right away, so popup
    blockers do not interfere.
  * **If nothing moves for a minute** the dialog offers "keep waiting" or
    "back" (the result is then discarded).
  * **"Working ..."** at the bottom of the window whenever a step takes
    longer than 0.8 s.
  * `qda_export("report", report_documents = FALSE)` writes the overview.

## Performance

  * Report portraits are drawn compactly (no tooltips, neighbouring
    segments with the same codes merged): with 150 interviews the overview
    report shrinks from 8.5 to 4.2 MB, the portraits from 5.3 to 0.95 MB.

# jellyqda 0.9.0

## New features

  * **Graphics** (toolbar button **Grafiken / Graphics**, three tabs):
      * **Code co-occurrence** as a heatmap: which codes occur together, and
        how often (`qda_cooccurrence()`, `qda_plot_cooccurrence()`).
        "Together" means in the same segment (default), in the same
        document, or overlapping codings; every code or code families;
        count or Jaccard index. A click on a cell lists the passages
        (`qda_cooccurrence_passages()`).
      * **Code network**: codes as circles (size = frequency, colour = code
        family), lines for co-occurrence (width = how often); layout as a
        circle in code-tree order or by connections (`qda_plot_network()`).
      * **Document portraits**: one strip per document from start to end,
        every segment a block in the colours of its codes -- where in the
        interviews do the themes come up? (`qda_portrait()`,
        `qda_plot_portrait()`). A click jumps to the passage.
    All graphics are plain SVG made by R: no new dependencies, offline, in
    the RStudio Viewer, the app (light and dark mode) and the report; every
    mark has a tooltip; "Save as SVG" in the app or `file =` in R.
  * **Report:** new sections "Code co-occurrence" (heatmap + network) and
    "Document portraits".
  * **REFI-QDA export (.qdpx)** for MAXQDA, ATLAS.ti, NVivo, QualCoder and
    other programs: `qda_export_qdpx()`, `qda_export("qdpx")`, export menu in
    the app. Code system with colours and coding guideline, documents,
    codings with comments and Mayring fields, all memos, document variables.
    Validated against the REFI-QDA project schema (QDA-XML 1.0).

## Performance

  * Stress test with 15, 50 and 150 fictional interviews (`dev/stress_test.R`,
    results in `dev/stress-test-results.md`).
  * Units of analysis are found with `findInterval()` (R/units.R, shared by
    intercoder agreement, co-occurrence and portraits).

## Code organisation

  * New files, one per topic: `units.R`, `cooccurrence.R`, `portrait.R`,
    `plot_svg.R`, `plot_cooccurrence.R`, `plot_network.R`,
    `plot_portrait.R`, `app_server_visuals.R`, `report_visuals.R`,
    `export_qdpx.R`; `css/10-visuals.css`, `js/18-visuals.js`;
    `data-raw/transcript_generator.R`; tests per topic.
  * New demo `demo/jellyqda-visuals-demo.R`.

# jellyqda 0.8.0

## New features

  * **Intercoder agreement.** Two people code the same material
    independently, each in their own project file; jellyqda compares them.
    New tab **Intercoder** in the analysis window and four functions:
      * `qda_intercoder_copy()`: blind copy of the project for the second
        coder -- same documents, segments, code system and coding guideline
        (code memos), but no codings, summaries, other memos or audit trail.
      * `qda_intercoder()`: percent agreement, **Cohen's kappa** (with the
        rating after Landis & Koch), **Brennan & Prediger's kappa** and
        **Krippendorff's alpha** (nominal), per code and overall (pooled, plus
        the mean kappa). Units of analysis are the segments (e.g. speaker
        turns) or whole documents; categories are every code and subcode or
        code families. A unit counts as coded when a coding touches it
        (`min_overlap`), so both coders need not mark the same words.
        Documents are matched by their text, codes by their path.
      * `qda_intercoder_diff()`: every unit where only one coder coded --
        the material for the consensus discussion. In the app: **Show** jumps
        to the passage.
      * `qda_intercoder_adopt()`: take over the other coder's coding(s) of a
        unit (consensus coding); one undo step. In the app: **Take over**.
  * The other project file is opened read-only and never changed.
  * Every comparison is recorded in the audit trail; the report gets a
    section **Intercoder agreement** with the last independent comparison
    (values after taking over codings are not recorded on purpose).
  * The analysis window remembers its last tab.
  * New demo `demo/jellyqda-intercoder-demo.R`: three fictional interviews,
    two coders, comparison and consensus. New wiki page "Intercoder
    agreement" (English and German).

## Example data and demos

  * **New English example files**, clearly marked as fictional: every file
    in `inst/extdata/` and `demo/` starts with a "DEMO FILE - fictional"
    line, and both folders have a README. The short examples in
    `inst/extdata/` keep their names (`interview_01.txt` ...); the demo
    transcripts are now `demo/demo_interview_10min.txt` ... `120min.txt`
    (an invented study "Working in small software companies") and replace
    the German nonsense-word dummies. Generated by `data-raw/make_extdata.R`
    and the new `data-raw/make_demo_transcripts.R`.
  * `qda_words()` also leaves out **English stop words and fillers**
    ("the", "and", "um", "you know" ...). The lists moved to their own file
    `R/stopwords.R`.
  * Code organisation: the intercoder functions live in one file each
    (`R/intercoder*.R`, overview in `R/intercoder_stats.R`), the report
    section in `R/report_intercoder.R`; tests in `test-intercoder*.R`.

# jellyqda 0.7.0

## New features

  * **English and German user interface.** The app, its help, the
    notifications and the HTML report are available in English and German.
    The language follows the system locale; switch it with the **DE/EN**
    button in the toolbar (remembered per browser), `qda_app(lang = "en")`
    or `qda_language("en")` for the whole R session. Audit-trail entries are
    written in the language of the moment.
  * English documentation as the main version: README, wiki (`docs/wiki/`)
    and an English example template (`inst/examples/jellyqda-template.R`);
    the German versions are kept (`README.de.md`, `docs/wiki/de/`,
    `jellyqda-vorlage.R`). Screenshots in both languages.
  * The installation script prints its messages in English or German.

## CRAN readiness

  * Runnable examples for all exported functions (in temporary folders),
    new vignette with executed code, regenerated help pages, CRAN-style
    `LICENSE`, updated `CITATION`; `R CMD check --as-cran` passes.
  * All code comments are in English.
  * `colourpicker` is no longer needed.

## Fixes

  * **Codings no longer shift after emoji.** The browser counted text length
    in UTF-16 code units, R counts characters, so every emoji (or other
    character outside the Basic Multilingual Plane) before a selection moved
    the stored coding by one character. Selection, cursor and "jump to"
    positions now count characters exactly like R.
  * **`qda_import()` never overwrites an original.** A different file with a
    name that is already taken (e.g. `a/interview.txt` and `b/interview.txt`)
    is imported as `interview (2).txt`; before, its copy replaced the first
    original in `originals/` and the name matched two sources.
  * **Umlauts in the German interface.** Undo/redo tooltips, notifications and
    audit-trail texts showed "geaendert", "geloescht", "fuer" etc.; all
    German texts now use real umlauts. A test guards against regressions.
  * Translations with umlauts in the catalogue keys kept their encoding only
    in UTF-8 sessions (names in `c()` are converted at installation).

# jellyqda 0.6.0

## New features

  * **Report: margin column next to the interviews.** The document text is
    narrower; every coding starts with a small number in the colour of its
    code family, and on the right a card with the same number hangs on a
    thread in that colour: code path, comment and paraphrase; passage memos
    appear as "M1, M2 ...". Cards are placed next to the segment in which a
    coding starts, which stays reliable across page breaks.
  * **Comment field in the coding bar:** click a coding to add or change its
    comment (Enter saves).
  * **In-vivo codes:** "In vivo" in the coding bar turns the marked text into
    a new code and assigns it.
  * **Merge codes** (arrow icon in the tree, `qda_code_merge()`): codings,
    subcodes (equal labels merged too), code memos, summaries and the coding
    guideline move to the target code; one undo step.
  * **Code all search hits** (`qda_autocode()`): below the project search,
    code every match or its whole segment with one click; already coded
    places are skipped; one undo step.
  * **Coding guideline** per code (book icon, `qda_code_guide()`):
    definition, anchor examples, coding rule. "Als Ankerbeispiel" in the
    coding bar appends the clicked passage with document and segment. Shown
    while coding, in the report and in the Word codebook.
  * **Case comparison** (`qda_case_matrix()`): the code matrix can show the
    values of a document variable as columns; the report adds one table per
    variable.
  * **Analysis window** ("Analyse" in the toolbar): word frequencies
    (`qda_words()`, without stop and filler words, optionally only within a
    code), keyword in context (`qda_kwic()`, click jumps to the passage) and
    **Mayring's summarising content analysis**: paraphrase and
    generalisation per coding (`qda_coding_set_summary()`), editable as a
    table and downloadable as CSV for Excel; also a section in the report.
  * New columns: `codes.anchor`, `codes.coding_rule`, `codings.paraphrase`,
    `codings.generalization` (older projects are upgraded on open).
    `qda_codes()` and `qda_codings()` return them.

## Fixes

  * Jumping to a search hit did not scroll to the passage
    ("r.scrollIntoView is not a function").

# jellyqda 0.5.0

2026-11-23

## New features

  * **Code tree with codes and subcodes.** A code (top level) is shown in full
    colour; its subcodes carry only a border in that colour and hang on a
    line ("thread") in the same colour. Every code with subcodes can be
    collapsed and expanded (remembered per browser); a filter field and
    "expand / collapse all" sit above the tree. Counts show the codings of a
    code itself and, as "Σ", including all subcodes.
  * **Working directly in the tree:** "+ Code" in the panel header,
    "+ Subcode" on every row (up to three levels), **double click** (or F2)
    to rename, trash icon to delete with a confirmation that names the
    subcodes and codings affected, and a colour dot to change the colour of a
    whole code family. The old form below the tree is gone.
  * **Two-step coding bar.** After marking text, the codes appear as coloured
    chips (`Ctrl+1…9`). A code with subcodes unfolds them on its thread
    (`1…9` = subcode, `0` = only the code). A search field finds any code by
    its path, and Enter without a hit creates a new code and assigns it.
    Hovering a code shows its definition (description or code memo); the
    last used codes are offered again.
  * **Coding by clicking in the tree:** while text is marked, a click on a
    code in the tree codes the marked text.
  * **Re-coding:** clicking a coding offers all codes of the same family, so a
    passage can be refined to a subcode without deleting and re-coding it.
    New API function `qda_coding_recode()`.
  * **Subcode codings in the text:** light tint of the family colour,
    underline and a small label at the start (drawn by CSS, so character
    offsets stay exact).
  * **Save button** (`Ctrl+S`) in the toolbar, with "Alles gespeichert" status.
    Every action was and is saved immediately; the button additionally
    checkpoints the database and writes a backup.
  * **Report in a new tab**, served fresh by the app on every click.
  * **Report redesigned for A4 printing** (German): no colour backgrounds
    (colours only as lines and borders, so no "background graphics" needed),
    page numbers, sections Codesystem und Häufigkeiten (with share in %),
    Codebuch, Memos, Codierte Textstellen, Dokumente mit Markierungen.
  * **Export menu** in the toolbar: export everything, codebook (Word + CSV,
    now ordered and structured by the code tree), report as HTML file,
    backup, reset layout.
  * Code matrix and summary grid follow the tree order; code rows in the
    matrix show "Σ" including subcodes and collapse with the tree.
    "Retrieved Segments" of a code include its subcodes.
  * New subcodes inherit the colour of their code family; new top-level
    codes get the next unused palette colour. New API function
    `qda_code_set_color()`.
  * Notifications after coding, renaming, deleting and re-coding carry an
    "Rückgängig" (undo) link.

## Fixes

  * Button icons failed with shiny < 1.8.1 ("Invalid icon"), e.g. with the
    shiny package from the Ubuntu/Debian repositories.
  * The variable list could log an error when no document was selected.

# jellyqda 0.4.2

2026-11-21

## Critical fixes

  * **Overlapping codings could corrupt later codings.** The overlapping text
    was rendered twice in the document, which silently shifted every coding
    made afterwards in the same document. `qda_view()` and the HTML report
    were affected as well. If you worked with overlaps in an older project,
    please review the codings made after an overlap (`qda_codings()`,
    column `text`).
  * Coding a selection could store the whole paragraph instead, because the
    click on the "Seg" badge fired after marking.
  * Drag & drop file import and "Layout reset" did not work.
  * Invisible elements: hint texts appeared as gray boxes, many icons
    (e.g. the delete icons) had zero size, and progress bars were missing.
  * The memo panel showed an error message in projects without memos.

## New features

  * **Undo & redo for everything** (`Ctrl+Z` / `Ctrl+Y`), including deleting
    a code with all sub-codes, codings and memos, variables, summaries and
    segments. The tooltip shows what will happen; the history survives an
    app restart.
  * **Overlapping codings** are now displayed as gray marks with a count and
    color stripes; hovering shows all codings at that spot with buttons to
    show or delete each one.
  * **Segments by blank lines, speaker changes or lines** (`[00:01:12] P: ...`),
    at import time or later. Segments can be split, merged, or defined from
    a text selection.
  * **Memos in four kinds**: passage (underlined in the text), document
    (postscript), code (definition or coding rule) and project (research
    diary), plus comments attached to codings. The new memo panel has
    filter, search and jump-to-target; memo symbols appear in the code
    system and the document list.
  * Dark mode reworked: all texts and buttons checked for WCAG AA contrast,
    in light mode as well.
  * One-file installer `install_jellyqda.R`, also runnable directly:
    `source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")`.
  * New README and wiki with screenshots for every feature (offline copy in
    `docs/wiki/`).

## Changes

  * The pseudo-code "Memo" is gone. Old memo markings are converted to
    passage memos automatically on first open; undo does not reach beyond
    that conversion.
  * "Memo speichern" without text now opens a form instead of saving the
    marked passage itself as a memo.
  * The app interface is labeled in German throughout.
  * The HTML report groups memos by kind and preserves the transcripts'
    line breaks.
  * The Excel export (`writexl`) is installed by the installer as well.

## New and extended functions

  * New: `qda_redo()`, `qda_history()`, `qda_segments_set()`,
    `qda_segment_split()`, `qda_segment_merge()`, `qda_segment_define()`,
    `qda_segments_reset()`, `qda_source_segments()`.
  * Extended: `qda_import(..., segments = "speaker")`,
    `qda_memo_add(text, source, start, end, code, title)`,
    `qda_memos(kind, source, code)`, `qda_memo_update(memo, text, title)`.

## Under the hood

  * CSS and JavaScript moved into separate, thoroughly commented files in
    `inst/app/www/`.
  * 74 automated tests, including: the displayed text always matches the
    stored text character by character, every part of the app runs cleanly
    in empty projects, and every icon is visible.
  * `R CMD check` passes with 0 errors, 0 warnings, 0 notes.

# jellyqda 0.1.0

2026-11-20

  * Initial public release. RStudio-native, fully offline qualitative coding
    of interview transcripts: import of `.txt`, `.md`, `.docx`, `.pdf`,
    deductive and inductive code system with colors, drag-and-drop panel
    layout, project-wide search, document variables, code matrix, summary
    grid, timestamped rotating ZIP backups, scriptable console API (every
    function returns a tibble) and a full audit trail for the methods
    section (`qda_export("audit")`).
  * A project is a single local SQLite file (`*.jellyqda`); imported text is
    frozen at import time, so character offsets in codings never drift.
  * No network access is ever required or attempted; the app runs only on
    `127.0.0.1`.
