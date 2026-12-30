> 🌐 **English** · [Deutsch](de/Dokumente-importieren.md)

# Importing documents

<img src="../screenshots/03-dokumente-import.png" alt="Documents panel" width="298">

## Supported formats

| Format | Note |
|---|---|
| `.txt`, `.md` | the encoding (UTF-8, Latin-1, …) is detected automatically |
| `.docx` | Word documents; the text is taken over |
| `.pdf` | only PDFs with a text layer. Scanned PDFs without text produce a warning; use OCR first |

## How to

1. Choose **Segments on import**: blank lines (paragraphs), speaker turns or
   every line. More under [Segments](Segments.md). This can be changed at any
   time later.
2. Click **Files…** or **drop files on the panel**.
3. Click **Import**.

As an R script:

```r
qda_import(c("interview_01.docx", "interview_02.txt"), segments = "speaker")
```

## What happens on import

- The text is **frozen**: read once, converted to UTF-8 and stored in the
  project file. It is never read again. That is why codings never drift, even
  if you change the original file later.
- The **original file** is copied unchanged into the folder `originals/` next
  to the project file.
- Importing the same file a second time is detected and skipped.
- An import can **not be undone**, and documents cannot be deleted.

## Survey: open answers from an online survey

*New in version 0.9.3.* Open answers from SoSci Survey, LimeSurvey,
Qualtrics, Google Forms … saved as **CSV** or **Excel**: **Documents panel →
Import a survey …**

1. Choose the file. jellyqda suggests the role of every column: the
   **respondent id**, the **open questions** (become text) and **variables**
   (few different values, e.g. age group, field of study). Time stamps and
   similar columns are left out. Check and change the suggestion if needed.
2. **Pre-code the answers by question** (on by default): every answer gets a
   code for its question, all below one code "Questions".
3. The **preview** shows how the first document will look; then **Import**.

Every respondent becomes **one document** (e.g. `survey_DEMO_07`), every open
answer **one segment** (the question as the first line, the answer below), the
chosen columns become **document variables**. Empty answers are left out;
respondents without any answer are skipped; importing the same file again
imports nobody twice, as long as the id column is the same. If new documents are
added after all, jellyqda warns you. The survey file is kept in `originals/`.

**Latecomers: have more people answered since?** The new export holds everybody
from before once more, and jellyqda does not recognise them by itself: two
different surveys can both have the ids 1, 2, 3. If an id is in the project already
from another survey file, the dialog says so **before** the import. If it is the
same survey, tick **Skip these people (import only new ones)** (in R:
`skip_known_ids = TRUE`). Texts and variables of the people who are there already
stay as they are. Without the tick they are in the project twice afterwards, and an
import cannot be undone. Choose the same id column as the first time:
skipping needs one, and people without an id are always imported.

<img src="../screenshots/45-fragebogen-import.png" alt="Dialog: import a survey" width="700">

Then everything works as with interviews: code the answers, compare groups
with the case comparison, or ask **Query** for "answers to question 2 that
mention workload, only from nursing students".

In R: `qda_survey_columns("survey.csv")` and
`qda_import_survey("survey.csv", code_questions = TRUE)`. CSV and Excel files
need no further package. A fictional example:
`system.file("extdata", "survey_demo.csv", package = "jellyqda")`
(German: `survey_demo_de.csv`; as Excel: `survey_demo.xlsx`).

### What the survey import recognises

| Export | What jellyqda does |
|---|---|
| **SoSci Survey** (CSV, semicolon, UTF-8 with BOM) | `CASE` is the id; `-9` ("not answered") counts as empty; a comment field answered by only a few people is still an open question |
| **LimeSurvey** (CSV) | `id` is the id; the free-text field of an "Other" option (`G01Q02[other]`) is an open question; `N/A` counts as empty |
| **Qualtrics** (CSV with three header rows) | the row with the question texts becomes the column names, the `{"ImportId": …}` row is dropped; `Response ID` is the id |
| **Google Forms** (CSV) | the questions are the column names; the time stamp is left out |
| **Excel → "CSV (semicolon)"** (Windows "ANSI", semicolon, commas in the questions) | separator and encoding are recognised; `-99`, `k. A.` count as empty |
| **Excel** `.xlsx` / `.xls` | with several sheets the dialog asks for the **sheet** (`sheet = ` in R) |
| LibreOffice `.ods`, SPSS `.sav` | not read directly: save as CSV or `.xlsx` first |

Values that mean "no answer" (`-9`, `-66`, `-77`, `-99`, `-999`, `N/A`, `k. A.`,
`keine Angabe`, `no answer`, …) are treated as empty cells; in R the argument
`missing = ` changes the list (`missing = character()` keeps every value).
Columns with the same name are numbered (`"What helps you? (2)"`); if the id
column has gaps or doubles, the row number is used instead.

## Pseudonymising while importing

*New in version 0.10.0.* The text of a document is frozen at import and cannot
be changed afterwards. So names of people, places and organisations have to be
replaced **before** – jellyqda can do that for you.

Under the import button: **Pseudonymise …**. Enter one line per name,
`Original = Replacement`, or load a list (CSV / Excel with two columns:
original, replacement). Choose the transcripts under **Files…** first – then
the dialog shows how often each name will be replaced. A name with 0 hits is
perhaps spelled differently in the transcript (or already part of a longer
name, e.g. "Schmidt" in "Anna Schmidt"; longer names are replaced first).
jellyqda also finds a name that runs over a line break, is divided at the end of
a line ("Schmi-dt") or holds a no-break space, and in file names forms such as
`Anna_Schmidt` or `anna-schmidt`. **Other forms need a line of their own**, for
example "Annas" or a misspelling, and so does a name glued to another word
("InterviewAnnaSchmidt"). Read the text after the import. If a name was left,
import the file into a new project: the same project skips a file it already
knows, and jellyqda warns you. The old project, its backups and exports still hold
the name: delete them once the new project is complete.
Save the list in Excel as `.xlsx` or "CSV UTF-8". Other CSV files are read as
Windows-1252; jellyqda then asks you to check the special letters.

<img src="../screenshots/50-pseudonymisieren.png" alt="Pseudonymise while importing: key list and preview" width="720">

Click **Apply**: as long as the green note *Pseudonymisation on* is shown,
**Import** (and the survey import) replace the names in the text **and in the
document name**. Options: whole words only (default: "Ina" does not hit
"Martina"), ignore upper/lower case. If you open the dialog again, e.g. to add a name, the
list and both ticks are as you left them (*new in 0.11.0.9034*). **Switch off** (in the same dialog) ends
it: the next imports keep the names. Documents already imported stay
pseudonymised. After **Rescue project**, **Reset layout** and **DE / EN** the list stays
active (*new in 0.11.0.9033*). If you reload the page yourself in the browser, it is off:
enter it again before the next import.

What jellyqda does **not** keep: the key list (only for this app session),
the original files (they are not copied to `originals/`) and the original
names (the audit trail only records how many replacements were made). Keep
your key list separately and safely – it is the only link back to the real
names.

```r
key <- qda_pseudonyms("key_list.csv")                 # or c("Anna Schmidt" = "[Person A]", ...)
qda_pseudonymise_preview(c("int_01.docx", "int_02.docx"), key)   # check first
qda_import(c("int_01.docx", "int_02.docx"), pseudonyms = key)
```

<a id="variables-case-attributes"></a>

## Document variables

You can give every document attributes such as *age*, *role* or *duration*.
At the bottom of the documents panel: choose the document, enter variable and
value, **Set variable**.

<img src="../screenshots/04b-variablen-chips.png" alt="Variables of a document as chips above the text: age = 34, role = project lead" width="315">

The variables appear as chips above the text. In the codings list you can
filter with **"Only documents with variable"**, e.g. `role=project lead`.
They are also the basis of the [case comparison](Analysis.md#case-comparison).
If a case is not one document – a person interviewed twice, the participants
of a group interview – use [cases](Cases.md) with their own case variables.

```r
qda_source_set_var("interview_01.docx", "age", "34")
qda_source_vars(1)
qda_source_del_var(1, "age")
```
