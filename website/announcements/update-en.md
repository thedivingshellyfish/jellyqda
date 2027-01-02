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
**New development version 0.12.0.9004 (2 January 2027). Please update if you search or count
words in texts from PDFs or websites, or compare the speakers of group interviews.**

- **Texts from a PDF or a website?** Search, "keyword in context" and automatic coding missed
  words and phrases that run over the end of a line, and words with invisible hyphens, without a
  hint. The word count took one word for two. After the update, please search, code and count
  again, even if you did so with 0.12.0.9003.
- **Searched for words with "ß"?** "Maße" could also find and code "Masse". Please look through
  such codings.
- **One case per speaker, made with 0.12.0 or older?** Paragraphs without a label were missing.
  After the update, click the button again and repeat the comparisons.
- **Made with a version from 0.12.0.9000 to 0.12.0.9003?** Paragraphs after labels such as
  "female voice:", "female respondent 2:", "tn 3:", "??:" or "B2?:yes" could go to the wrong
  person. If your transcript has
  some, delete these cases, make them again and repeat comparisons by case.
- **Do the cases have variables of their own or a description?** Then do not delete them, or
  these are gone: take the wrong passages out with ×.
- **Have you split segments after making cases?** Words of somebody else can still be in the
  case. Click the button again: jellyqda now names these passages, and you take them out with ×.
  It no longer says to press Ctrl+Z, which could undo your last coding.
- **Code query:** the filter works with variables such as "Stress (1 = low / 5 = high)", too.
- **Dragging codes:** a code dropped beside the code tree is no longer moved by the next thing
  you drag.
- Your texts are not affected, and no coding is lost.

Coming from 0.11.0 or older? 0.12.0 also made the app, pseudonymising and backups safer.

<details>
<summary>How to update</summary>

Restart R (RStudio: *Session → Restart R*), then run:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda needs R 4.2 or newer. Afterwards `packageVersion("jellyqda")` shows 0.12.0.9004.
If it is still an older number, try again a few hours later.

</details>

Names replaced at import, a case variable called `id`, or your own R scripts? Then please
read [what to check after the update](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
