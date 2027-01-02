> 🌐 **English** · [Deutsch](de/Auswerten-und-Export.md)

# Evaluation & export

## All passages of a code

**Click a code in the code system**: the **Codings** panel shows all passages
with this code (and its subcodes) from all documents, with comments. A click
on a row jumps to the passage in the text.

<img src="../screenshots/13-codings-eines-codes.png" alt="Codings of a code" width="802">

With **"Only documents with variable"** you restrict it to documents with a
particular attribute, e.g. `role=project lead`.

## Full-text search across the project

Enter a search term, **Search**. Every hit shows document, position and
context; a click jumps there. All hits can be coded at once, see
[Analysis](Analysis.md#code-all-search-hits).

<img src="../screenshots/14-suche.png" alt="Search" width="802">

## Code matrix

How often does which code occur in which document? The stronger the blue, the
more often. Codes with subcodes show the sum incl. subcodes (Σ); hovering over
a cell of such a code shows both numbers, "own 2 · with subcodes 7", as in the
code system. A **click on a cell** opens the document and shows the codings of
this code. With **Columns** the matrix becomes a
[case comparison](Analysis.md#case-comparison). In R:
`qda_matrix(subcodes = TRUE)` gives the numbers of this matrix,
`qda_matrix()` the codings of each code alone.

<img src="../screenshots/15-code-matrix.png" alt="Code matrix" width="640">

## Summary grid

One **thematic summary per code and document** (Kuckartz): what does this
person say about this topic? A **click on a cell** (code × document) shows the
coded passages and a field for your summary; **Save summary**. A cell with a
summary has a yellow background and a ✎; hovering shows the start of the text.
The small grey number is the number of the code's own codings in the document
(without its subcodes); for counting, use the code matrix.

The summary grid is not the summary after Mayring: that belongs to a single
coding (paraphrase and generalisation, in the coding's details and under
**Analysis → Summary (Mayring)**).

<img src="../screenshots/16-summary-grid.png" alt="Summary grid" width="640">

## Export

Menu **Export ▾** at the top → **Export everything**: the app puts everything into the
folder `exports/` next to the project file. In R you name the folder yourself:
`qda_export("all", "exports")` writes into `exports/` in R's working folder (`getwd()`).
Without a folder the function stops and says so (*new in 0.11.0.9035*).

| What | File(s) | Content |
|---|---|---|
| `segments` | CSV + Excel (`.xlsx`) | all codings with text, code, document, comment, paraphrase, generalisation; in Excel a text ends after 32,767 characters with "[...]", the CSV has all of it |
| `codings` | CSV | codings table (positions) |
| `codebook` | CSV + Word (`.docx`) | the code system in tree order with level, definition, anchor example, coding rule and code memos |
| `audit` | CSV | the complete log of all actions |
| `cases` | CSV | the cases with their documents, passages and variables; only if there are any |
| `report` | HTML | report (A4): frequencies with share in %, case comparison, codebook, memos, coded passages, Mayring table, graphics, all documents with marks and margin column |

```r
qda_export("all", "exports")
qda_export(c("segments", "codebook"), "exports")
qda_export("audit", "exports")      # for the methods section
```

### Report (A4, print-ready)

**Report** button at the top opens a small dialog *(since 0.9.1)* with two
choices and how long each takes for your project:

- **Overview**: code system, graphics, codebook, memos, coded passages,
  intercoder agreement – without the documents. Ready in a few seconds even
  for large projects.
- **Complete (A4)**: plus every document with its marks and the margin
  column.

From 50 documents on the overview is preselected. **Create report** shows a
**progress bar** ("Document 87 of 150 …"), then the report opens in a **new
browser tab**, in the language of the interface. If nothing moves for a
minute, the dialog asks whether to **keep waiting** or **go back** (the
result is then discarded; R finishes the report in the background, it cannot
be interrupted).

<table>
<tr>
<td width="50%" valign="top"><img src="../screenshots/41-bericht-dialog.png" alt="Report dialog: overview or complete" width="420"></td>
<td width="50%" valign="top"><img src="../screenshots/42-bericht-fortschritt.png" alt="Report dialog with progress bar" width="420"></td>
</tr>
</table>

To save it as a file: **Export ▾ → Save report as HTML file** (also with a
progress bar) or `qda_export("report", "exports")`; for the overview
`qda_export("report", "exports", report_documents = FALSE)`. The file opens in every
browser without jellyqda and can be passed on.

While the app works on anything that takes longer than a moment, a small
**"Working …"** appears at the bottom of the window.

The report is made for **A4**: **Ctrl+P** prints it or saves it as a PDF,
with page numbers. Colours only appear as lines, borders and underlines,
never as filled areas, so the print option "background graphics" does **not**
need to be switched on.

1. **Code system and frequencies:** every code and subcode per document, sum
   and **share in percent** of all codings (with bars). Codes include their
   subcodes; the top-level codes add up to 100 %. With many or long document
   names the columns are called D1, D2 … with a legend.
2. **Case comparison** (when document variables are set) and **cases** (when there are
   any).
3. **Codebook (coding guideline):** definition, anchor examples, coding rule, code memos.
4. **Memos**, grouped by kind.
5. **Coded passages**, ordered by code, with comments and paraphrases.
6. **Summarising content analysis (Mayring)** (when paraphrases exist).
7. **Graphics:** co-occurrence of codes (when codings overlap) and document
   portraits; the figures of an intercoder agreement, if one was calculated.
8. **Documents with marks and margin column:** the text is narrower, codings
   are underlined in the colour of the code family (subcodes dashed with a
   label, overlaps dotted) and carry a **number** at the start. In the margin
   on the right, under the same number on a coloured thread: code path,
   comment and paraphrase; passage memos as "M1, M2 …". Cards are placed next
   to the segment in which a coding starts, so the reference stays clear
   across page breaks.

<img src="../screenshots/33-bericht-randspalte-a4.png" alt="Report with margin column (A4)" width="600">

<img src="../screenshots/19-html-bericht.png" alt="HTML report" width="1100">

<img src="../screenshots/19b-html-bericht-dokument.png" alt="HTML report: document" width="1100">

<img src="../screenshots/24-bericht-a4-druck.png" alt="Report as A4 PDF" width="455">

## Exchange with other QDA software (REFI-QDA, .qdpx)

*New in version 0.9.0.* **Export → REFI-QDA Project (.qdpx)** writes the whole project
into one `.qdpx` file in the open exchange format of qualitative data
analysis. **MAXQDA, ATLAS.ti, NVivo, QualCoder** and other programs import it.
*Tested so far with QualCoder* (a round trip in the tests of
jellyqda-converter, run when the converter changes or by hand); imports into MAXQDA, ATLAS.ti and NVivo are not yet tested with real
files – feedback is very welcome.
Use it to continue elsewhere, to work with colleagues who use other software,
or to archive the project in an open format.

| Included | Not included (no place in the format) |
|---|---|
| documents (text), code system with colours, coding guideline (in the code description), codings with comments and Mayring fields, all memos, document variables, [cases](Cases.md) with their variables | segments, summary grid, audit trail |

**Memos in the description fields:** document, code and project memos are
written twice – as notes linked to the document, code or project (the
standard way of REFI-QDA) and as text at the end of
its description, because **QualCoder** only reads memos there. In QualCoder
you find them in the memo of the file, the code or the project (code memos
after the coding guideline). The jellyqda converter recognises these copies
and does not import them twice.

In R: `qda_export_qdpx("project.qdpx")` or `qda_export("qdpx", "exports")`. The app writes
it into `exports/` next to the project file.

**What jellyqda supports of the REFI-QDA Standard:**

- **Export: REFI-QDA Project** (`.qdpx`). Every test run checks the export
  against the official schema of the standard (QDA-XML 1.0, `Project.xsd`
  from [qdasoftware.org](https://www.qdasoftware.org/)).
- **Import: REFI-QDA Project** (`.qdpx`) and **REFI-QDA Codebook** (`.qdc`)
  from other software, with the
  [jellyqda Converter](https://thedivingshellyfish.github.io/jellyqda-converter/)
  – linked in the app's toolbar, runs entirely in the browser, writes a
  `.jellyqda` file and lists everything it could not carry over.
- Not (yet) supported: exporting a REFI-QDA Codebook (`.qdc`) on its own;
  importing `.qdpx` directly from R.

## Figures and tables in R

```r
qda_stats()          # sources, codes, codings, memos, % coded (overall + per document)
qda_matrix()         # codes × documents as a table
qda_case_matrix("role")  # codes × values of a document variable
qda_segments("SME")  # all passages of a code as a table
qda_summaries()      # all summaries
qda_view(1)          # document with marks in the RStudio Viewer
```

<img src="../screenshots/20-qda-view.png" alt="qda_view in the Viewer" width="1100">

All functions return **tibbles**, ideal for further work with dplyr,
ggplot2 etc.
