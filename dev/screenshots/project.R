# jellyqda :: dev/screenshots/project.R -- the demo project of the screenshots
#
# Builds a small, fictional project from three demo transcripts (demo/): a
# code system with subcodes, codings, variables, memos and two summaries.
# Code labels follow the language, so the German screenshots show German
# codes. Called by dev/screenshots/app.R (see dev/screenshots/README.md).
#
#   Rscript dev/screenshots/project.R <lang: en|de> <project file>

.shot_project <- function(lang = "en", path = file.path(tempfile(), "screenshots.jellyqda")) {
  de <- identical(lang, "de")
  L <- function(en, de_) if (de) de_ else en
  root <- normalizePath(".")
  qda_open(path)
  files <- file.path(root, "demo", sprintf("demo_interview_%smin.txt", c(10, 30, 60)))
  qda_import(files, segment = "speaker")
  src <- qda_sources()
  for (i in seq_len(nrow(src))) {
    qda_source_set_var(src$id[i], L("age", "Alter"), c("34", "29", "41")[i])
    qda_source_set_var(src$id[i], L("role", "Rolle"), c(L("developer", "Entwicklung"), L("project lead", "Projektleitung"),
                                                         L("developer", "Entwicklung"))[i])
  }
  cp <- qda_code_add(L("Career path", "Berufsweg"))$id
  sme <- qda_code_add(L("SME", "KMU"), parent = cp)$id
  why <- qda_code_add(L("Reason for change", "Wechselmotiv"), parent = cp)$id
  sal <- qda_code_add(L("Salary", "Gehalt"), parent = why)$id
  mot <- qda_code_add("Motivation")$id
  intr <- qda_code_add(L("intrinsic", "intrinsisch"), parent = mot)$id
  extr <- qda_code_add(L("extrinsic", "extrinsisch"), parent = mot)$id
  team <- qda_code_add(L("Team climate", "Teamklima"))$id
  # code whole sentences that start with a phrase, at most `n` per document
  code_phrase <- function(code, phrase, n = 2, docs = src$id) {
    for (s in docs) {
      txt <- DBI::dbGetQuery(qda_con(), "SELECT frozen_text FROM sources WHERE id = ?", params = list(s))$frozen_text
      at <- gregexpr(phrase, txt, fixed = TRUE)[[1]]
      if (at[1] < 0) next
      for (a in utils::head(at, n)) {
        stop_at <- regexpr("[.!?]", substring(txt, a))
        e <- a + stop_at - 1L
        suppressMessages(qda_code(s, code, start = a, end = e))
      }
    }
  }
  code_phrase(cp, "After my studies I worked for a large corporation", 1)
  code_phrase(sme, "In a small company I could take on responsibility", 2)
  code_phrase(why, "The switch was risky", 1)
  code_phrase(sal, "the salary was lower at first", 1, docs = src$id[1:2])
  code_phrase(mot, "What matters most to me", 1)
  code_phrase(intr, "I enjoy learning something new", 2)
  code_phrase(intr, "The freedom to decide", 1)
  code_phrase(extr, "Mentoring new colleagues", 1, docs = src$id[2:3])
  code_phrase(team, "lunch together on Fridays", 2)
  code_phrase(team, "trust is the most", 1)
  qda_summary_set(sme, src$id[1], L("Takes on responsibility early; the small company is a deliberate choice.",
                                    "Übernimmt früh Verantwortung; das kleine Unternehmen ist bewusst gewählt."))
  qda_summary_set(team, src$id[2], L("Shared lunches and open retrospectives carry the climate.",
                                     "Gemeinsames Mittagessen und offene Retrospektiven tragen das Klima."))
  qda_memo_add(L("After 3 interviews: split 'Reason for change' into money and responsibility?",
                 "Nach 3 Interviews: „Wechselmotiv“ in Geld und Verantwortung teilen?"),
               title = L("Research diary", "Forschungstagebuch"))
  invisible(path)
}

if (sys.nframe() == 0L) {
  a <- commandArgs(trailingOnly = TRUE)
  pkgload::load_all(".", quiet = TRUE)
  .shot_project(a[1] %||% "en", a[2] %||% file.path(tempfile(), "screenshots.jellyqda"))
}
