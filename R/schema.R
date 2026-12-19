# jellyqda :: schema.R -- create or upgrade the project database
# The CREATE statements are in inst/sql/schema.sql (one language per file).
# Tables: sources, codes, codings, memos, summaries, segments, cases,
# case_members, events. sources.frozen_text
# is the frozen import text all offsets refer to; meta_json holds import
# metadata + per-source variables (sources.R).

# Database schema ------------------------------------------------------------
# Mirrors the data model of the concept (section 4), plus created_at on
# events so every action carries a timestamp (concept section 8).

#' Create all tables and indexes that are missing, and add newer columns to
#' older project files (safe to run on every open).
#' @param con open DBI connection to the project file
#' @return invisible NULL
#' @noRd
create_schema <- function(con) {
  .run_schema_block(con, "core")
  # V3: four kinds of memos (memos.R). Added with ALTER TABLE so that older
  # project files are upgraded in place; existing memos become 'project'.
  #   kind = 'passage'  -> source_id + start/end (a text passage)
  #          'document' -> source_id
  #          'code'     -> code_id
  #          'project'  -> no reference
  memo_columns <- DBI::dbGetQuery(con, "PRAGMA table_info(memos)")$name
  add_memo_column <- function(name, definition) {
    if (!name %in% memo_columns) DBI::dbExecute(con, sprintf("ALTER TABLE memos ADD COLUMN %s %s", name, definition))
  }
  add_memo_column("kind", "TEXT NOT NULL DEFAULT 'project'")
  add_memo_column("title", "TEXT NOT NULL DEFAULT ''")
  add_memo_column("source_id", "INTEGER REFERENCES sources(id) ON DELETE CASCADE")
  add_memo_column("code_id", "INTEGER REFERENCES codes(id) ON DELETE CASCADE")
  add_memo_column("start", "INTEGER")
  add_memo_column("end", "INTEGER")
  add_memo_column("updated_at", "TEXT")
  # V5 (0.6.0): coding guideline per code (anchor example, coding rule; the
  # definition is in description) and Mayring summary per coding
  # (paraphrase, generalisation). Without NOT NULL: older undo snapshots do
  # not know these columns and write NULL when restoring.
  add_column <- function(table, name, definition) {
    columns <- DBI::dbGetQuery(con, sprintf("PRAGMA table_info(%s)", table))$name
    if (!name %in% columns) DBI::dbExecute(con, sprintf("ALTER TABLE %s ADD COLUMN %s %s", table, name, definition))
  }
  add_column("codes", "anchor", "TEXT DEFAULT ''")
  add_column("codes", "coding_rule", "TEXT DEFAULT ''")
  add_column("codings", "paraphrase", "TEXT DEFAULT ''")
  add_column("codings", "generalization", "TEXT DEFAULT ''")
  .run_schema_block(con, "later")
  .run_schema_block(con, "indexes")
  invisible(NULL)
}

#' Run one block of inst/sql/schema.sql.
#' In: `con` (open DBI connection), `block` (name after "-- block:").
#' Out: invisible NULL; each statement of the block is executed in order.
#' @noRd
.run_schema_block <- function(con, block) {
  for (statement in .schema_statements(block)) DBI::dbExecute(con, statement)
  invisible(NULL)
}

#' Statements of one block of inst/sql/schema.sql.
#' In: `block` (name after "-- block:").
#' Out: character vector, one statement each, without the closing ";";
#' comment lines ("--") are left out. Stops if the block does not exist.
#' @noRd
.schema_statements <- function(block) {
  lines <- readLines(system.file("sql", "schema.sql", package = "jellyqda"), encoding = "UTF-8", warn = FALSE)
  block_starts <- grep("^-- block: ", lines)
  first <- block_starts[lines[block_starts] == paste("-- block:", block)]
  if (length(first) != 1) stop("schema.sql has no block '", block, "'", call. = FALSE)
  last <- c(block_starts[block_starts > first], length(lines) + 1L)[1] - 1L
  block_lines <- lines[seq(first + 1L, last)]
  block_lines <- block_lines[!grepl("^\\s*--", block_lines) & nzchar(trimws(block_lines))]
  statements <- strsplit(paste(block_lines, collapse = "\n"), ";(\n|$)")[[1]]
  statements[nzchar(trimws(statements))]
}
