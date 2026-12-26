> 🌐 **English** · [Deutsch](https://github.com/thedivingshellyfish/jellyqda/blob/main/README.de.md)

[![R-CMD-check](https://github.com/thedivingshellyfish/jellyqda/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/thedivingshellyfish/jellyqda/actions/workflows/R-CMD-check.yaml) 

[![OpenSSF Best Practices](https://www.bestpractices.dev/projects/18405/badge)](https://www.bestpractices.dev/projects/18405) [![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/thedivingshellyfish/jellyqda/badge)](https://scorecard.dev/viewer/?uri=github.com/thedivingshellyfish/jellyqda)

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/thedivingshellyfish/jellyqda/blob/main/LICENSE) [![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24657122.svg)](https://doi.org/10.5281/zenodo.24657122) 

Of course, I think this project is so great that I’m patting myself on the back and thinking I’m awesome ;) ... but feel free to use the badges here as an example of what your projects could look like :)

[![Glass Box: Excellent](https://thedivingshellyfish.github.io/glassbox/badges/glassbox-excellent.svg)](https://github.com/thedivingshellyfish/jellyqda/blob/main/GLASSBOX.md) [![ClearFOSS: exemplary](https://thedivingshellyfish.github.io/clearfoss/img/badge-exemplary.svg)](https://github.com/thedivingshellyfish/jellyqda/blob/main/READABILITY.md)

> 🤖 **Developed with AI assistance** (Claude, Mistral Vibe) – how and why: [How jellyqda came about](#how-jellyqda-came-about)

> New releases will be issued at most once a month going forward, but bug fixes will be applied directly to the current development version, 900x.

> Contact: jellyqda {@} systemli.org · Questions & ideas: [Discussions](https://github.com/thedivingshellyfish/jellyqda/discussions) · 🪼 [Join the bloom](https://thedivingshellyfish.github.io/jellyqda/join/) – all ways to help, with or without code

- **Demo:** [thedivingshellyfish.github.io/jellyqda-demo](https://thedivingshellyfish.github.io/jellyqda-demo/?lang=en) (fictitious sample data; runs completely in your browser, the first start takes a minute or two)
- **Website & install guide** for Linux, macOS, Windows and FreeBSD: [thedivingshellyfish.github.io/jellyqda](https://thedivingshellyfish.github.io/jellyqda/#install)
- **Converter:** projects from other QDA software (REFI-QDA, e.g. QualCoder; MAXQDA & co. not yet tested with real files) → jellyqda, right in your browser: [jellyqda-converter](https://thedivingshellyfish.github.io/jellyqda-converter/)
- **Assistant:** qualitative research, step by step: [jellyqda-assistant](https://thedivingshellyfish.github.io/jellyqda-assistant/)
- **drift & play:** learn how jellyqda works, as a game (English and German): [jellyqda-drift-and-play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/)

# jellyqda

**Qualitative content analysis of interviews in R & RStudio: free, completely offline, no cloud.**

<img src="https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/docs/screenshots/01-uebersicht.png" alt="jellyqda: documents, code system, document browser with codings, memos and summary grid" width="1440">

jellyqda is a small tool for the **qualitative analysis of interviews and
field notes**, originally written for a master's thesis. You import
transcripts, build a category system (deductively from your interview guide
and/or inductively from the material), mark passages, write memos and
analyse. Everything runs **locally on your computer**, in RStudio or in the
browser, with an **English and a German** user interface.

- 🔒 **100 % offline:** no cloud, no uploads, GDPR-friendly. A project is **one file** (`*.jellyqda`).
- 📄 **Import** of `.txt`, `.md`, `.docx` and `.pdf`, plus open answers from **surveys** (CSV, Excel). The text is "frozen" on import, so codings never drift.
- 🌳 **Code tree with codes and subcodes:** collapsible, each code family in one colour, connected by a coloured "thread". Rename by double click, delete with confirmation.
- 🏷️ **Coding with the mouse:** mark text, click a code, done. Subcodes unfold in the coding bar; re-code with one click. Overlapping codings are shown clearly.
- ✂️ **Segments** by paragraphs or **speaker turns** (`[00:01:12] P: …`), freely adjustable.
- 📝 **Memos** of four kinds: passage, document, code (definition, coding rule), project; plus comments on codings.
- 🔬 **Deductive and inductive:** coding guideline (definition, anchor example, coding rule), in-vivo codes, merging codes, coding all search hits at once, **summary after Mayring** (paraphrase → generalisation → reduction).
- 👥 **Intercoder agreement:** a blind copy for a second coder, then **Cohen's kappa**, **Krippendorff's alpha**, Brennan & Prediger and percent agreement per code, plus the list of disagreements for the consensus discussion.
- 🔎 **Queries:** passages with codes combined (AND / OR / NOT), optionally by group (e.g. only nurses); save the hits as a new code.
- 🕸️ **Graphics:** code co-occurrence (heatmap), code network and document portraits; click a cell, line or block to read the passages. Plain SVG: in the app, the RStudio Viewer, the report, or saved for your thesis.
- 🔁 **REFI-QDA Project export (.qdpx)** for MAXQDA, ATLAS.ti, NVivo, QualCoder, checked against the official schema of the standard; importing from other software works with the [converter](https://thedivingshellyfish.github.io/jellyqda-converter/). Your project is never locked in.
- 📊 **Analysis:** codings per code, full-text search, code matrix with **case comparison**, word frequencies, keyword in context, summary grid, export (CSV, Excel, Word).
- 🖨️ **Report** in its own browser tab, print-ready on **A4** (no background colours), with frequencies in percent and a **margin column** next to every interview showing which codings, comments and memos are where.
- ↩️ **Undo/redo** for all your work on codes, codings, memos and variables (Ctrl+Z / Ctrl+Y) and a complete **audit trail** for your methods section.
- 🌐 **English and German:** user interface and report in both languages, switchable with one click (**DE/EN**).
- 🪼 **Dark mode**, easy to read (checked contrast): the little jellyfish at the top right dives in.

> 🆕 **New in version 0.11.0:** **cases** independent of documents (several
> interviews per person, the participants of a group interview, case
> variables, comparing cases), **merging projects** for team work and
> **pseudonymising while importing**. All earlier versions: [NEWS.md](https://github.com/thedivingshellyfish/jellyqda/blob/main/NEWS.md).


> 📦 Which version is which? (As of December 26, 2026)
> 0.11.0 is the latest release on 04.12.2026: published on GitHub, not on CRAN: CRAN asked for changes, they come with 0.12.0.
> You can install the development version 0.11.0.90xx of the “main” branch via r-universe or the installation script. It includes all fixes since 0.11.0.
> They will be released as version 0.12.0, planned for early January 2027 on GitHub, and then go to CRAN again (0.12.0, not 0.11.1: besides fixes the development version has new functions such as `qda_rescue()`). r-universe will continue to provide the latest development version of the “main” branch.
>
> ⚠️ **Pseudonymising in 0.10.0 and 0.11.0:** names that run over a line break (often in PDFs) or stand in the file name are not replaced. A click on EN/DE or “Reset layout” switches the list off without a word, and if you open the dialog again, it forgets its ticks. Please use the development version from 0.11.0.9034 on and search existing projects and the folder `originals/` for names and parts of names. What to do then: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
>
> ⚠️ **Project files from others:** up to 0.11.0.9019 a prepared project file could run code in the app and the report, and up to 0.11.0.9023 it could make jellyqda open a web address. Open only files from people you trust, or update to 0.11.0.9024 or later.
>
> ⚠️ **Ctrl+S and the red X in 0.10.0 and 0.11.0:** text you have started in the summary grid, in memos and in comments can be lost. Save it with the button at the field, or update to 0.11.0.9034 or later.
>
> ⚠️ **Case variables in 0.10.0 and 0.11.0:** a case variable called `id` mixes up cases in the code matrix, reports and exports, and “Delete case” deletes another case. Give it another name, or update to 0.11.0.9034 or later and make them again.
>
> ⚠️ **Old shiny:** with shiny before 1.16.0, a web page in the same browser can read the running app. Update jellyqda to 0.11.0.9031 or later and, if you can, shiny to 1.16.1. Until then, do not open other websites while the app is running.
>
> ⚠️ **Known bug in 0.11.0:** code matrix, summary grid and “All Codings” stay empty when you open them. Open the panel, then reload the page (browser reload, in RStudio the refresh button of the viewer): the panel stays open and is filled. Fixed in the development version and in 0.12.0.


**Detailed guide with screenshots for every function:**
[📖 Wiki online](https://thedivingshellyfish.github.io/jellyqda/wiki/) · [in the repository](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Home.md) (folder `docs/wiki/`; German: [`docs/wiki/de/`](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/de/Home.md))

---

## Installation (once, about 5 minutes)

**Requirement:** [R](https://cran.r-project.org) version 4.2 or newer, ideally
with [RStudio](https://docs.posit.co/ide/user/download.html). Both are free.
**Step by step for your system** (Debian, Ubuntu, Pop!_OS, openSUSE, Fedora,
Arch, NixOS, macOS, Windows, FreeBSD) with every command:
[install guide on the website](https://thedivingshellyfish.github.io/jellyqda/#install).

Open R or RStudio and copy this **one line** into the console:

```r
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")
```

The script installs all required packages, then jellyqda, checks the
installation and tells you how to continue. If something goes wrong it prints
concrete instructions, e.g. which command installs missing system libraries
for PDF import on Linux.

<details>
<summary><b>Other ways</b> (r-universe, ZIP file, particular version, without the script)</summary>

```r
# from r-universe: ready-made packages for Windows and macOS, the other
# packages from CRAN (https://thedivingshellyfish.r-universe.dev):
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"),
                 dependencies = TRUE)   # dependencies: also the app packages (shiny & co)

# from a downloaded ZIP file (e.g. from the releases page):
options(jellyqda.install.path = "~/Downloads/jellyqda.zip")
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")

# a particular branch or tag:
options(jellyqda.install.ref = "main")

# start a demo with an example interview right afterwards:
options(jellyqda.install.start_app = TRUE)

# without the script, from an unpacked folder:
install.packages(c("DBI", "RSQLite", "digest", "htmltools", "jsonlite", "officer", "pdftools",
                   "readr", "stringi", "tibble", "zip", "shiny", "bslib", "fontawesome",
                   "readxl", "writexl"))
install.packages("path/to/jellyqda", repos = NULL, type = "source")
```

**Linux:** R builds packages from source there, so it needs system libraries
once (PDF and Word import, fonts and images for the Word export, the app), on
Ubuntu/Debian/Pop!_OS/Mint:
`sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev`.
The installation script names the right command for your distribution, and on
Ubuntu, Debian and relatives it uses ready-made Linux packages from the Posit
Package Manager, so nothing has to be compiled.
</details>

---

## Get going in 3 steps

```r
library(jellyqda)
# 1. create the project (or open it again later)
qda_open("my-thesis.jellyqda")   
# 2. start the app: it opens in the browser
qda_app()                       
# (qda_app(lang = "en") = English interface)
```

3. In the app, import your transcripts under **Documents** on the left (or
   drag and drop them), create first codes in the **Code system** with
   **"+ Code"** (and subcodes with **"+ Subcode"**), mark text and click a
   code.

Quit: red **X** at the end of the toolbar (saves what you are typing, an export + backup) or `Esc` in the
R console. Every action is saved **immediately** anyway.

> 💡 **Try it without your own data:**
> `qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))`
> (a short, fictional English example interview) or the fictional demo transcripts in the
> [`demo/`](https://github.com/thedivingshellyfish/jellyqda/tree/main/demo) folder (10 to 120 minutes, with time stamps, ideal for segments by speaker
> turns). All example and demo files are invented, see [`demo/README.md`](https://github.com/thedivingshellyfish/jellyqda/blob/main/demo/README.md).

---

## A quick tour

Screenshots of every function: [jellyqda at a glance](https://thedivingshellyfish.github.io/jellyqda/#overview) on the
website and the [wiki](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Home.md).

| Area | What you do | Guide |
|---|---|---|
| **Code tree** | Codes and subcodes on a coloured "thread"; double click renames, Σ counts including subcodes | [Coding](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Coding.md) |
| **Coding** | Mark text, the coding bar appears; **Ctrl+1…9**, then **1…9** for a subcode; re-code, comment, anchor example | [Coding](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Coding.md) |
| **Overlaps** | Passages with several codings are grey with a number; hover to see them all | [Coding](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Coding.md) |
| **Segments** | By paragraph or speaker turn; split and merge with a click | [Segments](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Segments.md) |
| **Memos & summary grid** | Four kinds of memos; one thematic summary per code and document (Kuckartz) | [Memos](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Memos.md) |
| **Analysis** | Coding guideline, in vivo, merging codes, auto-coding, queries, case comparison, word frequencies, keyword in context, Mayring | [Analysis](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Analysis.md) |
| **Cases & team work** | Cases across documents, merging the projects of a team | [Cases](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Cases.md) · [Team work](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Team-work.md) |
| **Intercoder agreement** | Blind copy for a second coder; kappa, alpha, disagreements with *Show* and *Take over* | [Intercoder](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Intercoder-agreement.md) |
| **Graphics** | Co-occurrence heatmap, code network, document portraits; save as SVG | [Graphics](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Graphics.md) |
| **Report & export** | A4 report with a margin column; CSV, Excel, Word, REFI-QDA (.qdpx) | [Evaluation & export](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Evaluation-and-export.md) |
| **Toolbar** | Save, undo/redo, report, analysis, export; links to assistant and converter; jellyfish = dark mode; DE/EN | [User interface](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/User-interface.md) |

More: [First steps](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/First-steps.md) ·
[Undo & data safety](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Undo-and-data-safety.md) ·
[R functions](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/R-functions.md) ·
[Troubleshooting](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/Troubleshooting.md)

---

## Keyboard shortcuts

| Shortcut | Effect |
|---|---|
| **Ctrl+1 … 9** | text marked: 1st–9th code of the coding bar (codes or unfolds the subcodes) |
| **1 … 9 / 0** | then: choose the subcode / assign only the code (**Esc** folds up) |
| **Double click / F2** | rename a code in the code tree |
| **Ctrl+S** | save + backup |
| **Ctrl+M** | passage memo for the marked text |
| **Ctrl+Z / Ctrl+Y** | undo / redo |
| **Ctrl+Enter** | save memo (in the memo field) |
| **Esc** | close the overlap list, cancel an input |

On the Mac use **Cmd** instead of Ctrl.

---

## Your data

- A project is **one file** (`my-thesis.jellyqda`, SQLite). Next to it are
  `originals/` (unchanged original files) and `exports/`.
- **Every action is saved immediately.** **Save** (Ctrl+S) additionally
  writes the file to disk and creates a backup.
- **Backups:** in the app with "Save", "Create backup" in the export menu and
  automatically every 25 actions, as a ZIP in `jellyqda-backups/` *outside* the project
  folder. The last 10 are kept. In R you name the folder: `qda_backup("../backups")`, or
  `qda_open(..., backup_dir = "../backups")` for automatic ones.
- **Audit trail:** every action is recorded with a time stamp
  (`qda_export("audit", "exports")`), handy for the methods section.
- jellyqda makes **no network connection**; the app only runs on
  `127.0.0.1` (your own computer). The tests check this.
- **Interview data do not belong in git:** the `.gitignore` excludes
  `*.jellyqda`, `originals/`, `exports/` and backups.

---

## Without the app: as an R script

Everything the app can do also works as R code, handy for reproducible
analyses. A commented template is in
[`inst/examples/jellyqda-template.R`](https://github.com/thedivingshellyfish/jellyqda/blob/main/inst/examples/jellyqda-template.R)
(German: [`jellyqda-vorlage.R`](https://github.com/thedivingshellyfish/jellyqda/blob/main/inst/examples/jellyqda-vorlage.R)); an
introduction is in the vignette: `vignette("jellyqda")`.

```r
library(jellyqda)
qda_open("my-thesis.jellyqda")
qda_import(c("interview_01.docx", "interview_02.txt"), segments = "speaker")
qda_code_add("Career path"); qda_code_add("SME", parent = "Career path")
qda_code(source = 1, segment = 3, code = "SME", memo = "5 years in an SME")   # whole segment
qda_code(source = 1, start = 120, end = 340, code = "Career path")          # character range
qda_coding_recode(2, "SME")                      # re-code (e.g. to a subcode)
qda_code_set_color("Career path", "#E69F00")     # colour of the whole code family
qda_code_guide("SME", definition = "...", rule = "...")   # coding guideline
qda_autocode("colleague", code = "Team climate", scope = "segment")
qda_words(n = 30); qda_kwic("family"); qda_case_matrix("role")
qda_memo_add("Only code explicit statements", code = "SME", title = "Coding rule")
qda_segments("SME")      # all passages of a code (table)
qda_matrix()             # codes × documents
qda_stats()              # progress: how much is coded?
qda_intercoder_copy("coder_b.jellyqda")           # blind copy for a second coder
qda_intercoder("coder_b.jellyqda")                # kappa, alpha, agreement per code
qda_intercoder_diff("coder_b.jellyqda")           # disagreements for the consensus talk
qda_cooccurrence()                                # which codes occur together
qda_plot_network(file = "network.svg")            # graphics as SVG (also: _cooccurrence, _portrait)
qda_export_qdpx("project.qdpx")                   # REFI-QDA file for MAXQDA, ATLAS.ti, NVivo, QualCoder
qda_language("en")       # language of app and report ("en" or "de")
qda_export("all", "exports")                      # CSV/Excel/Word/HTML into exports/
qda_backup("backups")
```

All functions: [Wiki: R functions](https://github.com/thedivingshellyfish/jellyqda/blob/main/docs/wiki/R-functions.md) or `?qda_code` etc. in R.

---

## For developers

<details>
<summary><b>Project structure</b></summary>

```
jellyqda/
├── DESCRIPTION / LICENSE / CITATION   # package metadata (MIT)
├── install_jellyqda.R                 # installation script (see above)
├── R/                                 # R code, one file per topic:
│   ├── open.R / schema.R / utils.R    #   open projects, database schema, helpers
│   ├── import.R / sources.R           #   import + freezing, documents + variables
│   ├── import_survey.R                #   survey import (CSV / Excel)
│   ├── segments.R                     #   segments (rules, split, merge)
│   ├── codes.R / coding.R / memos.R   #   code system, codings, memos (4 kinds)
│   ├── render.R / view.R              #   text with marks as HTML (app, report, viewer)
│   ├── history.R / undo.R / events.R  #   undo/redo, audit trail
│   ├── summary.R / stats.R            #   summary grid, statistics, matrix
│   ├── analysis.R / stopwords.R       #   guideline, merging, auto-coding, Mayring, words, KWIC, case comparison; stop words (EN/DE)
│   ├── intercoder*.R                  #   intercoder agreement, one file per function (overview: intercoder_stats.R)
│   ├── report_intercoder.R            #   report section "Intercoder agreement"
│   ├── units.R                        #   units of analysis (shared by intercoder, co-occurrence, portraits)
│   ├── cooccurrence.R / portrait.R    #   data of the graphics
│   ├── query.R                        #   queries: codes with AND / OR / NOT
│   ├── plot_svg.R + plot_*.R          #   graphics as SVG (heatmap, network, portraits)
│   ├── report_visuals.R               #   report sections with the graphics
│   ├── export_qdpx.R                  #   REFI-QDA export (.qdpx)
│   ├── export.R / backup.R            #   export + HTML report, ZIP backups
│   ├── app.R / app_ui.R / app_helpers.R #   shiny app qda_app(): entry point, UI, helpers
│   ├── app_server.R + app_server_*.R  #   app server, one file per topic (documents, codes, memos ...)
│   ├── i18n.R / i18n_catalog_*.R      #   language (English/German) + English translations
│   └── addins.R                       #   RStudio addins (backup, statistics)
├── inst/app/www/css/ + js/           # look + browser logic of the app, numbered files (overview: README.md there)
├── inst/extdata/                      # short example files (fictional, English; README there)
├── inst/examples/                     # commented templates (English + German)
├── vignettes/                         # introduction
├── tests/testthat/                    # tests (testthat 3), one file per topic
├── data-raw/                          # scripts that generate inst/extdata/ and the demo transcripts
├── demo/                              # fictional demo transcripts + demo scripts (README there)
├── dev/                               # developer tools: stress test (+ results), website checks (dev/website/), code maps (dev/depmap/)
└── docs/                              # screenshots + wiki (English; German in de/)
```

**Architecture in one paragraph:** one SQLite file per project holds
everything (tables `sources`, `codes`, `codings`, `memos`, `segments`,
`summaries`, `events`, see `R/schema.R`). On import the text is frozen into
`sources.frozen_text`; codings, passage memos and segments are 1-based
character positions in this text. The `qda_*()` functions only read and write
this database and return tibbles; the app is a thin layer on top. Every change
is stored with a before/after snapshot in `events`; audit-trail export, undo
and redo are built from it. The most important rule (tested): the text shown in
the browser is identical to the frozen text **character by character**,
otherwise marks would be stored at the wrong place.

**Code maps:** one interactive map per project, rebuilt on every push: the
[R package](https://thedivingshellyfish.github.io/jellyqda/architecture/)
(which file calls which, tests, wiki pages, the whole package tree), the website
and the assistant, converter, drift & play and demo. Every file links to GitHub;
each map has "Start here" and "Where do I change what?":
[all code maps](https://thedivingshellyfish.github.io/jellyqda/maps/)
(generator in `dev/depmap/`).
</details>

<details>
<summary><b>Customising the look and the texts</b></summary>

| What | Where |
|---|---|
| colours, fonts, spacing, dark mode | `inst/app/www/css/` (files 01–12; dark mode palette as CSS variables in `07-dark-mode.css`) |
| behaviour in the browser (marking, clicks, shortcuts, popover, layout) | `inst/app/www/js/` (files 01–21, overview in `inst/app/www/README.md`) |
| main colour + font size | `bslib::bs_theme(primary = "#2c6fbb", font_scale = 0.82)` in `.jellyqda_ui()` (`R/app_ui.R`) |
| labels | German in the code as `.t("…")` (`R/app_*.R`, `R/export.R`), English in `R/i18n_catalog_*.R`; a test checks that every label is translated |
| icons in server-generated HTML | `<i class="fa-solid fa-NAME">`, add the name to `.jq_icon_names()` (a test checks this) |
| code colours | in the app when creating codes, or `qda_code_add(color = "#...")` |

After changes: reinstall the package (`devtools::install()`) and restart R.
</details>

<details>
<summary><b>Tests & development</b></summary>

```r
pkgload::load_all(".")          # load the development version
testthat::test_local(".")       # all tests (incl. the offline guarantee and translations)
```

Fictional example interviews (10, 30, 60 and 120 minutes, with time stamps)
are in `demo/`, good for trying out import, segments and coding.

`R CMD check --as-cran` runs on every push (GitHub Actions). R code must stay
ASCII (umlauts as `ä` etc.); code comments are in English. See
`CONTRIBUTING.md`.

**How do we know that it is right, and what are the known limits?** See
[VALIDITY.md](https://github.com/thedivingshellyfish/jellyqda/blob/main/VALIDITY.md). Releases and handover:
[MAINTAINING.md](https://github.com/thedivingshellyfish/jellyqda/blob/main/MAINTAINING.md).
</details>

---

## How jellyqda came about

I am writing my master's thesis and could not find a QDA tool that fits my
needs. The idea of an R-based tool, inspired by [RQDA](https://cran.r-project.org/package=RQDA), stayed with me –
and became jellyqda. What matters to me:

- **Digital self-determination and data sovereignty:** interviews are sensitive.
  jellyqda runs entirely on your own computer – no cloud, no account, no licence
  fees.
- **Real platform independence:** built on R, jellyqda runs on Linux, BSD and
  other Unix systems, macOS and Windows.
- **Teaching and learning:** qualitative research deserves tools that are open
  and transparent and help people learn – from the coding guideline to a record
  of every step.
- **Learning to code myself:** with jellyqda I am learning to program and want
  to really understand the code. That is also how
  [jellyqda drift & play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/) came about.

### Developed with AI assistance – openly

jellyqda is developed with AI assistance: with **Claude** (Anthropic) and
**Mistral Vibe**. Ideas, requirements from research practice and the decisions
are mine; I read and test the changes before I merge them, and more than 300
automated tests run on every change.

**Traceable in the commits:** commits that Claude co-wrote carry "Claude" as
author or a `Co-Authored-By` line. So far this is not complete: earlier versions
(up to 0.9.2), the first versions of the converter, the assistant and drift &
play, and the work with Mistral Vibe are not marked one by one. One commit of the
demo is by **Codex** (OpenAI) and says so. From now on,
every AI contribution is named in its commit (see [CONTRIBUTING.md](https://github.com/thedivingshellyfish/jellyqda/blob/main/CONTRIBUTING.md)).

### Thank you

A big thank you to my co-developers of the month: **Claude** – affectionately
*Klaus* – and **Vibe** – *Vibi* for short. Klaus thought along tirelessly, wrote
tests, tracked down bugs (his own included) and never lost patience when I asked
for the fifth time how a branch gets into `main`. Vibi jumped in with speed and
fresh ideas when things got tricky. Without you, jellyqda would not be where it
is today – and I would have learned a lot less. 🪼

---

## Licence & citation

MIT licence, see [LICENSE](https://github.com/thedivingshellyfish/jellyqda/blob/main/LICENSE). Free to use, change and share.
(`LICENSE` holds the full MIT text so that GitHub shows the licence. CRAN wants
a two-line stub there instead; `bash dev/cran-build.sh` builds the CRAN tarball
with the stub from `dev/cran/LICENSE`. That is also why `R CMD check` on the
repository itself notes "License stub is invalid DCF": expected, not a fault.)
If you use jellyqda in academic work, please cite it:
`citation("jellyqda")` (see [CITATION](https://github.com/thedivingshellyfish/jellyqda/blob/main/inst/CITATION)), or use the DOI
[10.5281/zenodo.24657122](https://doi.org/10.5281/zenodo.24657122), which always
points to the latest version (each release since 0.10.0 also has its own DOI on
Zenodo; for a development version, name this DOI and the version number).
GitHub shows a ready-made reference under "Cite this repository" (from
[CITATION.cff](https://github.com/thedivingshellyfish/jellyqda/blob/main/CITATION.cff)).

> Pröhl, S. (2026). *jellyqda: RStudio-Native, Fully Offline Coding of Interview
> Transcripts* (Version 0.11.0) [R package]. Zenodo.
> https://doi.org/10.5281/zenodo.24657122

Working with the development version? Then give the version that
`packageVersion("jellyqda")` shows (e.g. 0.11.0.9036); `citation("jellyqda")`
does this for you.
