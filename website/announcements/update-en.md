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
**New version 0.12.0 (27 December 2026). Please update.**

- Safer app and project files
- More reliable pseudonymising
- Typed text and backups stay safe
- Correct case comparisons
- Fits narrow windows, works with the keyboard
- Rescue for lost projects

<details>
<summary>How to update</summary>

Restart R (RStudio: *Session → Restart R*), then run:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda needs R 4.2 or newer. If `packageVersion("jellyqda")` still shows an older
number, try again a few hours later.

</details>

Names replaced at import, a case variable called `id`, or your own R scripts? Then please
read [what to check after the update](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
