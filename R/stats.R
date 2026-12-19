# jellyqda :: stats.R -- qda_stats(): overall + per_source + per_code progress;
# qda_matrix(): codings per code x source.
# (coded chars use a union of intervals so overlaps count once, per source and
# per code.)

# Statistics -----------------------------------------------------------------

#' Progress statistics of the active project
#'
#' @return A named list of tibbles:
#'   * `overall`: one row -- number of sources, codes, codings, memos, events,
#'     total characters, coded characters (union of coding intervals) and
#'     `pct_coded`
#'   * `per_code`: one row per code -- `n_codings` (the code's own codings,
#'     without its subcodes, as in [qda_codes()] and [qda_matrix()]), coded
#'     `chars` (union of the code's coding intervals per document:
#'     overlapping codings of the same code count once, as in `per_source`)
#'   * `per_source`: one row per source -- `chars`, `coded_chars`, `pct_coded`
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))
#' qda_code_add("Career path")
#' qda_code_add("SME", parent = "Career path")
#' qda_code(1, "SME", segment = 2)
#' qda_stats()
#' qda_close()
qda_stats <- function() {
  con <- qda_con()
  sources <- DBI::dbGetQuery(con, "SELECT id, name FROM sources ORDER BY id")
  sources$frozen_text <- .frozen_texts(sources$id)   # cached (utils.R)
  codings <- DBI::dbGetQuery(con, "SELECT source_id, code_id, start, end FROM codings")
  codes <- qda_codes()
  # count_of(): the single number a COUNT query returns
  count_of <- function(sql) DBI::dbGetQuery(con, sql)[[1]]

  per_source <- tibble::tibble(
    id = sources$id,
    name = sources$name,
    chars = nchar(sources$frozen_text, type = "chars"),
    coded_chars = .coded_chars_per_source(sources$id, codings)
  )
  per_source$pct_coded <- ifelse(per_source$chars > 0,
                                 round(100 * per_source$coded_chars / per_source$chars, 1), 0)

  per_code <- tibble::tibble(
    id = codes$id, label = codes$label, path = codes$path,
    n_codings = codes$n_codings,
    chars = .coded_chars_per_code(codes$id, codings)
  )

  chars_total <- sum(per_source$chars)
  chars_coded <- sum(per_source$coded_chars)
  overall <- tibble::tibble(
    n_sources = count_of("SELECT COUNT(*) FROM sources"),
    n_codes = count_of("SELECT COUNT(*) FROM codes"),
    n_codings = count_of("SELECT COUNT(*) FROM codings"),
    n_memos = count_of("SELECT COUNT(*) FROM memos"),
    n_events = count_of("SELECT COUNT(*) FROM events"),
    chars_total = chars_total,
    chars_coded = chars_coded,
    pct_coded = if (chars_total > 0) round(100 * chars_coded / chars_total, 1) else 0
  )
  list(overall = overall, per_code = per_code, per_source = per_source)
}

#' Code x source matrix (V1.5)
#'
#' Counts of codings per code (rows) and source (columns), like the MAXQDA
#' Code Matrix Browser -- in R simply a crossing table.
#'
#' Codings are counted per code (not per label), so two subcodes with the same
#' label under different parents (e.g. `Career path / Positive` and
#' `Team / Positive`) get separate rows.
#'
#' @param subcodes Logical. `FALSE` (default): every code counts only its own
#'   codings (as the summary grid and [qda_codes()]`$n_codings`). `TRUE`: a
#'   code also counts the codings of all its subcodes -- the numbers of the
#'   code matrix in the app (rows marked with a sigma there).
#'
#' @return A tibble: `code` (the code path, e.g. `"Career path / SME"`, as in
#'   [qda_cooccurrence()]) plus one column per source with the counts (a
#'   source called `code` gets the column `"code 1"`). One row
#'   per code in the order of [qda_codes()], also for codes without codings.
#' @export
#' @examples
#' qda_open(file.path(tempfile(), "example.jellyqda"))
#' qda_import(system.file("extdata", c("interview_01.txt", "interview_02.md"), package = "jellyqda"))
#' qda_code_add("Motivation")
#' qda_code(1, "Motivation", segment = 2)
#' qda_code(2, "Motivation", segment = 1)
#' qda_matrix()
#' qda_matrix(subcodes = TRUE)
#' qda_close()
qda_matrix <- function(subcodes = FALSE) {
  con <- qda_con()
  codings <- DBI::dbGetQuery(con, "SELECT code_id, source_id FROM codings")
  codes <- qda_codes()
  sources <- qda_sources()
  # count by id: labels repeat under different parents (idx_codes_label_parent
  # in R/schema.R only makes them unique per parent)
  # counts: codings per code (rows) and document (columns)
  counts <- table(factor(codings$code_id, levels = codes$id), factor(codings$source_id, levels = sources$id))
  counts <- matrix(as.integer(counts), nrow = nrow(codes), ncol = nrow(sources),
              dimnames = list(as.character(codes$id), NULL))
  if (isTRUE(subcodes) && nrow(codes)) {
    # as the code matrix of the app (R/app_server_tables.R): a code counts
    # the codings of all its subcodes too
    own_counts <- counts
    for (i in seq_len(nrow(codes))) {
      family_ids <- as.character(.code_descendants(codes, codes$id[i]))
      counts[i, ] <- colSums(own_counts[family_ids, , drop = FALSE])
    }
  }
  out <- tibble::tibble(code = as.character(codes$path))
  # audit A-10: a document called "code" gets the column "code 1" instead of
  # overwriting the code column
  column_names <- .group_column_names("code", sources$name)
  for (j in seq_len(nrow(sources))) out[[column_names[j]]] <- as.integer(counts[, j])
  out
}
