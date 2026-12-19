# jellyqda :: utils.R -- internal state & helpers shared by all files
# .jellyqda_env (active project), project_path()/project_dir(), qda_con(),
# .resolve_source/code/coding(), .to_json/fromJSON, .now(), esc helpers,
# .writable_dir(), .union_len(), log_event() (writes events + auto-snapshot).

# Internal state and helpers -------------------------------------------------

.jellyqda_env <- new.env(parent = emptyenv())

.PALETTE <- c("#E69F00", "#56B4E9", "#009E73", "#F0E442",
              "#0072B2", "#D55E00", "#CC79A7", "#999999")

`%||%` <- function(a, b) if (is.null(a)) b else a

.now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")

.to_json <- function(x) {
  if (length(x) == 0) return("{}")
  jsonlite::toJSON(x, auto_unbox = TRUE)
}

#' @noRd
qda_is_open <- function() {
  !is.null(.jellyqda_env$con) && DBI::dbIsValid(.jellyqda_env$con)
}

#' @noRd
qda_con <- function() {
  if (!qda_is_open()) {
    stop("No jellyqda project is open. Call qda_open(path) first.", call. = FALSE)
  }
  # stress test ST-20 / audit F-6: the file was deleted, moved or replaced
  # by another file while open (file manager, cloud sync). SQLite would go
  # on reading and then fail with "attempt to write a readonly database";
  # say what happened instead. The open connection still reads everything:
  # qda_rescue() saves it.
  if (.project_gone()) {
    stop(structure(class = c("jellyqda_project_gone", "error", "condition"),
                   list(message = sprintf(.t("Die Projektdatei wurde gel\u00f6scht, verschoben oder durch eine andere Datei ersetzt: %s. \u00c4nderungen werden nicht mehr gespeichert. qda_rescue() sichert das offene Projekt in eine neue Datei."),
                                          .jellyqda_env$path),
                        call = NULL)))
  }
  .jellyqda_env$con
}

#' TRUE if a project is open but its file is no longer there (ST-20) or
#' is another file now (audit F-6).
#' @noRd
.project_gone <- function() {
  p <- .jellyqda_env$path
  if (is.null(.jellyqda_env$con) || is.null(p)) return(FALSE)
  !file.exists(p) || .project_replaced()
}

#' Identity of a file: device and inode, or NULL where the file system
#' gives none. Cloud sync often puts a new version in place by renaming it
#' over the old path: same name, other inode. SQLite then refuses to write
#' ("attempt to write a readonly database"), and file.exists() alone does
#' not notice (audit F-6).
#' @noRd
.file_id <- function(p) {
  fi <- tryCatch(fs::file_info(p, fail = FALSE, follow = TRUE), error = function(e) NULL)
  if (is.null(fi) || nrow(fi) != 1L || is.na(fi$inode) || fi$inode == 0) return(NULL)
  c(as.numeric(fi$device_id), as.numeric(fi$inode))
}

#' TRUE if the open project's path now holds another file. Checks at most
#' every half second (qda_con() calls it on every database access); once
#' replaced, stays replaced until the next qda_open().
#' @noRd
.project_replaced <- function() {
  e <- .jellyqda_env
  if (isTRUE(e$replaced)) return(TRUE)
  if (is.null(e$file_id)) return(FALSE)
  now <- as.numeric(Sys.time())
  if (!is.null(e$file_id_checked) && now - e$file_id_checked < 0.5) return(FALSE)
  e$file_id_checked <- now
  id <- .file_id(e$path)
  e$replaced <- !is.null(id) && !identical(id, e$file_id)
  e$replaced
}

#' @noRd
project_path <- function() .jellyqda_env$path

#' @noRd
project_dir <- function() dirname(.jellyqda_env$path)

#' @noRd
.writable_dir <- function(d) {
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(d)) return(FALSE)
  f <- tempfile("wtest", d)
  ok <- tryCatch({ writeLines("x", f); unlink(f); TRUE }, error = function(e) FALSE)
  ok
}

#' @noRd
default_backup_dir <- function() {
  # backups live OUTSIDE the project folder when possible (concept section 7);
  # if the parent is not writable (e.g. project directly in $HOME), fall back
  # to a backups folder next to the project file
  pdir <- dirname(project_path())
  # a project in R's session temp folder (examples, tests), or one folder
  # below it: keep the backups inside the project folder -- "outside" would
  # be the system temp folder, where nothing may be left behind (CRAN)
  td <- normalizePath(tempdir(), mustWork = FALSE)
  if (normalizePath(pdir, mustWork = FALSE) == td || normalizePath(dirname(pdir), mustWork = FALSE) == td) {
    return(file.path(pdir, "jellyqda-backups"))
  }
  outside <- normalizePath(file.path(pdir, "..", "jellyqda-backups"), mustWork = FALSE)
  if (.writable_dir(outside)) return(outside)
  file.path(pdir, "jellyqda-backups")
}

#' Write one row to the events audit trail; triggers auto-snapshot if due.
#' @noRd
log_event <- function(action, details = list(), changes = NULL, desc = NULL) {
  con <- qda_con()
  # An action whose snapshots show no change at all (same value set again)
  # is no event and so no undo step -- otherwise Ctrl+Z seems to do nothing
  # (stress test ST-6, ST-16, ST-17). Central, so every setter is covered.
  if (.no_change(changes)) return(invisible(NULL))
  # undo/redo: optional before/after snapshot of the affected rows
  # (see history.R) and a German one-line description for the UI
  if (!is.null(desc)) details$desc <- desc
  if (!is.null(changes)) details$changes <- changes
  json <- if (is.null(changes)) .to_json(details) else
    jsonlite::toJSON(details, auto_unbox = TRUE, dataframe = "rows", na = "null")
  DBI::dbAppendTable(con, "events", data.frame(
    action = action,
    details = as.character(json),
    created_at = .now(),
    stringsAsFactors = FALSE
  ))
  n <- .jellyqda_env$auto_snapshot
  if (is.finite(n) && n > 0 && !isTRUE(.jellyqda_env$auto_busy)) {
    last <- DBI::dbGetQuery(
      con,
      "SELECT COALESCE(MAX(id), 0) AS id FROM events
       WHERE action IN ('backup', 'auto_snapshot')"
    )$id
    since <- DBI::dbGetQuery(
      con,
      sprintf("SELECT COUNT(*) AS n FROM events WHERE id > %d", as.integer(last))
    )$n
    if (since >= n) {
      .jellyqda_env$auto_busy <- TRUE
      on.exit(.jellyqda_env$auto_busy <- FALSE, add = TRUE)
      tryCatch(qda_backup(quiet = TRUE, auto = TRUE), error = function(e) NULL)
    }
  }
  invisible(NULL)
}

#' Mark character columns coming from SQLite as UTF-8 (SQLite stores UTF-8).
#' @noRd
.utf8 <- function(x) {
  if (is.character(x)) Encoding(x) <- "UTF-8"
  x
}

#' Frozen texts of some sources, from a cache. The text of a source never
#' changes after import (that is the point of freezing it) and ids are never
#' reused (AUTOINCREMENT), so each text is read from the database only once
#' per open project; qda_open()/qda_close() clear the cache. In large
#' projects the app asked for all texts several times per action before.
#' @noRd
.texts <- function(ids) {
  ids <- as.character(as.integer(ids))
  cache <- .jellyqda_env$texts
  if (is.null(cache)) cache <- list()
  need <- setdiff(unique(ids), names(cache))
  if (length(need)) {
    q <- DBI::dbGetQuery(qda_con(), sprintf("SELECT id, frozen_text FROM sources WHERE id IN (%s)",
                                            paste(need, collapse = ",")))
    cache[as.character(q$id)] <- as.list(.utf8(q$frozen_text))
    .jellyqda_env$texts <- cache
  }
  out <- cache[ids]
  vapply(out, function(t) if (is.null(t)) NA_character_ else t, character(1), USE.NAMES = FALSE)
}

#' Text passages [start, end] of several sources (each text from the cache,
#' instead of joining the full text to every row: with thousands of codings
#' that copied hundreds of MB). NA where start is NA.
#' @noRd
.passages <- function(source_id, start, end) {
  out <- rep(NA_character_, length(source_id))
  ok <- !is.na(source_id) & !is.na(start) & !is.na(end)
  if (!any(ok)) return(out)
  ids <- unique(source_id[ok])
  txt <- .texts(ids)
  for (k in seq_along(ids)) {
    r <- which(ok & source_id == ids[k])
    out[r] <- substring(txt[k], start[r], end[r])
  }
  out
}

#' Variables of all sources from one query: list(id -> named character).
#' @noRd
.all_source_vars <- function() {
  m <- DBI::dbGetQuery(qda_con(), "SELECT id, meta_json FROM sources ORDER BY id")
  out <- lapply(m$meta_json, function(j) {
    v <- tryCatch(jsonlite::fromJSON(j)$variables, error = function(e) NULL)
    if (is.null(v)) character() else { v <- unlist(v); stats::setNames(as.character(v), names(v)) }
  })
  stats::setNames(out, as.character(m$id))
}

#' Argument checks for the API: one value, not NA (found by the stress test,
#' ST-7: without them, NA or vectors reached SQLite or `if ()` and failed
#' with internal messages such as "NOT NULL constraint failed").
#' @noRd
.check_one <- function(x, what) {
  if (length(x) != 1 || is.na(x)) {
    stop(sprintf("`%s` must be a single value (not NA, not empty, not several).", what), call. = FALSE)
  }
  invisible(x)
}

#' A single string (not NA). With null_ok, NULL is accepted.
#' @noRd
.check_string <- function(x, what, null_ok = FALSE) {
  if (null_ok && is.null(x)) return(invisible(x))
  if (!is.character(x) && !is.numeric(x) && !is.logical(x)) {
    stop(sprintf("`%s` must be text.", what), call. = FALSE)
  }
  .check_one(x, what)
}

#' A single whole number (not NA). With null_ok, NULL is accepted.
#' @noRd
.check_number <- function(x, what, null_ok = FALSE) {
  if (null_ok && is.null(x)) return(invisible(x))
  if (!is.numeric(x) && !(is.character(x) && length(x) == 1 && grepl("^\\s*-?[0-9]+\\s*$", x))) {
    stop(sprintf("`%s` must be a number.", what), call. = FALSE)
  }
  .check_one(x, what)
}

#' A colour as "#RRGGBB" (as the colour picker of the app writes it). The
#' graphics, the report and the app rely on this form (ST-4).
#' @noRd
.check_color <- function(color) {
  if (length(color) != 1 || is.na(color) || !grepl("^#[0-9A-Fa-f]{6}$", as.character(color))) {
    stop("color must be a hex colour like '#E69F00'.", call. = FALSE)
  }
  as.character(color)
}

#' substring() that also works for zero ranges: base R's substring(text,
#' integer(0), integer(0)) is an error ("invalid substring arguments"), e.g.
#' for an empty document (ST-3).
#' @noRd
.substring0 <- function(text, first, last) {
  if (length(first) == 0) return(character())
  substring(text, first, last)
}

#' Resolve a source argument (id or unique name) to its row.
#' @noRd
.resolve_source <- function(x) {
  .check_one(x, "source")
  con <- qda_con()
  # the text comes from the cache (.texts), not with every query
  if (is.numeric(x)) {
    row <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources WHERE id = ?",
                          params = list(as.integer(x)))
  } else {
    row <- DBI::dbGetQuery(con, "SELECT id, name, format, meta_json FROM sources WHERE name = ?",
                          params = list(as.character(x)))
  }
  if (nrow(row) == 0) stop(sprintf("No source found for '%s'.", x), call. = FALSE)
  if (nrow(row) > 1) stop(sprintf("'%s' matches several sources; use the id.", x), call. = FALSE)
  row$frozen_text <- .texts(row$id)
  row
}

#' Resolve a code argument (id or unique label) to its row.
#' @noRd
.resolve_code <- function(x) {
  .check_one(x, "code")
  con <- qda_con()
  if (is.numeric(x)) {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codes WHERE id = ?",
                          params = list(as.integer(x)))
  } else {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codes WHERE label = ?",
                          params = list(as.character(x)))
  }
  if (nrow(row) == 0) stop(sprintf("No code found for '%s'.", x), call. = FALSE)
  if (nrow(row) > 1) stop(sprintf("'%s' matches several codes; use the id.", x), call. = FALSE)
  row
}

#' @noRd
.resolve_coding <- function(x) {
  .check_one(x, "coding")
  con <- qda_con()
  if (is.numeric(x)) {
    row <- DBI::dbGetQuery(con, "SELECT * FROM codings WHERE id = ?",
                          params = list(as.integer(x)))
  } else {
    stop("coding must be given as its numeric id", call. = FALSE)
  }
  if (nrow(row) == 0) stop(sprintf("No coding found with id '%s'.", x), call. = FALSE)
  row
}

#' Split frozen text into numbered segments (paragraphs separated by blank
#' lines). Offsets are 1-based, inclusive character positions into `text`.
#' Deterministic: same frozen text always yields the same segments.
#' @noRd
.segments_of <- function(text) {
  n <- nchar(text, type = "chars")
  if (is.na(n) || n == 0) {
    return(tibble::tibble(segment = integer(), start = integer(), end = integer()))
  }
  m <- gregexpr("\n[ \t]*\n+", text, perl = TRUE)[[1]]
  if (m[1] == -1) {
    starts <- 1L; ends <- n
  } else {
    starts <- c(1L, as.integer(m + attr(m, "match.length")))
    ends <- c(as.integer(m - 1L), n)
    keep <- starts <= ends
    starts <- starts[keep]; ends <- ends[keep]
  }
  keep <- trimws(.substring0(text, starts, ends)) != ""
  starts <- starts[keep]; ends <- ends[keep]
  tibble::tibble(segment = seq_along(starts), start = starts, end = ends)
}

#' Length of the union of [start, end] intervals (chars covered by codings).
#' @noRd
.union_len <- function(starts, ends) {
  if (length(starts) == 0) return(0L)
  o <- order(starts)
  s <- as.numeric(starts[o]); e <- as.numeric(ends[o])
  # vectorised: a new block starts where the start lies beyond the furthest
  # end so far (+1: touching intervals merge, as before)
  reach <- cummax(e)
  new_block <- c(TRUE, s[-1] > reach[-length(reach)] + 1)
  first <- which(new_block)                       # first interval of each block
  last <- c(first[-1] - 1L, length(s))             # last interval of each block
  as.integer(sum(reach[last] - s[first] + 1))      # cummax: block end = reach at its last interval
}

#' The blocks of the union of intervals [start, end]: a data frame with
#' start and end, sorted. Touching intervals merge, as in .union_len().
#' @noRd
.union_ranges <- function(starts, ends) {
  if (length(starts) == 0) return(data.frame(start = integer(), end = integer()))
  o <- order(starts)
  s <- as.numeric(starts[o]); e <- as.numeric(ends[o])
  reach <- cummax(e)
  new_block <- c(TRUE, s[-1] > reach[-length(reach)] + 1)
  first <- which(new_block)
  last <- c(first[-1] - 1L, length(s))
  data.frame(start = as.integer(s[first]), end = as.integer(reach[last]))
}

#' Coded characters per source (union of the coding intervals): codings are
#' split by source once instead of searching all codings for every source.
#' @noRd
.coded_chars <- function(source_ids, cod) {
  if (nrow(cod) == 0) return(integer(length(source_ids)))
  by <- split(seq_len(nrow(cod)), cod$source_id)
  vapply(as.character(source_ids), function(k) {
    r <- by[[k]]
    if (is.null(r)) 0L else .union_len(cod$start[r], cod$end[r])
  }, integer(1), USE.NAMES = FALSE)
}

#' Coded characters per code: for each code the union of its coding
#' intervals per source, summed over the sources. Overlapping codings of the
#' same code in one document count once (like .coded_chars() per source).
#' @noRd
.coded_chars_per_code <- function(code_ids, cod) {
  if (nrow(cod) == 0) return(integer(length(code_ids)))
  by <- split(seq_len(nrow(cod)), cod$code_id)
  vapply(as.character(code_ids), function(k) {
    r <- by[[k]]
    if (is.null(r)) return(0L)
    per_src <- split(r, cod$source_id[r])
    sum(vapply(per_src, function(i) .union_len(cod$start[i], cod$end[i]), integer(1)))
  }, integer(1), USE.NAMES = FALSE)
}

#' Hierarchical "parent / child" paths for a codes data frame.
#' @noRd
.code_paths <- function(df) {
  if (nrow(df) == 0) return(character())
  label_of <- stats::setNames(df$label, as.character(df$id))
  parent_of <- stats::setNames(df$parent_id, as.character(df$id))
  vapply(df$id, function(i) {
    parts <- character(); cur <- as.character(i); guard <- 0L
    while (!is.na(cur) && nzchar(cur) && guard < 1000L) {
      parts <- c(label_of[[cur]], parts)
      cur <- parent_of[[cur]]
      if (!is.na(cur)) cur <- as.character(cur)
      guard <- guard + 1L
    }
    paste(parts, collapse = " / ")
  }, character(1))
}

#' Code hierarchy helper: the codes in tree order (depth first, siblings by
#' id) with their depth, root code and the root's colour. Subcodes are shown
#' in the colour of their top-level code (tree, coding bar, text marks,
#' report), so a whole code family reads as one colour.
#'
#' `df` needs id, label, parent_id, color (as from qda_codes()); extra
#' columns are kept. Adds: depth (1 = top level), root_id, root_color,
#' n_children, has_children. Codes whose parent is missing (should not
#' happen) are treated as top level.
#' @noRd
.code_tree <- function(df) {
  if (nrow(df) == 0) {
    df$depth <- integer(); df$root_id <- integer(); df$root_color <- character()
    df$n_children <- integer(); df$has_children <- logical()
    return(df)
  }
  ids <- df$id
  par <- df$parent_id
  par[!is.na(par) & !(par %in% ids)] <- NA
  ord <- integer(); depth <- integer(); root <- integer()
  walk <- function(p, d, r) {
    kids <- if (is.na(p)) which(is.na(par)) else which(!is.na(par) & par == p)
    kids <- kids[order(ids[kids])]
    for (k in kids) {
      ord <<- c(ord, k); depth <<- c(depth, d)
      rr <- if (is.na(r)) ids[k] else r
      root <<- c(root, rr)
      if (d < 50L) walk(ids[k], d + 1L, rr)
    }
  }
  walk(NA, 1L, NA)
  out <- df[ord, , drop = FALSE]
  out$depth <- depth
  out$root_id <- root
  out$root_color <- df$color[match(root, ids)]
  out$n_children <- vapply(out$id, function(i) sum(!is.na(par) & par == i), integer(1))
  out$has_children <- out$n_children > 0
  out
}

#' All descendant ids of code `id` (including `id` itself) in `df`.
#' @noRd
.code_descendants <- function(df, id) {
  out <- id; frontier <- id
  while (length(frontier)) {
    frontier <- df$id[!is.na(df$parent_id) & df$parent_id %in% frontier]
    frontier <- setdiff(frontier, out)
    out <- c(out, frontier)
  }
  out
}

#' "#RRGGBB" -> "rgba(r,g,b,a)" (light tint for subcode marks).
#' @noRd
.hex_rgba <- function(hex, alpha) {
  h <- sub("^#", "", hex)
  if (!grepl("^[0-9A-Fa-f]{6}$", h)) return(hex)
  v <- strtoi(substring(h, c(1, 3, 5), c(2, 4, 6)), 16L)
  sprintf("rgba(%d,%d,%d,%s)", v[1], v[2], v[3], format(alpha))
}

#' TRUE for a variable value that counts as "no value": NA, "" or only
#' white space (a column named "" breaks tibbles; stress test ST-12).
#' @noRd
.no_value <- function(v) is.na(v) | !nzchar(trimws(as.character(v)))

#' Column names for the value columns of a table whose first columns are
#' `fixed` (e.g. code, path, depth): unique among themselves and never equal
#' to a fixed column ("code" -> "code 1"). Audit A-10.
#' @noRd
.group_cols <- function(fixed, groups) {
  groups <- as.character(groups)
  if (length(groups) == 0) return(character())
  make.unique(c(fixed, groups), sep = " ")[-seq_along(fixed)]
}

#' Value columns of a qda_case_matrix() result and their labels for display:
#' the value itself (not the column name, which can be "code 1", audit
#' A-10), and for the column without a value "(ohne)" in the user's language
#' (audit F-5) -- or "(kein Wert)" if a real value already reads like that
#' (stress test ST-18).
#' @noRd
.cm_groups <- function(cm) {
  g <- attr(cm, "groups") %||% setdiff(names(cm), c("code", "path", "depth"))
  v <- attr(cm, "values")
  lab <- if (length(v) == length(g)) unname(v) else g
  none <- is.na(lab)
  if (!any(none) && length(attr(cm, "no_value"))) none <- g == attr(cm, "no_value")   # older objects
  if (any(none)) {
    real <- lab[!none]
    nl <- .t("(ohne)")
    if (nl %in% real) nl <- .t("(kein Wert)")
    lab[none] <- utils::tail(make.unique(c(real, nl), sep = " "), 1)
  }
  list(cols = g, labels = lab)
}

#' Join two texts (memo, paraphrase, ...) with a line break; NA counts as
#' empty, and a text that is already one of the lines of `x` is not added
#' again (two duplicate codings often carry the same memo).
#' @noRd
.join_txt <- function(x, y) {
  x <- if (length(x) == 0 || is.na(x)) "" else x; y <- if (length(y) == 0 || is.na(y)) "" else y
  if (!nzchar(y) || identical(x, y) || y %in% strsplit(x, "\n", fixed = TRUE)[[1]]) x
  else if (!nzchar(x)) y else paste(x, y, sep = "\n")
}

#' TRUE if `changes` (a list of .change_record() entries) has at least one entry and
#' no entry differs between before and after. Timestamps (created_at,
#' updated_at) are ignored; ids are compared, so rows that were re-created
#' with new ids count as a change (older undo steps refer to the old ids).
#' Events without snapshots (export, import, intercoder, ...) never count
#' as "no change".
#' @noRd
.no_change <- function(changes) {
  if (!is.list(changes) || length(changes) == 0) return(FALSE)
  same <- function(ch) {
    b <- ch$before; a <- ch$after
    if (!is.data.frame(b) || !is.data.frame(a)) return(FALSE)
    drop <- c("created_at", "updated_at")
    b <- b[, setdiff(names(b), drop), drop = FALSE]; a <- a[, setdiff(names(a), drop), drop = FALSE]
    rownames(b) <- NULL; rownames(a) <- NULL
    isTRUE(all.equal(b, a, check.attributes = FALSE)) && nrow(b) == nrow(a) && identical(names(b), names(a))
  }
  all(vapply(changes, function(ch) is.list(ch) && same(ch), logical(1)))
}
