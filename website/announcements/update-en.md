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
**New development version 0.12.0.9002 (30 December 2026). Please update if you compare the
speakers of group interviews.**

- **One case per speaker, made with 0.12.0.9000 or 0.12.0.9001?** Paragraphs after "??:",
  "int.:" or "Voice from the back:" could go to the wrong person, with 0.12.0.9000 also after
  "Interviewer\*in:" or "[Person B]:". If your transcript has such labels, delete these cases
  after the update, make them again and repeat comparisons by case.
- **Do the cases have variables of their own or a description?** Then do not delete them, or
  these are gone: take the wrong passages out with ×. This was missing here before.
- **Made with 0.12.0 or older?** Paragraphs without a label were missing. After the update,
  click the button again and repeat the comparisons.
- Your codings and texts are not affected. jellyqda now says which paragraphs are in no case
  and in which segments several people speak.
- Summary grid, code matrix and "words in context" work with the keyboard
- A new blind copy is no longer damaged after a crash

Coming from 0.11.0 or older? 0.12.0 also made the app, pseudonymising and backups safer.

<details>
<summary>How to update</summary>

Restart R (RStudio: *Session → Restart R*), then run:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda needs R 4.2 or newer. Afterwards `packageVersion("jellyqda")` shows 0.12.0.9002.
If it is still an older number, try again a few hours later.

</details>

Names replaced at import, a case variable called `id`, or your own R scripts? Then please
read [what to check after the update](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
