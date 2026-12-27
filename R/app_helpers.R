# jellyqda :: app_helpers.R -- small helpers of the Shiny app qda_app():
# button icons, plain select boxes, shortened texts, in-vivo code names, the
# report as HTTP response and the icon registry.

# --- Button icons ----------------------------------------------------------------
# fontawesome::fa() returns an SVG. Older shiny versions (< 1.8.1, e.g. from
# the Ubuntu package sources) only accept <i> tags as button icons ("Invalid
# icon"). Hence the SVG is wrapped in an <i>: works everywhere.
#' @noRd
.jq_ico <- function(name) shiny::tags$i(class = "jq-btnico", fontawesome::fa(name))

# --- Plain select box (no selectize: smaller, works with the keyboard) --------
#' @param id,label,choices,selected as in shiny::selectInput()
#' @return a select input
#' @noRd
.select_box <- function(id, label, choices, selected = NULL)
  shiny::selectInput(id, label, choices, selected = selected, selectize = FALSE)

# --- Shortened text for lists in the app --------------------------------------
#' @param text texts
#' @param max_chars longest text kept whole
#' @param squish collapse white space (line breaks too) to single spaces first
#' @return the texts, cut to `max_chars` characters with "..." where cut
#' @noRd
.shorten <- function(text, max_chars, squish = FALSE) {
  if (squish) text <- gsub("\\s+", " ", text)
  ifelse(nchar(text) > max_chars, paste0(substr(text, 1, max_chars), "\u2026"), text)
}

# --- Chevron in a panel header: collapse / expand (since 0.11.0 a button) -------
# Keyboard: Tab to it, Enter or Space toggles. The whole header toggles on a
# click as well (js/08-display.js), which keeps aria-expanded up to date.
#' @noRd
.jq_toggler <- function(panel_id) {
  shiny::span(class = "toggler", `data-toggle` = panel_id, role = "button", tabindex = "0",
              `aria-controls` = panel_id, `aria-expanded` = "true",
              title = .t("Ein-/ausklappen"), `aria-label` = .t("Ein-/ausklappen"),
              fontawesome::fa("chevron-down"))
}

# --- In-vivo code: turn the marked text into a code name ---------------------
# Collapse white space, drop punctuation/quotes at the edges, shorten to at
# most `max_chars` characters at a word boundary.
#' @param text the marked text
#' @param max_chars longest label
#' @return one label
#' @noRd
.invivo_label <- function(text, max_chars = 60L) {
  text <- gsub("\\s+", " ", trimws(as.character(text)))
  text <- gsub("^[[:punct:]\u201e\u201c\u201d\u00bb\u00ab\u2013 ]+|[[:punct:]\u201e\u201c\u201d\u00bb\u00ab\u2013 ]+$", "", text, perl = TRUE)
  if (nchar(text) > max_chars) {
    shortened <- substr(text, 1, max_chars)
    last_space <- regexpr(" [^ ]*$", shortened)
    text <- paste0(if (last_space > 20) substr(shortened, 1, last_space - 1) else shortened, "\u2026")
  }
  text
}

# --- Browser-tab icon (app and report) ------------------------------------------
# The jellyqda logo (inst/app/www/jellyqda-logo.svg, same as on the website)
# embedded as a data URI: no extra request, works offline.
#' @noRd
.jq_favicon_uri <- function() {
  logo_file <- system.file("app", "www", "jellyqda-logo.svg", package = "jellyqda")
  if (!nzchar(logo_file) || !file.exists(logo_file)) return("")
  paste0("data:image/svg+xml;base64,", jsonlite::base64_enc(readBin(logo_file, "raw", file.info(logo_file)$size)))
}
#' @noRd
.jq_favicon <- function() {
  uri <- .jq_favicon_uri()
  if (!nzchar(uri)) return(NULL)
  shiny::tags$link(rel = "icon", type = "image/svg+xml", href = uri)
}

# --- Dark mode button: the diving jellyfish (since 0.11.0) -----------------------
# Same little jellyfish as the theme button of jellyqda drift & play
# (css/16-logo-und-tauchknopf.css there) and of the landing page: in light
# mode it floats near the surface, in dark mode it turns upside down and dives
# into deep blue water, while three bubbles rise. The SVG is in
# inst/app/www/jq-dive.svg and goes inline into the page (no request, works
# offline); the classes are styled in css/05-toolbar.css
# (light) and css/07-dark-mode.css (dark, keyed on data-bs-theme="dark"), so
# the icon follows the theme without any extra JavaScript.
#' @noRd
.jq_dive_icon <- function() {
  lines <- readLines(system.file("app", "www", "jq-dive.svg", package = "jellyqda"), encoding = "UTF-8", warn = FALSE)
  shiny::HTML(paste(lines[!grepl("^<!--", lines)], collapse = ""))
}

# --- Links to the web extras: assistant and converter (since 0.11.0) ----------
# Two free companion tools on the project website. The app itself still makes
# NO network connection: these are plain links (<a target="_blank">) that the
# user clicks on purpose; they open in the normal browser (from the RStudio
# Viewer, too). Both tools run completely in the browser, nothing is uploaded.
# The addresses are the only URLs outside comments in R/ -- test-offline.R
# allows exactly these two constants (name .JQ_WEB_*, project website only).
.JQ_WEB_ASSISTANT <- "https://thedivingshellyfish.github.io/jellyqda-assistant/"
.JQ_WEB_CONVERTER <- "https://thedivingshellyfish.github.io/jellyqda-converter/"

#' Toolbar link to a web extra; German interface -> German page ("de/").
#' @noRd
.jq_weblink <- function(what = c("assistant", "converter"), lang = .lang()) {
  what <- match.arg(what)
  base <- if (what == "assistant") .JQ_WEB_ASSISTANT else .JQ_WEB_CONVERTER
  title <- if (what == "assistant") {
    .t("Assistenz: Analyse planen (Webseite, \u00f6ffnet im Browser)")
  } else {
    .t("Converter: Projekt aus anderer QDA-Software (.qdpx) \u00fcbernehmen (Webseite, \u00f6ffnet im Browser)")
  }
  shiny::tags$a(class = "symbtn weblink", href = paste0(base, if (lang == "de") "de/" else ""),
                target = "_blank", rel = "noopener noreferrer", title = title, `aria-label` = title,
                fontawesome::fa(if (what == "assistant") "compass" else "right-left"))
}

# --- Report as HTTP response (report tab, see report_url in the server) -----
#' @noRd
.report_response <- function() {
  html <- tryCatch(.report_html(), error = function(e)
    paste0(.t("<!DOCTYPE html><meta charset='utf-8'><p>Bericht konnte nicht erzeugt werden: "),
           .html_escape(conditionMessage(e)), "</p>"))
  shiny::httpResponse(200L, "text/html; charset=UTF-8", enc2utf8(html),
                      headers = list(`Cache-Control` = "no-store"))
}

# --- Icon registry ---------------------------------------------------------------
# All Font Awesome icons that appear as <i class="fa-solid fa-NAME"> in
# server-generated HTML (and those of the UI buttons).
#' @noRd
.jq_icon_names <- function() {
  c("folder-tree", "tags", "tag", "highlighter", "note-sticky", "trash", "floppy-disk",
    "file-export", "plus", "file-lines", "table-columns", "pen", "chevron-down",
    "table-cells", "table-list", "xmark", "check", "rotate-left", "rotate-right", "moon",
    "scissors", "circle-question", "magnifying-glass", "book", "comment",
    "chart-column", "arrow-up-right-from-square", "box-archive", "file-word",
    "book-open", "code-merge", "diagram-project")
}
#' @noRd
.jq_icon_registry <- function() {
  shiny::div(id = "jq-icons", style = "display:none",
    lapply(.jq_icon_names(), function(icon) shiny::span(`data-faicon` = icon, fontawesome::fa(icon))))
}

#' Scroll the document to a place, once the server has sent the document. Sent at once,
#' the message came before the text: with another document open, the browser found
#' nothing there and stayed at the top (EN-65).
#' In: `session`; `...` one of `pos` (character), `cid` (coding), `mid` (memo).
#' Out: invisible NULL. The browser side is in js/10-server-messages.js.
#' @noRd
.scroll_when_drawn <- function(session, ...) {
  place <- list(...)
  session$onFlushed(function() session$sendCustomMessage("jellyqdaScroll", place), once = TRUE)
  invisible(NULL)
}
