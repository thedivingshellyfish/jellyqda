# Merging a team copy into the open project (R/merge.R)

# Lead project with two documents and a code system; a copy for "Anna".
merge_setup <- function() {
  d <- tempfile("merge-"); dir.create(d)
  lead <- file.path(d, "lead.jellyqda")
  qda_open(lead, auto_snapshot = Inf)
  qda_import(ext(c("interview_01.txt", "interview_02.md")))
  qda_code_add("Team"); qda_code_add("Support", parent = "Team"); qda_code_add("Career path")
  qda_source_set_var(1, "role", "nurse")
  copy <- qda_intercoder_copy(file.path(d, "anna.jellyqda"))
  list(dir = d, lead = lead, copy = copy)
}

test_that("codings, new codes, memos, variables, documents and cases come over; nothing twice", {
  p <- merge_setup(); on.exit(qda_close(), add = TRUE)
  qda_code(1, "Support", segment = 2)                   # lead codes document 1
  qda_close()
  qda_open(p$copy, auto_snapshot = Inf)                  # Anna codes document 2 and adds things
  qda_code(2, "Career path", segment = 2)
  qda_code(1, "Support", segment = 2)                   # the same as the lead: not twice
  qda_code_add("Motivation", parent = "Team"); qda_code(2, "Motivation", segment = 3)
  qda_code_guide("Career path", definition = "How people got into the job")
  qda_memo_add("Strong passage", source = 2, start = 1, end = 20, title = "Note")
  qda_memo_add("Anna's thoughts on the project")
  qda_source_set_var(1, "role", "doctor")                # conflict: lead says nurse
  qda_source_set_var(2, "site", "North")
  f <- file.path(p$dir, "extra.txt"); writeLines(c("I: Hello.", "B: An extra interview only Anna has."), f)
  qda_import(f); qda_code(3, "Career path", start = 1, end = 9)
  qda_case_add("Anna's case", sources = 2); qda_case_set_var("Anna's case", "group", "A")
  qda_close()

  qda_open(p$lead, auto_snapshot = Inf)
  n_before <- nrow(qda_codings())
  dry <- qda_merge(p$copy, dry_run = TRUE)
  expect_true(attr(dry, "dry_run"))
  expect_equal(nrow(qda_codings()), n_before)            # dry run writes nothing
  expect_equal(nrow(qda_sources()), 2L)
  merged <- qda_merge(p$copy, backup_dir = default_backup_dir())
  expect_equal(merged, dry, ignore_attr = TRUE)            # the dry run told the truth
  get <- function(w, k) merged[[k]][merged$what == w]
  expect_equal(get("documents", "added"), 1L); expect_equal(get("documents", "already"), 2L)
  expect_equal(get("codes", "added"), 1L)                # Motivation
  expect_equal(get("codings", "added"), 3L); expect_equal(get("codings", "already"), 1L)
  expect_equal(get("memos", "added"), 2L)
  expect_equal(get("variables", "conflicts"), 1L)        # role: nurse vs doctor
  expect_equal(get("cases", "added"), 1L)
  expect_equal(qda_source_vars(1)[["role"]], "nurse")    # the open project keeps its value
  expect_equal(qda_source_vars(2)[["site"]], "North")
  expect_true("Team / Motivation" %in% qda_codes()$path)
  expect_equal(qda_codes()$description[qda_codes()$label == "Career path"], "How people got into the job")
  expect_equal(nrow(qda_codings()), n_before + 3L)
  expect_equal(qda_sources()$name[3], "extra.txt")
  expect_equal(qda_case_vars("Anna's case")[["group"]], "A")
  expect_equal(qda_case_members("Anna's case")$source_id, 2L)
  expect_true("merge" %in% qda_events()$action)
  expect_true(length(list.files(default_backup_dir(), pattern = "\\.zip$")) >= 1)   # backup first
  again <- qda_merge(p$copy, backup_dir = default_backup_dir())                             # merging twice adds nothing
  expect_equal(sum(again$added), 0L)
})

test_that("add_documents = FALSE leaves out documents (and their codings) that are not here", {
  p <- merge_setup(); on.exit(qda_close(), add = TRUE)
  qda_close()
  qda_open(p$copy, auto_snapshot = Inf)
  f <- file.path(p$dir, "extra.txt"); writeLines("Only in the copy.", f)
  qda_import(f); qda_code(3, "Team", start = 1, end = 4)
  qda_close()
  qda_open(p$lead, auto_snapshot = Inf)
  merged <- qda_merge(p$copy, add_documents = FALSE, backup = FALSE)
  expect_equal(nrow(qda_sources()), 2L)
  expect_equal(attr(merged, "skipped_documents"), 1L)
  expect_equal(merged$added[merged$what == "codings"], 0L)
  expect_error(qda_merge(p$lead), "open project itself")
  bad <- file.path(p$dir, "x.jellyqda"); con <- DBI::dbConnect(RSQLite::SQLite(), bad)
  DBI::dbExecute(con, "CREATE TABLE t (a INTEGER)"); DBI::dbDisconnect(con)
  expect_error(qda_merge(bad), "not a jellyqda project")
})

# Lead project with a survey in which P1 and P2 gave the same answer, and a copy.
same_answers_setup <- function() {
  d <- tempfile("same-"); dir.create(d); survey <- file.path(d, "s.csv")
  writeLines(c("id,question", "P1,Fine.", "P2,Fine."), survey)
  lead <- file.path(d, "lead.jellyqda"); qda_open(lead, auto_snapshot = Inf)
  qda_import_survey(survey, text = "question", id = "id", vars = character())
  qda_code_add("Positive")
  list(dir = d, lead = lead, copy = qda_intercoder_copy(file.path(d, "copy.jellyqda")))
}

test_that("documents with the same text keep their own codings in comparison and merge (RV-4)", {
  p <- same_answers_setup(); on.exit(qda_close(), add = TRUE)
  qda_code(2, "Positive", segment = 1); qda_close()
  qda_open(p$copy, auto_snapshot = Inf); qda_code(2, "Positive", segment = 1); qda_close()
  qda_open(p$lead, auto_snapshot = Inf)
  # by hand: both coded only P2, so they agree on 2 of 2 documents
  both <- qda_intercoder(p$copy, unit = "document")
  expect_equal(both$agreement[1], 1); expect_equal(both$kappa[1], 1)
  expect_equal(qda_intercoder(p$copy, unit = "document", source = 2)$both[1], 1L)
  merged <- qda_merge(p$copy, backup_dir = default_backup_dir())
  expect_equal(merged$added[merged$what == "codings"], 0L)
  expect_equal(qda_codings()$source_id, 2L)
})

test_that(".match_sources: name first, then the only candidate, never another respondent (RV-4)", {
  documents <- function(name, hash, respondent = NA) data.frame(name = name, hash = hash,
    meta_json = ifelse(is.na(respondent), "{}", sprintf('{"respondent":"%s"}', respondent)))
  match_sources <- jellyqda:::.match_sources
  # other order
  expect_equal(match_sources(documents(c("a", "b"), "x"), documents(c("b", "a"), "x"))$row, c(2L, 1L))
  # one document each: the name may differ (as before)
  expect_equal(match_sources(documents("a", "x"), documents("other", "x"))$row, 1L)
  # same text, but another respondent: a new document
  other <- match_sources(documents("s_P1", "x", "P1"), documents(c("s_P1", "s_P2"), "x", c("P1", "P2")))
  expect_equal(other, list(row = c(1L, NA), unclear = c(FALSE, FALSE)))
  # a respondent whose document got another name when it was merged in
  renamed <- match_sources(documents(c("s_P1", "s_P2 (2)"), "x", c("P1", "P2")),
                           documents(c("s_P1", "s_P2"), "x", c("P1", "P2")))
  expect_equal(renamed$row, 1:2)
  # two candidates and no common name: nobody guesses
  unclear <- match_sources(documents(c("a", "b"), "x"), documents(c("c", "d"), "x"))
  expect_equal(unclear, list(row = c(NA_integer_, NA_integer_), unclear = c(TRUE, TRUE)))
  # nothing in common, empty projects
  expect_equal(match_sources(documents("a", "x"), documents("a", "y"))$row, NA_integer_)
  expect_length(match_sources(documents("a", "x")[0, ], documents("a", "y")[0, ])$row, 0L)
})

test_that("unclear documents are left out and reported, not guessed (RV-4)", {
  d <- tempfile("unclear-"); dir.create(d); on.exit(qda_close(), add = TRUE)
  project <- function(file, names) {                       # two documents with the same text, other bytes
    qda_open(file.path(d, file), auto_snapshot = Inf)
    for (i in 1:2) { f <- file.path(d, names[i]); writeLines(c("Same text.", rep("", i)), f); qda_import(f) }
  }
  project("b.jellyqda", c("c.txt", "d.txt")); qda_code_add("K"); qda_code(1, "K", start = 1, end = 4); qda_close()
  project("a.jellyqda", c("a.txt", "b.txt"))
  merged <- qda_merge(file.path(d, "b.jellyqda"), dry_run = TRUE)
  expect_equal(unlist(merged[merged$what == "documents", -1]), c(added = 0L, already = 0L, conflicts = 2L))
  expect_equal(merged$added[merged$what == "codings"], 0L)
  expect_equal(attr(merged, "unclear_documents"), c("c.txt", "d.txt"))
  expect_equal(attr(merged, "skipped_documents"), 0L)
  expect_warning(try(qda_intercoder(file.path(d, "b.jellyqda")), silent = TRUE), "Nicht eindeutig")
})

test_that("undo after a merge does not remove merged codings, also after reopening (RV-5)", {
  p <- same_answers_setup(); on.exit(qda_close(), add = TRUE); qda_close()
  qda_open(p$copy, auto_snapshot = Inf); qda_code(1, "Positive", segment = 1); qda_close()
  qda_open(p$lead, auto_snapshot = Inf)
  qda_merge(p$copy, dry_run = TRUE)
  expect_equal(qda_history()$n_undo, 1L)                   # the preview leaves the history alone
  qda_merge(p$copy, backup_dir = default_backup_dir())
  for (round in 1:2) {
    expect_equal(qda_history()$n_undo, 0L)
    expect_equal(qda_undo()$undone, "nothing")
    expect_equal(c(nrow(qda_codes()), nrow(qda_codings())), c(1L, 1L))
    qda_close(); qda_open(p$lead, auto_snapshot = Inf)
  }
  qda_code_add("After"); qda_undo()                        # new steps can be undone as usual
  expect_equal(qda_codes()$label, "Positive")
})

test_that("notes at a coding both have: empty ones are filled, different ones are conflicts (RV-6)", {
  p <- same_answers_setup(); on.exit(qda_close(), add = TRUE)
  qda_code(1, "Positive", segment = 1); qda_close()
  qda_open(p$copy, auto_snapshot = Inf); qda_code(1, "Positive", segment = 1)
  qda_coding_set_memo(1, "Memo B"); qda_coding_set_summary(1, "Para B", "Gen B"); qda_close()
  qda_open(p$lead, auto_snapshot = Inf)
  notes <- function() unlist(DBI::dbGetQuery(qda_con(), "SELECT memo, paraphrase, generalization FROM codings"), use.names = FALSE)
  codings_row <- function(merged) unlist(merged[merged$what == "codings", -1], use.names = FALSE)
  expect_equal(codings_row(qda_merge(p$copy, dry_run = TRUE)), c(0L, 1L, 0L)); expect_equal(notes(), c("", "", ""))
  expect_equal(codings_row(qda_merge(p$copy, backup_dir = default_backup_dir())), c(0L, 1L, 0L)); expect_equal(notes(), c("Memo B", "Para B", "Gen B"))
  expect_equal(codings_row(qda_merge(p$copy, backup_dir = default_backup_dir())), c(0L, 1L, 0L))                 # again: the same result
  qda_coding_set_memo(1, "Memo A")
  expect_equal(codings_row(qda_merge(p$copy, backup_dir = default_backup_dir())), c(0L, 1L, 1L)); expect_equal(notes(), c("Memo A", "Para B", "Gen B"))
})

test_that("app: documents left out in a merge are named, not shown as conflicts", {
  d <- tempfile("unclear-"); dir.create(d); on.exit(qda_close(), add = TRUE)
  for (project in list(c("b.jellyqda", "c", "d"), c("a.jellyqda", "a", "b"))) {
    if (jellyqda:::qda_is_open()) qda_close()
    qda_open(file.path(d, project[1]), auto_snapshot = Inf)
    for (i in 2:3) {                                       # same text, other bytes
      f <- file.path(d, paste0(project[i], ".txt")); writeLines(c("Same text.", rep("", i)), f); qda_import(f)
    }
  }
  shiny::testServer(jellyqda:::.jellyqda_server, {
    session$setInputs(merge_add_docs = TRUE,
                      merge_file = list(name = "b.jellyqda", datapath = file.path(d, "b.jellyqda")))
    html <- as.character(output$merge_preview$html)
    expect_match(html, "2 Dokument(e) nicht eindeutig", fixed = TRUE); expect_match(html, "c.txt, d.txt", fixed = TRUE)
    expect_no_match(html, "Konflikte: Wo beide", fixed = TRUE)
    expect_match(html, "<tr><td>Dokumente</td><td><b>0</b></td><td>0</td><td>0</td></tr>", fixed = TRUE)
  })
})

test_that("a merge that changes nothing keeps the undo history, but stays in the audit trail", {
  p <- merge_setup(); on.exit(qda_close(), add = TRUE)
  n_undo <- qda_history()$n_undo
  result <- qda_merge(p$copy, backup = FALSE)
  expect_equal(sum(result$added), 0L)
  expect_equal(qda_history()$n_undo, n_undo)
  expect_true("merge_unchanged" %in% qda_events()$action)
  expect_false("merge" %in% qda_events()$action)
  qda_undo()                                               # the variable set before the merge
  expect_length(qda_source_vars(1), 0L)
})

test_that("a merge that only fills in a field is a change, although it adds no row", {
  p <- merge_setup(); on.exit(qda_close(), add = TRUE); qda_close()
  qda_open(p$copy, auto_snapshot = Inf); qda_code_guide("Career path", definition = "Way into the job"); qda_close()
  qda_open(p$lead, auto_snapshot = Inf)
  result <- qda_merge(p$copy, backup = FALSE)
  expect_equal(sum(result$added), 0L)
  expect_equal(qda_codes()$description[qda_codes()$label == "Career path"], "Way into the job")
  expect_true("merge" %in% qda_events()$action)
  expect_equal(qda_history()$n_undo, 0L)
})

test_that("the open project is recognised under another path: copy, comparison and merge (F-8)", {
  p <- merge_setup(); on.exit(qda_close(), add = TRUE)
  other_path <- file.path(p$dir, "other-name.jellyqda")
  skip_if_not(isTRUE(suppressWarnings(file.link(p$lead, other_path))), "no hard links here")
  skip_if(is.null(.file_id(p$lead)), "no file ids here")
  expect_error(qda_intercoder_copy(other_path, overwrite = TRUE), "active project")
  expect_error(qda_intercoder(other_path), "active project")
  expect_error(qda_intercoder_diff(other_path), "active project")
  expect_error(qda_merge(other_path), "open project itself")
})
