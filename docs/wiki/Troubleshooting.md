> 🌐 **English** · [Deutsch](de/Hilfe-bei-Problemen.md)

# Troubleshooting

### The installation stops: "No connection to the package server"

Check the internet connection; at university possibly proxy or VPN. Try
another server:

```r
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cran.r-project.org"), dependencies = TRUE)
```

### "These packages could not be installed: pdftools …" (Linux)

System libraries are missing. The installation script shows the right
command; for Ubuntu/Debian in a **terminal**:

```bash
sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev
```

### New functions are missing after an update

An old version is still loaded. In RStudio **Session → Restart R**, then
`library(jellyqda)`. The installation script shows under *[4/5]* whether
everything is there.

### "No jellyqda project is open"

Call `qda_open("file.jellyqda")` before `qda_app()` or other functions.

### The app does not open / empty window

The address is in the R console (`jellyqda app (local, offline): http://127.0.0.1:…`);
simply open it in the browser. Is an old app still running? `Esc` in the
console, then start again.

### The app is in the wrong language

Click **DE / EN** in the toolbar, or start it with `qda_app(lang = "en")`.
The browser remembers your choice; `qda_language("en")` sets it for the
whole R session (also for exported reports).

### The R console does not respond any more

While the app runs, the console is busy. Quit the app: red **X** in the app
or `Esc` in the console.

### A PDF shows hardly any text (warning on import)

The PDF is probably a scan without a text layer. Convert it into a
searchable PDF or `.txt` with OCR software (e.g. Tesseract) first and import
it again.

### Umlauts or accents look wrong

`.txt` files are detected automatically (UTF-8, Latin-1 …). If something
still goes wrong: save the file as **UTF-8** in an editor and import it again
(texts already imported do not change).

### I deleted something by accident

**Ctrl+Z** or `qda_undo()`, even after a restart. If necessary, unzip a
backup from `jellyqda-backups/`.

### "The project file was deleted, moved or replaced by another file"

The `.jellyqda` file disappeared while jellyqda had it open, e.g. deleted in
the file manager or moved by a cloud sync (OneDrive, Dropbox, iCloud) – or a
cloud sync put another version in its place under the same name. From then on
nothing is saved. jellyqda can still read the whole open project: in the app
click **Rescue project** in the dialog, in R run `qda_rescue("new-folder/thesis.jellyqda")`
and choose the new place yourself. The app writes a new file next to the old one
("… (rescued).jellyqda"). Both continue in the new file; a file that replaced it is left as it is. If the new file is in another
folder, jellyqda copies the original files of the documents (`originals/`) along
and names those it can no longer find. If that folder already holds an original with
the same name from another project, jellyqda stops and asks for another folder. After the rescue the app
shows where the project is now (if the folder was gone or write-protected: in your home
folder). What you were just writing, e.g. a memo, is saved in it; what cannot be saved is
shown in the message (*new in 0.11.0.9032*). An active list of pseudonyms stays active
(*new in 0.11.0.9033*; if you rescued a project with an older version while a list
was active and imported documents afterwards, please search them for names).
Do not close the app or R before that. On Windows this rarely happens: an open file usually cannot be
deleted or replaced there. *New in 0.11.0.9007; a replaced file is noticed
since 0.11.0.9008.*

### Code matrix, summary grid or "All Codings" stay empty (0.11.0)

A bug in version 0.11.0: these panels start collapsed and stay empty when
opened. Open the panel, then reload the page (browser reload, in RStudio
the refresh button of the viewer); the panel stays open and is filled.
Fixed in the development version and in 0.12.0: `packageVersion("jellyqda")`
shows which one you have.

### The layout is messed up

At the top **Export ▾ → Reset layout**. What you are just writing is saved first
(*new in 0.11.0.9033*).

### "Invalid icon" when starting the app

Happened with older shiny versions (e.g. from the Ubuntu/Debian package
sources). Fixed since jellyqda 0.5.0; otherwise `install.packages("shiny")`.

### Found a bug?

Please open an issue: <https://github.com/thedivingshellyfish/jellyqda/issues>.
Helpful: what you did, the error message, `sessionInfo()`.
**Do not attach real interview data.**
