# jellyqda :: intercoder_data.R -- the data behind an intercoder comparison
#
# Reads the active project (coder A) and the other project file (coder B,
# opened READ-ONLY, never changed) and builds the comparison:
#   * documents are matched by their frozen text; where several have the same
#     text, by their name (R/match_sources.R),
#   * codes by their path ("Parent / Child"), or by the path of their
#     top-level code (level = "top", code families),
#   * units of analysis are the segments of the ACTIVE project (or whole
#     documents); a unit counts as coded with a code when a coding of that
#     code overlaps it by at least `min_overlap` characters (R/units.R).
# Result of .ic_build(): two logical matrices units x categories (MA, MB).
# Used by intercoder.R, intercoder_diff.R and intercoder_adopt.R.

#' Hash of frozen texts, to compare them quickly.
#' @param texts character vector of document texts
#' @return character vector of md5 hashes, one per text
#' @noRd
.ic_hash <- function(texts) {
  vapply(enc2utf8(.mark_utf8(as.character(texts))), digest::digest, character(1),
         algo = "md5", serialize = FALSE, USE.NAMES = FALSE)
}

#' Path of the other project file (with extension), checked.
#' @param other path given by the user (".jellyqda" may be left out)
#' @return the normalised path; stops if missing or the active project itself
#' @noRd
.ic_other_path <- function(other) {
  if (missing(other) || is.null(other) || !nzchar(as.character(other)[1])) {
    stop("`other`: path to the .jellyqda file of the second coder is required.", call. = FALSE)
  }
  path <- as.character(other)[1]
  if (!file.exists(path) && file.exists(paste0(path, ".jellyqda"))) path <- paste0(path, ".jellyqda")
  if (!file.exists(path)) stop(sprintf("Project file not found: %s", path), call. = FALSE)
  path <- normalizePath(path, mustWork = TRUE)
  if (identical(path, normalizePath(project_path(), mustWork = FALSE))) {
    stop("`other` is the active project itself; choose the file of the second coder.", call. = FALSE)
  }
  path
}

#' Sources, codes (with path and root) and codings of one project connection.
#' @param con open DBI connection to a project file
#' @return list(sources = with text hash, codes = code tree with path and root_path, codings)
#' @noRd
.ic_read <- function(con) {
  tables <- DBI::dbListTables(con)
  if (!all(c("sources", "codes", "codings") %in% tables)) {
    stop("This file is not a jellyqda project (tables missing).", call. = FALSE)
  }
  sources <- DBI::dbGetQuery(con, "SELECT id, name, frozen_text, meta_json FROM sources ORDER BY id")
  sources$frozen_text <- .mark_utf8(sources$frozen_text); sources$name <- .mark_utf8(sources$name)
  sources$hash <- if (nrow(sources)) .ic_hash(sources$frozen_text) else character()
  codes <- DBI::dbGetQuery(con, "SELECT id, label, parent_id, color FROM codes ORDER BY id")
  codes$label <- .mark_utf8(codes$label)
  code_tree <- .code_tree(codes)
  code_tree$path <- .code_paths(code_tree)
  code_tree$root_path <- code_tree$path[match(code_tree$root_id, code_tree$id)]
  codings <- DBI::dbGetQuery(con, "SELECT id, source_id, code_id, start, end FROM codings ORDER BY id")
  list(sources = sources, codes = code_tree, codings = codings)
}

#' Read the other project READ-ONLY.
#' @param path checked path from .ic_other_path()
#' @return the list of .ic_read() plus `path`
#' @noRd
.ic_read_other <- function(path) {
  fail <- function(e) stop(sprintf("This file is not a jellyqda project: %s", basename(path)), call. = FALSE)
  con <- tryCatch(suppressWarnings(DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO,
                                                  synchronous = NULL)), error = fail)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  project <- tryCatch(.ic_read(con), error = function(e) {
    if (grepl("not a jellyqda", conditionMessage(e))) stop(e) else fail(e)
  })
  project$path <- path
  project
}

#' Coder names: the given ones, or by default the file names without extension.
#' @param coders NULL or two names
#' @param path_b path of the other project
#' @return two distinct names (" (A)"/" (B)" added when they are equal)
#' @noRd
.ic_coders <- function(coders, path_b) {
  file_stem <- function(path) sub("\\.jellyqda$", "", basename(path), ignore.case = TRUE)
  if (is.null(coders)) coders <- c(file_stem(project_path()), file_stem(path_b))
  coders <- as.character(coders)
  if (length(coders) != 2 || any(!nzchar(coders))) stop("`coders` needs two names.", call. = FALSE)
  if (coders[1] == coders[2]) coders <- paste(coders, c("(A)", "(B)"))
  coders
}

#' The comparison data: units, categories and the two logical matrices.
#' @param other path of the other project; the other arguments as in qda_intercoder()
#' @return list with units, cats (categories), MA / MB (logical units x categories
#'   for coder A / B), A / B (both projects as read), ca / cb (their codings with
#'   sid and cat), matched (documents in both), b_of (B's id per matched document),
#'   missing_docs, coders, path_b, unit, level, min_overlap, in_a / in_b
#'   (does the category exist in A's / B's code system)
#' @noRd
.ic_build <- function(other, unit = "segment", level = "code", source = NULL,
                      min_overlap = 1L, coders = NULL) {
  qda_con()
  path_b <- .ic_other_path(other)
  coder_a <- .ic_read(qda_con())
  coder_b <- .ic_read_other(path_b)
  coders <- .ic_coders(coders, path_b)
  min_overlap <- max(1L, as.integer(min_overlap))

  # documents: the rows of B are matched to those of A, before `source` limits them
  matches <- .match_sources(coder_a$sources, coder_b$sources)   # R/match_sources.R
  if (any(matches$unclear)) {
    warning(sprintf(.t("Nicht eindeutig zuzuordnen (gleicher Text, anderer Name), daher ausgelassen: %s"),
                    paste(coder_b$sources$name[matches$unclear], collapse = ", ")), call. = FALSE)
  }
  sources_a <- coder_a$sources
  sources_a$id_b <- coder_b$sources$id[match(seq_len(nrow(sources_a)), matches$row)]
  if (!is.null(source)) {
    source_ids <- vapply(source, function(source_arg) .resolve_source(source_arg)$id, numeric(1))
    sources_a <- sources_a[sources_a$id %in% source_ids, , drop = FALSE]
  }
  matched <- sources_a[!is.na(sources_a$id_b), , drop = FALSE]
  source_ids_b <- matched$id_b
  missing_docs <- sources_a$name[is.na(sources_a$id_b)]

  # units of analysis (R/units.R)
  units <- .units_for(matched, unit)

  # categories: code path, or the path of the top-level code (whole family)
  key_column <- if (level == "top") "root_path" else "path"
  category_of <- function(project, code_ids) project$codes[[key_column]][match(code_ids, project$codes$id)]
  codings_a <- coder_a$codings[coder_a$codings$source_id %in% matched$id, , drop = FALSE]
  codings_a$sid <- codings_a$source_id
  codings_a$cat <- category_of(coder_a, codings_a$code_id)
  codings_b <- coder_b$codings[coder_b$codings$source_id %in% source_ids_b, , drop = FALSE]
  codings_b$sid <- matched$id[match(codings_b$source_id, source_ids_b)]   # B's documents -> A's ids
  codings_b$cat <- category_of(coder_b, codings_b$code_id)
  codings_a <- codings_a[!is.na(codings_a$cat), , drop = FALSE]
  codings_b <- codings_b[!is.na(codings_b$cat), , drop = FALSE]

  # order: as in A's code tree, then codes only B has
  tree_keys <- unique(coder_a$codes[[key_column]])
  used_categories <- unique(c(codings_a$cat, codings_b$cat))
  categories <- c(tree_keys[tree_keys %in% used_categories], sort(setdiff(used_categories, tree_keys)))

  mark <- function(codings) .mark_units(units, codings, categories, min_overlap)   # R/units.R
  list(units = units, cats = categories, MA = mark(codings_a), MB = mark(codings_b),
       A = coder_a, B = coder_b, ca = codings_a, cb = codings_b, matched = matched, b_of = source_ids_b,
       missing_docs = missing_docs, coders = coders, path_b = path_b,
       unit = unit, level = level, min_overlap = min_overlap,
       in_a = categories %in% coder_a$codes[[key_column]], in_b = categories %in% coder_b$codes[[key_column]])
}

#' The last intercoder comparison recorded in the audit trail (or NULL).
#' Used by the report.
#' @noRd
.ic_last <- function() {
  event <- DBI::dbGetQuery(qda_con(),
                           "SELECT details, created_at FROM events WHERE action = 'intercoder' ORDER BY id DESC LIMIT 1")
  if (nrow(event) == 0) return(NULL)
  details <- tryCatch(jsonlite::fromJSON(.mark_utf8(event$details[1])), error = function(e) NULL)
  if (is.null(details)) return(NULL)
  details$created_at <- event$created_at[1]
  details
}
