# jellyqda :: dev/fuzz/fuzz_import.R -- mutation fuzzer for the importers
#
# Takes the valid example files of the package, breaks them at random and
# imports them. Allowed: success, a clean R error or a warning.
# Not allowed: a crash of R, a hang or a damaged project.
# Usage: Rscript dev/fuzz/fuzz_import.R [runs] [seed]     (package installed)
# FUZZ_OUT = folder for the file that caused a problem. The current case is
# always there while it runs, so it is also kept when R itself crashes.
library(jellyqda)
args <- commandArgs(trailingOnly = TRUE)
runs <- if (length(args) >= 1) as.integer(args[1]) else 200L
seed <- if (length(args) >= 2) as.integer(args[2]) else as.integer(Sys.time())
set.seed(seed)
cat("seed", seed, "\n")          # with the seed every failure can be repeated

example_files <- list.files(system.file("extdata", package = "jellyqda"), full.names = TRUE, recursive = TRUE,
                            pattern = "\\.(txt|md|docx|pdf|csv|xlsx)$")
stopifnot(length(example_files) > 0)

# In: the bytes of a file. Out: the same bytes with one kind of damage.
damage <- function(bytes) {
  n <- length(bytes); position <- sample(n, 1)
  switch(sample(5, 1),
    { hit <- sample(n, max(1, n %/% 100)); bytes[hit] <- as.raw(sample(0:255, length(hit), TRUE)); bytes },  # flip
    bytes[seq_len(position)],                                                   # cut off
    c(bytes, as.raw(sample(0:255, sample(1000, 1), TRUE))),                     # garbage at the end
    c(as.raw(c(0xEF, 0xBB, 0xBF)), bytes),                                      # extra byte order mark
    c(bytes[seq_len(position)], bytes[position:n]))                             # duplicate a part
}

# TRUE if the project is whole: SQLite finds no error, it can be read, and
# the documents imported before still have the same (frozen) text.
project_ok <- function(texts_before) {
  tryCatch({
    con <- DBI::dbConnect(RSQLite::SQLite(), project, flags = RSQLite::SQLITE_RO)
    on.exit(DBI::dbDisconnect(con))
    texts <- DBI::dbGetQuery(con, "SELECT frozen_text FROM sources ORDER BY id")$frozen_text
    whole <- identical(DBI::dbGetQuery(con, "PRAGMA integrity_check")[[1]], "ok") &&
      nrow(qda_sources()) == length(texts)
    if (whole && identical(utils::head(texts, length(texts_before)), texts_before)) texts else NULL
  }, error = function(e) NULL)
}

folder <- tempfile("fuzz"); dir.create(folder)
out <- Sys.getenv("FUZZ_OUT", folder); dir.create(out, showWarnings = FALSE)
problems <- 0L; outcome <- c(imported = 0L, refused = 0L)
for (run in seq_len(runs)) {
  if (run %% 20 == 1) {              # a small project keeps every check fast
    project <- file.path(folder, sprintf("fuzz%d.jellyqda", run)); texts <- character()
    qda_open(project)
  }
  example <- sample(example_files, 1)
  case <- file.path(out, sprintf("seed%d-case%d.%s", seed, run, tools::file_ext(example)))
  writeBin(damage(readBin(example, "raw", file.size(example))), case)
  import <- if (tools::file_ext(case) %in% c("csv", "xlsx")) qda_import_survey else qda_import
  result <- tryCatch(suppressMessages(suppressWarnings(import(case))), error = function(e) e)
  kind <- if (inherits(result, "error")) "refused" else "imported"
  outcome[kind] <- outcome[kind] + 1L
  texts_now <- project_ok(texts)
  if (is.null(texts_now)) {
    problems <- problems + 1L
    cat("DAMAGED PROJECT after", basename(example), "-> kept", basename(case), "\n")
    break                          # every later case would report it again
  }
  texts <- texts_now
  unlink(case)
}
qda_close()
cat(sum(outcome), "cases:", outcome["imported"], "imported,", outcome["refused"], "refused,", problems, "problems\n")
quit(status = if (problems) 1L else 0L)
