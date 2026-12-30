# =============================================================================
# install_jellyqda.R -- installs (or updates) jellyqda incl. everything the
# app needs. Works in the plain R console and in RStudio, on Linux, macOS
# and Windows. Needs internet once; jellyqda itself then runs offline.
#
# USAGE
#   a) straight from GitHub (latest version of branch "main"):
#        source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")
#
#   b) this file downloaded / opened in RStudio: click "Source"
#      (or in the console: source("install_jellyqda.R"))
#
#   c) settings BEFORE source(...), all optional:
#        options(jellyqda.install.ref  = "jellyqda-v4")      # other branch/tag
#        options(jellyqda.install.path = "~/Downloads/jellyqda-v4.1.zip")
#                                       # install from a local .zip or folder
#        options(jellyqda.install.start_app = TRUE)          # start app afterwards
#        options(jellyqda.install.url = "https://.../x.zip") # any zip URL (e.g. a fork)
#        options(jellyqda.install.binaries = FALSE)          # Linux: build from source
#
# WHAT IT DOES
#   1. checks the R version (>= 4.2)
#   2. installs missing packages from CRAN (only missing ones); on Ubuntu,
#      Debian and relatives (Pop!_OS, Mint …) as ready-made Linux packages
#      from the Posit Public Package Manager, so nothing has to be compiled
#   3. installs jellyqda from GitHub or from a local zip/folder
#   4. checks that the installation is complete (app files, functions)
#   5. prints the next steps
# Nothing is deleted, no project files (*.jellyqda) are touched.
# =============================================================================

local({

  # --- settings ----------------------------------------------------------------
  repo      <- "thedivingshellyfish/jellyqda"
  ref       <- getOption("jellyqda.install.ref", "main")
  path      <- getOption("jellyqda.install.path", NULL)
  start_app <- isTRUE(getOption("jellyqda.install.start_app", FALSE))
  zip_url   <- getOption("jellyqda.install.url", NULL)

  # packages jellyqda needs (Imports in DESCRIPTION, incl. the app packages
  # shiny & co) -- the script installs jellyqda itself without resolving
  # dependencies, so this list must hold all of them
  needed <- c("DBI", "RSQLite", "digest", "fs", "htmltools", "jsonlite", "officer",
              "pdftools", "readr", "stringi", "tibble", "zip",
              "shiny", "bslib", "fontawesome",   # the app
              "readxl", "writexl")   # Excel import (survey, pseudonym lists) and export

  # --- small helpers ---------------------------------------------------------
  # messages in German on German systems, otherwise in English
  de_ui <- grepl("^de", c(Sys.getenv("LANGUAGE"), Sys.getenv("LANG"),
                          tryCatch(Sys.getlocale("LC_COLLATE"), error = function(e) ""))[1]) ||
    grepl("German", tryCatch(Sys.getlocale("LC_COLLATE"), error = function(e) ""))
  if (!is.null(getOption("jellyqda.lang"))) de_ui <- identical(getOption("jellyqda.lang"), "de")
  tx <- function(de, en) if (de_ui) de else en
  `%||%` <- function(a, b) if (is.null(a)) b else a
  step <- function(i, txt) cat(sprintf("\n[%d/5] %s\n", i, txt))
  ok   <- function(txt) cat("   OK  ", txt, "\n")
  info <- function(txt) cat("   ..  ", txt, "\n")
  fail <- function(txt) stop(paste0("\n\n   ", tx("FEHLER", "ERROR"), ": ", txt, "\n"), call. = FALSE)

  # packages that need system libraries when built from source (Linux):
  # pdftools (poppler), officer -> ragg/systemfonts/textshaping (fonts, images),
  # shiny -> bslib -> sass -> fs (cmake, libuv), httpuv (zlib), xml2, curl, openssl
  needs_syslibs <- c("pdftools", "qpdf", "officer", "xml2", "curl", "openssl",
                     "systemfonts", "textshaping", "ragg", "gdtools", "fs", "sass",
                     "httpuv", "bslib", "shiny", "stringi")

  # hints for system libraries. The Debian/Ubuntu list is what the R package
  # manager pak reports for jellyqda and the app packages (compiled from source).
  sys_hint <- function(pkgs) {
    os <- Sys.info()[["sysname"]]
    msg <- c(tx("   Einige Pakete brauchen Systembibliotheken: ", "   Some packages need system libraries: "),
             paste0(tx("   (betrifft: ", "   (concerns: "), paste(pkgs, collapse = ", "), ")"))
    if (os == "Linux") {
      id <- tryCatch(tolower(paste(readLines("/etc/os-release"), collapse = " ")),
                     error = function(e) "")
      cmd <- if (grepl("ubuntu|debian|mint|pop", id)) {
        paste("sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev",
              "libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev",
              "libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev")
      } else if (grepl("fedora|rhel|centos|rocky|alma", id)) {
        paste("sudo dnf install cmake poppler-cpp-devel libxml2-devel openssl-devel libcurl-devel",
              "fontconfig-devel freetype-devel harfbuzz-devel fribidi-devel libpng-devel",
              "libjpeg-turbo-devel libtiff-devel libwebp-devel libuv-devel zlib-devel libicu-devel")
      } else if (grepl("arch|manjaro", id)) {
        paste("sudo pacman -S --needed base-devel cmake poppler libxml2 openssl curl fontconfig",
              "freetype2 harfbuzz fribidi libpng libjpeg-turbo libtiff libwebp libuv zlib icu")
      } else if (grepl("suse", id)) {
        paste("sudo zypper install cmake poppler-devel libxml2-devel libopenssl-devel libcurl-devel",
              "fontconfig-devel freetype2-devel harfbuzz-devel fribidi-devel libpng16-devel",
              "libjpeg8-devel libtiff-devel libwebp-devel libuv-devel zlib-devel libicu-devel")
      } else tx("Paketmanager: die -dev/-devel Pakete von poppler-cpp, libxml2, openssl, curl, fontconfig, freetype, harfbuzz, fribidi, png, jpeg, tiff, webp, libuv, zlib, icu sowie cmake",
                "package manager: the -dev/-devel packages of poppler-cpp, libxml2, openssl, curl, fontconfig, freetype, harfbuzz, fribidi, png, jpeg, tiff, webp, libuv, zlib, icu, and cmake")
      msg <- c(msg, tx("   Im Terminal (nicht in R) ausfuehren, dann dieses Skript erneut starten:", "   Run in a terminal (not in R), then start this script again:"),
               paste0("     ", cmd))
    } else if (os == "Darwin") {
      msg <- c(msg, tx("   Im Terminal: brew install poppler   (Homebrew: https://brew.sh)", "   In a terminal: brew install poppler   (Homebrew: https://brew.sh)"),
               tx("   dann dieses Skript erneut starten.", "   then start this script again."))
    } else {
      msg <- c(msg, tx("   Unter Windows gibt es fertige Pakete -- bitte R aktualisieren", "   On Windows there are ready-made packages -- please update R"),
               tx("   (https://cran.r-project.org) und das Skript erneut starten.", "   (https://cran.r-project.org) and start the script again."))
    }
    cat(paste(msg, collapse = "\n"), "\n")
  }

  cat("=====================================================\n")
  cat(" jellyqda -- Installation\n")
  cat("=====================================================\n")

  # --- 1. R version ------------------------------------------------------------
  step(1, tx("R-Version pruefen", "Check the R version"))
  if (getRversion() < "4.2.0") {
    fail(sprintf(tx("jellyqda braucht R >= 4.2 (installiert: %s). Bitte R aktualisieren: https://cran.r-project.org", "jellyqda needs R >= 4.2 (installed: %s). Please update R: https://cran.r-project.org"),
                 getRversion()))
  }
  ok(sprintf("R %s", getRversion()))
  if (identical(getOption("repos")[["CRAN"]], "@CRAN@") || is.null(getOption("repos")[["CRAN"]])) {
    options(repos = c(CRAN = "https://cloud.r-project.org"))
  }

  # --- 2. missing packages from CRAN ----------------------------------------------
  step(2, tx("Benoetigte Pakete pruefen", "Check the required packages"))

  # Linux: R builds CRAN packages from source, which needs many system
  # libraries and takes long. For Ubuntu, Debian and their relatives (Pop!_OS,
  # Mint, …) the Posit Public Package Manager has the same CRAN packages ready
  # made: use it for this installation if it serves the system's release.
  # Only for this script: the repository settings are restored at the end.
  old_opts <- options("repos", "HTTPUserAgent")
  on.exit(options(old_opts), add = TRUE)
  if (Sys.info()[["sysname"]] == "Linux" && R.version$arch == "x86_64" &&
      isTRUE(getOption("jellyqda.install.binaries", TRUE))) {
    os_release <- tryCatch(readLines("/etc/os-release", warn = FALSE), error = function(e) character())
    os_release_value <- function(key) {
      x <- grep(paste0("^", key, "="), os_release, value = TRUE)
      if (length(x)) gsub('^[^=]*=|"', "", x[1]) else ""
    }
    code <- os_release_value("UBUNTU_CODENAME")   # Pop!_OS, Mint … name their Ubuntu base
    if (!nzchar(code)) code <- os_release_value("VERSION_CODENAME")
    family <- tolower(paste(os_release_value("ID"), os_release_value("ID_LIKE")))
    if (nzchar(code) && grepl("ubuntu|debian", family)) {
      ppm <- sprintf("https://packagemanager.posit.co/cran/__linux__/%s/latest", code)
      probe <- function(u) tryCatch({
        con <- url(u); on.exit(close(con))
        length(readLines(con, n = 1, warn = FALSE)) == 1
      }, error = function(e) FALSE, warning = function(w) FALSE)
      if (probe(paste0(ppm, "/src/contrib/PACKAGES"))) {
        options(repos = c(CRAN = ppm),
                # the package manager hands out binaries when it sees R's version
                HTTPUserAgent = sprintf("R/%s R (%s)", getRversion(),
                                        paste(getRversion(), R.version$platform, R.version$arch, R.version$os)))
        ok(sprintf(tx("fertige Linux-Pakete (Posit Package Manager, %s) -- ohne Kompilieren",
                      "ready-made Linux packages (Posit Package Manager, %s) -- no compiling"), code))
      }
    }
  }
  have <- rownames(utils::installed.packages())
  missing <- setdiff(needed, have)
  # too old for jellyqda, or with a known security problem: update as well (OS-9, OC-8)
  oldest <- c(shiny = "1.16.1")
  for (pkg in intersect(names(oldest), have)) {
    if (utils::packageVersion(pkg) < oldest[[pkg]]) missing <- c(missing, pkg)
  }
  if (length(missing) == 0) {
    ok(tx("alle Pakete vorhanden", "all packages available"))
  } else {
    info(sprintf(tx("installiere %d Paket(e): %s", "installing %d package(s): %s"), length(missing), paste(missing, collapse = ", ")))
    # is the package repository reachable at all? (otherwise the reason is
    # the network, not missing system libraries)
    avail <- tryCatch(suppressWarnings(rownames(utils::available.packages())),
                      error = function(e) character())
    if (length(avail) == 0) {
      fail(paste0(tx("Keine Verbindung zum Paket-Server (", "No connection to the package server ("), getOption("repos")[["CRAN"]], ").
",
                  tx("   Internetverbindung pruefen (ggf. Proxy/VPN/Firewall der Uni) und erneut versuchen.
", "   Check the internet connection (proxy/VPN/university firewall?) and try again.
"),
                  tx("   Anderer Server: options(repos = c(CRAN = \"https://cran.r-project.org\")) vor source(...).", "   Other server: options(repos = c(CRAN = \"https://cran.r-project.org\")) before source(...).")))
    }
    gone <- setdiff(missing, avail)
    if (length(gone) > 0) {
      fail(sprintf(tx("Auf dem Paket-Server nicht verfuegbar: %s (R %s zu alt/neu?). Bitte R aktualisieren.", "Not available on the package server: %s (R %s too old/new?). Please update R."),
                   paste(gone, collapse = ", "), getRversion()))
    }
    info(tx("(das kann beim ersten Mal einige Minuten dauern)", "(this can take a few minutes the first time)"))
    utils::install.packages(missing)
    still <- missing[!vapply(missing, requireNamespace, logical(1), quietly = TRUE)]
    if (length(still) > 0) {
      # on Linux a failed package is almost always a missing system library
      # (often of a dependency, e.g. fs for shiny), so always show the hint there
      if (Sys.info()[["sysname"]] == "Linux" || length(intersect(still, needs_syslibs)) > 0) sys_hint(still)
      fail(sprintf(tx("Diese Pakete konnten nicht installiert werden: %s\n   (Details stehen in den Meldungen darueber.)", "These packages could not be installed: %s\n   (details in the messages above.)"),
                   paste(still, collapse = ", ")))
    }
    ok(tx("Pakete installiert", "packages installed"))
  }

  # --- 3. get + install jellyqda ---------------------------------------------------
  step(3, tx("jellyqda installieren", "Install jellyqda"))
  work_dir <- tempfile("jellyqda-install-")
  dir.create(work_dir)
  on.exit(unlink(work_dir, recursive = TRUE), add = TRUE)

  if (!is.null(path)) {
    path <- normalizePath(path.expand(path), mustWork = FALSE)
    if (!file.exists(path)) fail(sprintf(tx("Datei/Ordner nicht gefunden: %s", "File/folder not found: %s"), path))
    if (dir.exists(path)) {
      src <- path
      info(sprintf(tx("aus lokalem Ordner: %s", "from local folder: %s"), path))
    } else {
      info(sprintf(tx("aus lokaler ZIP-Datei: %s", "from local ZIP file: %s"), path))
      utils::unzip(path, exdir = work_dir)
      src <- NULL
    }
  } else {
    url <- zip_url %||% sprintf("https://github.com/%s/archive/refs/heads/%s.zip", repo, ref)
    info(if (is.null(zip_url)) sprintf(tx("von GitHub: %s (Branch '%s')", "from GitHub: %s (branch '%s')"), repo, ref) else sprintf(tx("von %s", "from %s"), url))
    zipfile <- file.path(work_dir, "jellyqda.zip")
    got <- tryCatch({
      utils::download.file(url, zipfile, mode = "wb", quiet = TRUE); TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (!got && is.null(zip_url)) {   # maybe a tag instead of a branch
      url <- sprintf("https://github.com/%s/archive/refs/tags/%s.zip", repo, ref)
      got <- tryCatch({
        utils::download.file(url, zipfile, mode = "wb", quiet = TRUE); TRUE
      }, error = function(e) FALSE, warning = function(w) FALSE)
    }
    if (!got) fail(sprintf(tx("Download fehlgeschlagen (%s). Internet/Branch-Name pruefen.", "Download failed (%s). Check the internet connection/branch name."), url))
    utils::unzip(zipfile, exdir = work_dir)
    src <- NULL
  }
  if (is.null(src)) {   # the folder inside the zip that holds DESCRIPTION
    desc <- list.files(work_dir, pattern = "^DESCRIPTION$", recursive = TRUE, full.names = TRUE)
    desc <- desc[grepl("^Package:\\s*jellyqda\\s*$",
                       vapply(desc, function(f) readLines(f, n = 1, warn = FALSE), character(1)))]
    if (length(desc) == 0) fail(tx("Im Download/ZIP wurde kein jellyqda-Paket (DESCRIPTION) gefunden.", "No jellyqda package (DESCRIPTION) found in the download/ZIP."))
    src <- dirname(desc[which.min(nchar(desc))])
  }

  # an already loaded old version would stay in memory -> unload it first
  if ("jellyqda" %in% loadedNamespaces()) {
    if (exists("qda_close", envir = asNamespace("jellyqda"))) {
      try(suppressWarnings(jellyqda::qda_close()), silent = TRUE)
    }
    unloaded <- tryCatch({ unloadNamespace("jellyqda"); TRUE }, error = function(e) FALSE)
    if (!unloaded) {
      fail(paste(tx("Eine alte jellyqda-Version ist noch geladen.", "An old jellyqda version is still loaded."),
                 tx("Bitte R neu starten (RStudio: Session > Restart R) und das Skript erneut ausfuehren.", "Please restart R (RStudio: Session > Restart R) and run the script again.")))
    }
    info(tx("alte, geladene Version entladen", "old loaded version unloaded"))
  }
  install_result <- tryCatch({
    utils::install.packages(src, repos = NULL, type = "source", quiet = TRUE); TRUE
  }, warning = function(w) conditionMessage(w), error = function(e) conditionMessage(e))
  if (!isTRUE(install_result)) {
    fail(sprintf(tx("Installation fehlgeschlagen: %s", "Installation failed: %s"), install_result))
  }
  ok(sprintf(tx("jellyqda %s installiert", "jellyqda %s installed"), utils::packageVersion("jellyqda")))

  # --- 4. check ------------------------------------------------------------------
  step(4, tx("Installation pruefen", "Check the installation"))
  ns <- asNamespace("jellyqda")
  checks <- c(
    nzchar(system.file("app", "www", "js", "01-helpers.js", package = "jellyqda")),
    exists("qda_redo", envir = ns),
    exists("qda_segments_set", envir = ns),
    "kind" %in% names(formals(get("qda_memos", envir = ns))),
    exists("qda_language", envir = ns),
    all(vapply(c("shiny", "bslib", "fontawesome"), requireNamespace, logical(1), quietly = TRUE))
  )
  names(checks) <- if (de_ui) {
    c("App-Dateien (CSS/JS)", "R\u00fcckg\u00e4ngig/Wiederholen", "Segmente (Sprecherwechsel)",
      "Memos in vier Arten", "Englische/deutsche Oberfl\u00e4che", "App-Pakete (shiny, bslib ...)")
  } else {
    c("app files (CSS/JS)", "undo/redo", "segments (speaker turns)", "memos in four kinds",
      "English/German user interface", "app packages (shiny, bslib ...)")
  }
  for (n in names(checks)) cat(if (checks[[n]]) "   OK   " else "   --   ", n, "\n")
  if (!all(checks)) {
    cat(tx("\n   Hinweis: Einige Funktionen fehlen -- das ist eine aeltere jellyqda-Version.\n",
           "\n   Note: some functions are missing -- this is an older jellyqda version.\n"),
        tx("  Fuer die neue Version z.B. den Branch angeben:\n", "  For the new version, e.g. give the branch:\n"),
        "    options(jellyqda.install.ref = \"main\")\n",
        tx("  oder die ZIP-Datei:\n", "  or the ZIP file:\n"),
        "    options(jellyqda.install.path = \"~/Downloads/jellyqda.zip\")\n",
        tx("  und das Skript erneut ausfuehren.\n", "  and run the script again.\n"))
  }

  # --- 5. next steps -----------------------------------------------------------------
  step(5, tx("Fertig! So geht es weiter:", "Done! Next steps:"))
  cat(tx('
   library(jellyqda)
   qda_open("meinprojekt.jellyqda")   # Projekt anlegen oder oeffnen
   qda_app()                          # App im Browser starten (Esc beendet)
   qda_app(lang = "en")               # englische Oberflaeche

   Bestehende Projekte: vorher ein Backup anlegen -- qda_backup("backups")
   Hilfe: ?qda_app, ?qda_memo_add, ?qda_segments_set
\n', '
   library(jellyqda)
   qda_open("my-project.jellyqda")    # create or open a project
   qda_app()                          # start the app in the browser (Esc stops it)
   qda_app(lang = "de")               # German user interface

   Existing projects: create a backup first -- qda_backup("backups")
   Help: ?qda_app, ?qda_memo_add, ?qda_segments_set
\n'))
  if ("rstudioapi" %in% rownames(utils::installed.packages()) && rstudioapi::isAvailable()) {
    cat(tx("   Tipp (RStudio): Wenn jellyqda vorher schon geladen war, einmal\n  Session > Restart R ausfuehren.\n",
           "   Tip (RStudio): if jellyqda was loaded before, run\n  Session > Restart R once.\n"))
  }
  if (start_app) {
    library(jellyqda)
    demo <- file.path(tempdir(), "jellyqda-demo.jellyqda")
    qda_open(demo)
    if (nrow(qda_sources()) == 0) {
      qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
    }
    cat(tx("   Starte Demo-App mit einem Beispiel-Interview ...\n", "   Starting the demo app with an example interview ...\n"))
    qda_app()
  }
  invisible(TRUE)
})
