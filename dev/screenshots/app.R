# jellyqda :: dev/screenshots/app.R -- start the app on the screenshot project
#
#   Rscript dev/screenshots/app.R <lang: en|de> <port>
#
# Started by dev/screenshots/shoot.js (from the root of the source folder);
# the project is built fresh each time (dev/screenshots/project.R).

a <- commandArgs(trailingOnly = TRUE)
lang <- if (length(a) >= 1) a[1] else "en"
port <- if (length(a) >= 2) as.integer(a[2]) else 8790L
pkgload::load_all(".", quiet = TRUE)
source(file.path("dev", "screenshots", "project.R"))
.shot_project(lang, file.path(tempfile(), "screenshots.jellyqda"))
options(jellyqda.lang = lang)
qda_app(port = port, open = FALSE, lang = lang)
