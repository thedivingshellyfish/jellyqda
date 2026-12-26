# Browser test: does typed text survive?

`typing.js` starts the app on a small invented project, types in a real browser
(Playwright, Chromium), saves, goes on typing and then reads the project file.
testthat has no browser, and several bugs that lost text happened between browser and
server only (F-20, ST-53 to ST-78, EN-47 to EN-50).

Run it after every change to `inst/app/www/js/08-display.js`, `13-memo-panel.js`,
`17-language.js`, `21-drafts.js` or the places in `R/app_server_*.R` that save texts or open a dialog. It needs R with the package's
dependencies, `pkgload`, python3, Node.js and Playwright with Chromium. About two and a half minutes:

```sh
node dev/browser-test/typing.js
```

Only some checks (a word of their name), or another version of jellyqda:

```sh
node dev/browser-test/typing.js ST-60 ST-65
ROOT=/path/to/older/version node dev/browser-test/typing.js
```

GitHub Actions does not run it. A new check is one entry in `CHECKS`.
