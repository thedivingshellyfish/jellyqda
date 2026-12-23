# A change and its event are saved together or not at all (R/steps.R; EN-2)

# everything in the project except the events, to compare before / after
content <- function() {
  tables <- setdiff(DBI::dbListTables(qda_con()), c("events", "sqlite_sequence"))
  stats::setNames(lapply(tables, function(table) DBI::dbReadTable(qda_con(), table)), tables)
}
n_events <- function() DBI::dbGetQuery(qda_con(), "SELECT COUNT(*) AS n FROM events")$n
# stands for a full disk: from now on no event can be written
block_events <- function() {
  DBI::dbExecute(qda_con(), "CREATE TRIGGER no_events BEFORE INSERT ON events
                             BEGIN SELECT RAISE(ABORT, 'disk full'); END")
}
free_events <- function() DBI::dbExecute(qda_con(), "DROP TRIGGER no_events")

fill_project <- function() {
  new_project(auto_snapshot = Inf)
  file <- tempfile(fileext = ".txt")
  writeLines(c("A: one word here", "", "B: two words here", "", "A: three words here"), file)
  suppressMessages(qda_import(file))
  qda_code_add("Top"); qda_code_add("Sub", parent = "Top"); qda_code_add("Other")
  qda_code(1, "Top", segment = 1); qda_code(1, "Other", segment = 1); qda_code(1, "Sub", segment = 2)
  qda_memo_add("memo", code = "Other"); qda_summary_set("Other", 1, "summary")
  qda_source_set_var(1, "role", "nurse")
  qda_case_add("P", sources = 1); qda_case_set_var("P", "age", "30")
}

test_that("if the event cannot be saved, the change is not saved either (every action)", {
  fill_project(); on.exit(qda_close(), add = TRUE)
  survey <- tempfile(fileext = ".csv"); writeLines(c("id,answer", "1,yes", "2,no"), survey)
  text <- tempfile(fileext = ".txt"); writeLines("new text", text)
  actions <- list(
    code_add = function() qda_code_add("New"),
    code_rename = function() qda_code_rename("Other", "Renamed"),
    code_move = function() qda_code_move("Sub", parent = "Other"),
    code_update = function() qda_code_set_color("Top", "#123456"),
    code_update = function() qda_code_guide("Top", rule = "rule"),
    code_merge = function() qda_code_merge("Other", into = "Top"),
    code_delete = function() qda_code_delete("Top"),
    coding_add = function() qda_code(1, "Other", segment = 3),
    coding_add = function() qda_autocode("words", "Other"),
    coding_add = function() qda_query_to_code(qda_query(any = "Top"), "From query"),
    coding_memo = function() qda_coding_set_memo(1, "note"),
    coding_update = function() qda_coding_recode(3, "Other"),
    coding_update = function() qda_coding_set_summary(1, paraphrase = "short"),
    coding_delete = function() qda_coding_delete(1),
    memo_add = function() qda_memo_add("free"),
    memo_update = function() qda_memo_update(1, text_ = "changed"),
    memo_delete = function() qda_memo_delete(1),
    summary_set = function() qda_summary_set("Other", 1, "changed"),
    source_var_set = function() qda_source_set_var(1, "role", "doctor"),
    source_var_del = function() qda_source_del_var(1, "role"),
    segments_set = function() qda_segments_set(1, "line"),
    segment_split = function() qda_segment_split(1, 5),
    segment_merge = function() qda_segment_merge(1, 1),
    segment_adjust = function() .store_segments(.resolve_source(1), data.frame(start = 1, end = 8), "segment_adjust", "moved"),
    case_add = function() qda_case_add("Q", sources = 1),
    case_update = function() qda_case_update("P", description = "text"),
    case_assign = function() qda_case_assign("P", 1, segment = 2),
    case_unassign = function() qda_case_unassign("P", source = 1),
    case_var_set = function() qda_case_set_var("P", "age", "31"),
    case_var_del = function() qda_case_del_var("P", "age"),
    case_delete = function() qda_case_delete("P"),
    cases_build = function() qda_cases_from_speakers(1),
    undo = function() qda_undo(),
    import = function() suppressMessages(qda_import(text)),
    import = function() suppressMessages(qda_import_survey(survey, text = "answer", id = "id", code_questions = TRUE)))
  # a new undoable action needs a line above
  expect_setequal(setdiff(names(actions), c("undo", "import")), .UNDOABLE)
  before <- content(); events <- n_events(); originals <- function() list.files(file.path(project_dir(), "originals"))
  for (i in seq_along(actions)) {
    action <- names(actions)[i]; label <- paste(i, action)
    block_events()
    expect_error(actions[[i]](), "disk full", label = label)
    expect_identical(content(), before, label = label)
    free_events()
    # and without the obstacle it works, logs the action and can be undone
    files <- originals()
    actions[[i]]()
    last <- DBI::dbGetQuery(qda_con(), "SELECT action FROM events ORDER BY id DESC LIMIT 1")$action
    if (action != "import") expect_identical(last, action, label = label)
    if (action == "undo") { block_events(); expect_error(qda_redo(), "disk full"); free_events(); qda_redo() }
    if (action %in% .UNDOABLE) { qda_undo(); expect_equal(content()[-1], before[-1], label = label) }
    before <- content(); events <- n_events()
  }
  expect_length(originals(), 3)   # no file left behind by the failed imports
})

test_that("a merge is saved with its event or not at all", {
  file <- tempfile(fileext = ".txt"); writeLines("hello", file)
  other <- new_project(); suppressMessages(qda_import(file)); qda_code_add("New"); qda_code(1, "New", segment = 1); qda_close()
  new_project(); on.exit(qda_close(), add = TRUE)
  before <- content()
  qda_merge(other, dry_run = TRUE); expect_identical(content(), before)
  block_events()
  expect_error(qda_merge(other, backup = FALSE), "disk full"); expect_identical(content(), before)
  free_events()
  expect_equal(sum(qda_merge(other)$added), 3L)
  expect_equal(nrow(qda_codings()), 1L)
})

test_that("the automatic backup holds the change that triggered it", {
  new_project(auto_snapshot = 2); on.exit(qda_close(), add = TRUE)
  qda_code_add("First"); qda_code_add("Second")
  zips <- list.files(default_backup_dir(), pattern = "\\.zip$", full.names = TRUE)
  expect_gte(length(zips), 1)
  dir <- tempfile("unzipped-"); utils::unzip(sort(zips)[length(zips)], exdir = dir)
  con <- DBI::dbConnect(RSQLite::SQLite(), list.files(dir, pattern = "jellyqda$", full.names = TRUE)[1])
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  saved <- DBI::dbGetQuery(con, "SELECT label FROM codes ORDER BY id")$label
  expect_equal(saved, qda_codes()$label[seq_along(saved)])
  events <- DBI::dbGetQuery(qda_con(), "SELECT action FROM events ORDER BY id")$action
  expect_equal(length(saved), sum(events[seq_len(max(which(events == "auto_snapshot")))] == "code_add"))
})

test_that("after an error the next step works, and nothing remembers the rows taken back", {
  new_project(); on.exit(qda_close(), add = TRUE)
  expect_error(.in_one_step({
    DBI::dbExecute(qda_con(), "INSERT INTO sources (name, format, frozen_text, meta_json) VALUES ('x', 'txt', 'old', '{}')")
    expect_equal(.frozen_texts(1), "old")
    stop("no")
  }), "no")
  file <- tempfile(fileext = ".txt"); writeLines("new", file); suppressMessages(qda_import(file))
  expect_equal(.frozen_texts(1), "new")
  value <- .in_one_step({inner <- 1; .in_one_step(inner <- inner + 1)})
  expect_equal(c(inner, value), c(2, 2))
  expect_false(isTRUE(.jellyqda_env$in_step))
})

test_that("a second program writing at the same time does not lose anything", {
  p <- new_project(); on.exit(qda_close(), add = TRUE)
  con <- DBI::dbConnect(RSQLite::SQLite(), p); on.exit(DBI::dbDisconnect(con), add = TRUE)
  DBI::dbExecute(qda_con(), "PRAGMA busy_timeout = 100")
  DBI::dbExecute(con, "BEGIN IMMEDIATE")
  expect_error(qda_code_add("A"), "Ein anderes Programm schreibt gerade")   # ST-30: in plain words
  expect_equal(nrow(qda_codes()), 0L)
  DBI::dbExecute(con, "ROLLBACK")
  qda_code_add("A"); expect_equal(qda_codes()$label, "A")
})
