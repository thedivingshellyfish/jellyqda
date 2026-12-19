# jellyqda :: i18n.R -- user interface language (English / German)
#
# The UI texts are written in German in the code and wrapped in .t("...");
# R/i18n_catalog_*.R hold their English translations. .t() returns the text
# in the current language. The browser code (inst/app/www/js/) uses jqT('...')
# with the same catalogue, sent to the page by .jq_i18n_script().
#
# Current language, in this order:
#   1. set for the running app / qda_language("en")     (.jq_i18n$lang)
#   2. option jellyqda.lang                              ("en" or "de")
#   3. the system locale: German locale -> "de", otherwise "en"

.jq_i18n <- new.env(parent = emptyenv())

#' Language from the system locale.
#' @return "de" for a German locale, otherwise "en"
#' @noRd
.lang_default <- function() {
  locales <- c(Sys.getenv("LANGUAGE"), Sys.getenv("LC_ALL"), Sys.getenv("LC_MESSAGES"), Sys.getenv("LANG"),
               tryCatch(Sys.getlocale("LC_COLLATE"), error = function(e) ""))
  locales <- locales[nzchar(locales) & !locales %in% c("C", "POSIX", "C.UTF-8")]
  if (length(locales) && grepl("^(de|German)", locales[1], ignore.case = TRUE)) "de" else "en"
}

#' A language code if it is supported.
#' @param lang any value (NULL, NA, "EN", ...)
#' @return "en" or "de" in lower case, or NULL if not supported
#' @noRd
.valid_lang <- function(lang) {
  lang <- tolower(as.character(lang %||% ""))[1]
  if (!is.na(lang) && lang %in% c("en", "de")) lang else NULL
}

#' Current UI language ("en" or "de").
#' @noRd
.lang <- function() {
  .valid_lang(.jq_i18n$lang) %||% .valid_lang(getOption("jellyqda.lang")) %||% .lang_default()
}

#' Translate German UI text(s) into the current language (vectorised).
#' Unknown texts are returned unchanged.
#' @param text character vector of German UI texts (names are kept)
#' @return character vector of the same length
#' @noRd
.t <- function(text) {
  if (.lang() == "de" || length(text) == 0) return(text)
  row <- match(text, names(.I18N_EN))
  result <- ifelse(is.na(row), text, unname(.I18N_EN[row]))
  names(result) <- names(text)
  result
}

#' Get or set the language of the app and the report
#'
#' jellyqda's user interface and the HTML report are available in English and
#' German. By default the language follows the option `jellyqda.lang` or,
#' if unset, the system locale (German locale: German, otherwise English).
#' In the app the language can also be switched with the EN/DE button in the
#' toolbar.
#'
#' @param lang `"en"` or `"de"` to set the language for this R session;
#'   `NULL` (default) only returns the current language.
#' @return The current language code, invisibly when setting it.
#' @export
#' @examples
#' qda_language()          # current language
#' old <- qda_language("de")
#' qda_language("en")
qda_language <- function(lang = NULL) {
  if (is.null(lang)) return(.lang())
  new_lang <- .valid_lang(lang)
  if (is.null(new_lang)) stop("lang must be \"en\" or \"de\".", call. = FALSE)
  old_lang <- .lang()
  .jq_i18n$lang <- new_lang
  invisible(old_lang)
}

#' Language from a URL query string such as "?lang=en" (or NULL).
#' @noRd
.lang_from_query <- function(query) {
  if (is.null(query) || !nzchar(query)) return(NULL)
  lang_param <- regmatches(query, regexpr("(^|[?&])lang=([a-zA-Z]+)", query))
  if (length(lang_param) == 0) return(NULL)
  .valid_lang(sub(".*lang=", "", lang_param))
}

#' <script> that tells the browser code (inst/app/www/js/) the language and, for English, the
#' catalogue used by jqT().
#' @noRd
.jq_i18n_script <- function(lang = .lang()) {
  catalog <- if (lang == "en") as.list(.I18N_EN) else list()
  json <- if (length(catalog)) as.character(jsonlite::toJSON(catalog, auto_unbox = TRUE)) else "{}"
  htmltools::tags$script(htmltools::HTML(sprintf(
    "window.jqLang = %s; window.jqI18n = %s;",
    jsonlite::toJSON(lang, auto_unbox = TRUE), gsub("</", "<\\/", json, fixed = TRUE))))
}
