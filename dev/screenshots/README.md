# Screenshots by script

`shoot.js` makes some of the app screenshots in `docs/screenshots/` (English)
and `docs/screenshots/de/` (German) again, reproducibly: it starts the app on
a fresh, fictional demo project once per shot and takes the picture with
Playwright (Chromium) at 1440 × 900, 2x.

| File | What it does |
|---|---|
| `project.R` | builds the demo project from three demo transcripts (`demo/`): codes with subcodes (labels in the language of the shot), 35 codings, variables, a memo, two summaries |
| `app.R` | `Rscript dev/screenshots/app.R <en\|de> <port>`: builds the project and starts `qda_app()` |
| `shoot.js` | the list of shots (`SHOTS`) and what to click for each |

From the root of the source folder (needs R with the package's dependencies,
Node.js and Playwright with Chromium):

```bash
node dev/screenshots/shoot.js
```
```bash
node dev/screenshots/shoot.js 15 16
```
```bash
OUT=/tmp/shots LANGS=de node dev/screenshots/shoot.js
```

Made by the script so far: 01, 02 (overview, light and dark), 03 (import), 13 (codings of a
code), 15 (code matrix), 16 (summary grid), 32 (summary after Mayring), 45 (survey import). The others are
still made by hand; to add one, add an entry to `SHOTS`. The assistant tour
uses byte-equal copies of some screenshots (e.g. 16): copy them over after a
change.
