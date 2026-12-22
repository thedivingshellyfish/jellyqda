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
**New development version 0.11.0.9018 (22 December 2026)** with important fixes:
pseudonymisation at import is never skipped silently any more, merging and the
intercoder comparison tell documents with the same text apart, and the app fits
narrow windows. **If you replace names at import, please update** and check
existing projects for real names that are still in them. 0.11.0 is under review
at CRAN. To update, restart R
(RStudio: *Session → Restart R*) and run

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

What changed: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
