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
**New development version 0.11.0.9028 (24 December 2026). Please update, also from
0.11.0.** The most important fixes since 0.11.0:

- **Surveys:** jellyqda says before the import when a newer export would add people
  twice, and can skip them.
- **Backups:** none pushes out or replaces a good one any more, also when the disk
  is full or a second window is saving at the same time.
- **Files from others:** a prepared project file can no longer run code or open a
  web address.
- **Pseudonymising:** names that run over a line break or stand in the file name no
  longer remain. If you replaced names at import, please search existing projects
  for parts of names (only "Schmidt").
- **Without a mouse:** documents, codes and hits can be opened with the keyboard, and
  text on coloured codes is easier to read.

New: jellyqda now needs R 4.2 or newer.
0.11.0 is under review at CRAN. To update, restart R
(RStudio: *Session → Restart R*) and run

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Afterwards `packageVersion("jellyqda")` shows 0.11.0.9028 or higher. If it still
shows an older number, try again a few hours later.

What changed: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
