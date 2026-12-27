<!--
Announcement above the hero of the English landing page (/jellyqda/).

Write the text below this comment in Markdown. When the website is built
(on every push to main), Hugo checks this file
(website/layouts/_partials/home/announcement.html): if there is text outside
this comment, it is shown as a box above the hero; if there is none, nothing
is shown. Change website/announcements/update-de.md
(German page) together with this file.

Example to copy below this comment (only the text between the lines):

-----
**New version 0.12.0 (DATE).** Please update jellyqda: restart R
(RStudio: *Session → Restart R*) and run

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

What changed: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
-----
-->
**New development version 0.11.0.9037 (27 December 2026). Please update, also from
0.11.0 and 0.10.0.** The most important fixes since 0.11.0:

- **Other websites:** with shiny before 1.16.0, a page in another tab could read the
  running app. jellyqda now refuses this itself. In RStudio Server, only shiny
  1.16.1 or newer helps.
- **Files from others:** a prepared project file can no longer run code or open a
  web address.
- **Cases:** a case variable called `id` made jellyqda count codings for the wrong
  case. If you have one (also `name`, `description`, `documents`, `passages` or
  `sources`), please make case comparisons, reports and QDPX exports again.
- **Pseudonymising:** names that run over a line break or stand in the file name no
  longer remain. The list no longer switches itself off when you click EN/DE or
  "Reset layout", and the dialog keeps its ticks when you open it again. If you
  replaced names at import, please search existing projects and the folder
  `originals/` for names and parts of names (only "Schmidt").
- **Saving:** text you have started in summaries, memos, comments and the coding
  guideline is no longer lost. Ctrl+S saves it, and now the red X does, too.
- **Backups:** projects with the same file name in neighbouring folders no longer
  delete each other's backups, and no unfinished one replaces a good one.
- **R scripts, please adjust them:** `qda_export()`, `qda_export_qdpx()`, `qda_backup()`
  and `qda_rescue()` now need to be told where to write, e.g. `qda_export("all", "exports")`.
  Automatic backups in scripts, and those before `qda_merge()`, need a folder:
  `qda_open("study.jellyqda", backup_dir = "../backups")`. CRAN requires this. New: if
  this folder cannot be written to, jellyqda stops instead of quietly taking another
  one. The app makes its backups as before.
- **The same words:** what you write on a coding is called a comment everywhere; a memo
  is a text of its own.
- **Finding places:** a click on a coding or a memo shows the place at once, also in
  another document.
- **Umlauts:** codes, cases and variables that look the same count as one. If a name
  is listed twice in yours, please run kappa and case comparisons again.

jellyqda now needs R 4.2 or newer. CRAN asked for changes to 0.11.0;
they are in this version and go to CRAN with 0.12.0.
To update, restart R (RStudio: *Session → Restart R*) and run

    install.packages(c("shiny", "jellyqda"),
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Afterwards `packageVersion("jellyqda")` shows 0.11.0.9037 or higher. If it still
shows an older number, try again a few hours later.

What changed: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
