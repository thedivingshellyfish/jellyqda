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
**New development version 0.12.0.9000 (30 December 2026). Please update if you compare the
speakers of group interviews.**

- **One case per speaker** left out paragraphs without a label, so comparisons by case could
  count too little. After the update, click the button again and make the comparisons again.
  Your codings are not affected.
- Summary grid, code matrix and "words in context" work with the keyboard
- A new blind copy is no longer damaged after a crash
- Importing a survey says if the original file is missing

Coming from 0.11.0 or older? 0.12.0 also made the app, pseudonymising and backups safer.

<details>
<summary>How to update</summary>

Restart R (RStudio: *Session → Restart R*), then run:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda needs R 4.2 or newer. Afterwards `packageVersion("jellyqda")` shows 0.12.0.9000.
If it is still an older number, try again a few hours later.

</details>

Names replaced at import, a case variable called `id`, or your own R scripts? Then please
read [what to check after the update](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
