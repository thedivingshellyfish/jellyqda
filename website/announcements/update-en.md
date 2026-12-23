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
**New development version 0.11.0.9025 (23 December 2026)** with important fixes:
backups stay intact when a second window is saving at the same time, and none
replaces another one. Since 0.11.0.9024 a failed backup no longer pushes out a good one, and a survey imported again with
a key list no longer adds everybody twice. Since 0.11.0.9022 every change is
saved together with its entry in the audit trail, so undo always knows it. Since 0.11.0.9021: very long codings no longer stop the export and closing, a merge shows different
coding guides, and the backup from before it is kept. Since 0.11.0.9020: a prepared project file can no longer run code in the app and the report, and
projects with the same file name no longer delete each other's backups. Since
0.11.0.9019 pseudonymisation leaves no names that run over a line break or stand
in the file name. **Please update, also from 0.11.0.** If you replaced names at
import, please search existing projects for parts of names (only "Schmidt").
0.11.0 is under review
at CRAN. To update, restart R
(RStudio: *Session → Restart R*) and run

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Afterwards `packageVersion("jellyqda")` shows 0.11.0.9025 or higher. If it still
shows an older number, try again a few hours later.

What changed: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
