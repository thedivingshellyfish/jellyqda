# Generates the survey test files in tests/testthat/fixtures/surveys/ and
# two examples in inst/extdata/ (survey_demo_de.csv, survey_demo.xlsx) ------
#
# DEMO FILES: FICTIONAL online surveys ("Studying and stress" / "Studium und
# Stress"), invented for testing jellyqda's survey import. All respondents,
# names and answers are invented. Each file imitates the export of one tool
# with its typical pitfalls:
#
#   sosci_de.csv       SoSci Survey: UTF-8 with BOM, semicolon, variable codes
#                      as headers (CASE, A101_01 ...), line breaks in answers,
#                      -9 = "not answered"
#   limesurvey_en.csv  LimeSurvey: comma, codes as headers (G01Q02), an
#                      "[other]" text column answered by few, "N/A", "-oth-"
#   qualtrics_en.csv   Qualtrics: THREE header rows (column name, question
#                      text, {"ImportId": ...})
#   google_forms_en.csv Google Forms: "Timestamp", question texts with commas
#                      as headers, multiple choice "a;b" in one cell
#   excel_de.csv       "CSV (Trennzeichen-getrennt)" from a German Excel:
#                      Windows-1252, semicolon, question texts with commas
#                      but without quotes, -99 and "k. A." in open answers
#   survey_de.tsv      tab separated, UTF-8
#   survey_de.xlsx     Excel: sheet "Antworten" + sheet "Codebuch", a date
#                      column, numbers; survey_de.xls and survey_de.ods are
#                      made from it with LibreOffice (if installed)
#   edge_cases.csv     duplicate ids, an empty row, emoji, quotes, a very long
#                      answer, an answer of blanks only, two columns with the
#                      same name, a (fictional) name for pseudonymising
#
#   LC_ALL=C.UTF-8 Rscript data-raw/make_survey_fixtures.R   (a UTF-8 locale is needed)

out <- file.path("tests", "testthat", "fixtures", "surveys")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
set.seed(7)

# ---- answer pools ------------------------------------------------------------
why_de <- c("Ich wollte schon immer mit Menschen arbeiten, deshalb Pflege.",
            "Mir machen Rätsel Spaß, und Informatik fühlt sich genauso an.",
            "Eine Lehrerin hat mich ermutigt. Ohne sie wäre ich nicht hier.",
            "Ich möchte an Klimafragen arbeiten, und das Fach gibt mir das Werkzeug.",
            "Ehrlich gesagt wusste ich nicht, was sonst. Es hat sich gut entwickelt.",
            "Die Berufsaussichten sind gut, und ich brauche ein sicheres Einkommen.",
            "Nach einem Freiwilligendienst im Krankenhaus war klar: Da gehöre ich hin.",
            "Ich bin gern draußen; die Feldarbeit hat den Ausschlag gegeben.",
            "Meine Eltern haben eine Gärtnerei, Umweltwissenschaft lag nahe.",
            "Ich habe zuerst Jura probiert und nach zwei Semestern gewechselt.",
            "Programmieren habe ich mir mit 14 selbst beigebracht.",
            "Ich wollte etwas Praktisches, das trotzdem wissenschaftlich ist.")
stress_de <- c("Alle Prüfungen in denselben zwei Wochen, kaum Pause dazwischen.",
               "15 Stunden Nebenjob pro Woche. Manche Wochen ist das zu viel.",
               "Gruppenarbeiten, bei denen nicht alle mitziehen.",
               "Das Gefühl, dass alle anderen den Stoff schneller verstehen.",
               "Drei Projektabgaben gleichzeitig am Semesterende.",
               "Ein bezahlbares Zimmer finden; ich pendle zwei Stunden am Tag.",
               "Referate vor dem ganzen Jahrgang.",
               "Nicht zu wissen, ob ich danach eine Stelle finde.",
               "Nachtdienste im Praxisteil und morgens dann Vorlesung.",
               "Die Finanzierung: BAföG reicht nicht, die Eltern können nicht helfen.",
               "Ständige Erreichbarkeit in den Gruppenchats, auch am Wochenende.",
               "Prüfungsangst, die mit jedem Semester schlimmer wird.")
help_de <- c("Mehr Zeit zwischen den Prüfungen.",
             "Aufgezeichnete Vorlesungen, damit ich nach der Arbeit nachholen kann.",
             "Eine Ansprechperson, die auf E-Mails auch antwortet.",
             "Ruhige Lernplätze auf dem Campus.",
             "Klare Kriterien für die Bewertung von Gruppenarbeiten.",
             "Finanzielle Unterstützung, die nicht vom Einkommen der Eltern abhängt.",
             "Mentoring durch Studierende aus höheren Semestern.",
             "Weniger, dafür sinnvollere Abgaben.",
             "Eine psychologische Beratung ohne drei Monate Wartezeit.",
             "Bessere Busverbindungen am Abend.",
             "Ein Semester ohne Anwesenheitspflicht für Berufstätige.",
             "Lerngruppen, die von der Hochschule organisiert werden.")
why_en <- c("I always liked solving puzzles, and computer science felt like that.",
            "My parents are nurses; I wanted to do something with people as well.",
            "Honestly, I did not know what else to study. It turned out well.",
            "I want to work on climate questions, and this field gives me the tools.",
            "A teacher at school encouraged me. Without her I would not be here.",
            "The job prospects are good, and I need a secure income.",
            "I volunteered in a hospital and knew this was my place.",
            "I like being outdoors; field work was the deciding point.",
            "I started with law and switched after two semesters.",
            "I taught myself programming at fourteen.",
            "I wanted something practical that is still science.",
            "My grandmother was a midwife, and her stories stayed with me.")
stress_en <- c("Exams all in the same two weeks, and no time to recover in between.",
               "Working 15 hours a week next to my studies. Some weeks it is too much.",
               "Group work where not everyone does their part.",
               "Feeling that everyone else understands the material faster than me.",
               "Deadlines for three projects at once at the end of the semester.",
               "Finding an affordable room; I commute two hours a day.",
               "Presentations in front of the whole year group.",
               "Not knowing whether I will find a job afterwards.",
               "Night shifts during the practical phase, then lectures in the morning.",
               "Money: the grant does not cover rent and food.",
               "Group chats that never stop, also at weekends.",
               "Exam anxiety that grows every semester.")
help_en <- c("More time between exams.", "Recorded lectures, so I can catch up after work.",
             "A contact person who actually answers emails.", "Quiet places to study on campus.",
             "Clear criteria for group work grades.",
             "Financial support that does not depend on my parents' income.",
             "Mentoring by students from higher semesters.", "Fewer but more meaningful assignments.",
             "Counselling without a three-month waiting list.", "Better evening buses.",
             "Part-time study options for people who work.", "Study groups organised by the university.")
n <- 12
pick <- function(v, k = n) v[sample(length(v), k, replace = length(v) < k)]
w <- function(df, file, ...) utils::write.table(df, file.path(out, file), row.names = FALSE, na = "", ...)

# ---- SoSci Survey (German) ---------------------------------------------------
sosci <- data.frame(CASE = as.character(100 + seq_len(n)), SERIAL = "", REF = "", QUESTNNR = "stress",
                    MODE = "interview", STARTED = format(as.POSIXct("2027-01-11 08:00", tz = "UTC") + seq_len(n) * 2711, "%Y-%m-%d %H:%M:%S"),
                    SD01 = as.character(sample(1:3, n, TRUE)), SD02 = as.character(sample(1:3, n, TRUE)),
                    A101_01 = pick(why_de), A102_01 = pick(stress_de), A103_01 = pick(help_de),
                    A104_01 = "", FINISHED = "1", TIME_SUM = as.character(sample(240:900, n)),
                    stringsAsFactors = FALSE, check.names = FALSE)
sosci$A102_01[2] <- "Prüfungen übereinander.\nUnd dann noch der Umzug."   # line break in an answer
sosci$A103_01[5] <- "-9"                                                    # not answered
sosci$A101_01[9] <- "-9"
sosci$A104_01[c(3, 7, 11)] <- c("Danke, dass ihr fragt. Ich hoffe, es ändert sich etwas.",
                                "Die Umfrage war etwas lang, aber wichtig.",
                                "Bitte auch die Teilzeitstudierenden mitdenken!")
con <- file(file.path(out, "sosci_de.csv"), "wb")
writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), con)                                 # UTF-8 BOM
close(con)
suppressWarnings(utils::write.table(sosci, file.path(out, "sosci_de.csv"), sep = ";", row.names = FALSE,
                                    append = TRUE, fileEncoding = "UTF-8", qmethod = "double"))

# ---- LimeSurvey (English) ----------------------------------------------------
lime <- data.frame(id = as.character(seq_len(n)), submitdate = format(as.POSIXct("2027-02-01 10:00", tz = "UTC") + seq_len(n) * 4000, "%Y-%m-%d %H:%M:%S"),
                   lastpage = "3", startlanguage = "en", seed = as.character(sample(1e8:2e8, n)),
                   G01Q01 = sample(c("A1", "A2", "A3"), n, TRUE),                           # age group (codes)
                   G01Q02 = sample(c("Computer science", "Nursing", "Environmental science", "-oth-"), n, TRUE),
                   `G01Q02[other]` = "",
                   G02Q03 = pick(why_en), G02Q04 = pick(stress_en), G02Q05 = pick(help_en),
                   stringsAsFactors = FALSE, check.names = FALSE)
oth <- which(lime$G01Q02 == "-oth-")
lime$`G01Q02[other]`[oth] <- rep(c("Social work and psychology as a double degree",
                                   "Landscape architecture after an apprenticeship as a gardener"), length.out = length(oth))
lime$G02Q05[c(4, 10)] <- "N/A"
w(lime, "limesurvey_en.csv", sep = ",", qmethod = "double", fileEncoding = "UTF-8")

# ---- Qualtrics (English, three header rows) ------------------------------------
qn <- 8
q <- data.frame(StartDate = format(as.POSIXct("2027-03-01 09:00", tz = "UTC") + seq_len(qn) * 3000, "%Y-%m-%d %H:%M:%S"),
                Status = "0", Progress = "100", Finished = "1",
                ResponseId = sprintf("R_demo%02dXyZ", seq_len(qn)),
                Q1 = pick(why_en, qn), Q2 = pick(stress_en, qn), Q3 = sample(c("1", "2", "3", "4", "5"), qn, TRUE),
                stringsAsFactors = FALSE)
labels <- c("Start Date", "Response Type", "Progress", "Finished", "Response ID",
            "Why did you choose your field of study?", "What causes you stress during your studies?",
            "How satisfied are you with your studies? (1-5)")
imports <- c('{"ImportId":"startDate","timeZone":"Europe/Berlin"}', '{"ImportId":"status"}', '{"ImportId":"progress"}',
             '{"ImportId":"finished"}', '{"ImportId":"_recordId"}', '{"ImportId":"QID1_TEXT"}', '{"ImportId":"QID2_TEXT"}',
             '{"ImportId":"QID3"}')
qq <- rbind(stats::setNames(as.list(labels), names(q)), stats::setNames(as.list(imports), names(q)), q)
w(qq, "qualtrics_en.csv", sep = ",", qmethod = "double", fileEncoding = "UTF-8")

# ---- Google Forms (English) ----------------------------------------------------
g <- data.frame(Timestamp = format(as.POSIXct("2027-01-20 18:00", tz = "UTC") + seq_len(n) * 1777, "%Y/%m/%d %I:%M:%S %p GMT+1"),
                `How old are you?` = sample(c("18-21", "22-25", "26 or older"), n, TRUE),
                `Why did you choose your field of study, and what has changed since?` = pick(why_en),
                `What causes you stress, if anything?` = pick(stress_en),
                `Which support do you use? (several answers possible)` =
                  sample(c("Counselling", "Mentoring", "Counselling;Study groups", "Study groups;Mentoring", "None"), n, TRUE),
                stringsAsFactors = FALSE, check.names = FALSE)
w(g, "google_forms_en.csv", sep = ",", qmethod = "double", fileEncoding = "UTF-8")

# ---- German Excel "CSV (Trennzeichen-getrennt)": Windows-1252 ----------------------
ex <- data.frame(Nr = as.character(seq_len(n)), Alter = as.character(sample(19:31, n, TRUE)),
                 Studiengang = sample(c("Pflege", "Informatik", "Umweltwissenschaft"), n, TRUE),
                 `Was hat dich am meisten belastet, und warum?` = pick(stress_de),
                 `Was hat dir geholfen, und was würdest du dir wünschen?` = pick(help_de),
                 stringsAsFactors = FALSE, check.names = FALSE)
ex[[4]][c(3, 8)] <- "-99"
ex[[5]][6] <- "k. A."
lines <- c(paste(names(ex), collapse = ";"),                                # Excel quotes only what needs it
           apply(ex, 1, function(r) paste(ifelse(grepl("[;\"\n]", r), paste0('"', gsub('"', '""', r), '"'), r), collapse = ";")))
writeBin(iconv(paste0(paste(lines, collapse = "\r\n"), "\r\n"), "UTF-8", "CP1252", toRaw = TRUE)[[1]],
         file.path(out, "excel_de.csv"))

# ---- TSV and Excel (German) ----------------------------------------------------
de <- data.frame(teilnehmer = sprintf("T%02d", seq_len(n)),
                 datum = as.Date("2027-01-15") + seq_len(n),
                 semester = sample(1:8, n, TRUE),
                 studiengang = sample(c("Pflege", "Informatik", "Umweltwissenschaft"), n, TRUE),
                 `Warum hast du dein Fach gewählt?` = pick(why_de),
                 `Was belastet dich im Studium?` = pick(stress_de),
                 `Was würde dir am meisten helfen?` = pick(help_de),
                 stringsAsFactors = FALSE, check.names = FALSE)
tsv <- de; tsv$datum <- format(tsv$datum)
w(tsv, "survey_de.tsv", sep = "\t", qmethod = "double", fileEncoding = "UTF-8")
codebook <- data.frame(Variable = names(de), Beschreibung = c("Kennung", "Datum der Teilnahme", "Fachsemester",
                                                              "Studiengang", "offene Frage 1", "offene Frage 2", "offene Frage 3"))
writexl::write_xlsx(list(Antworten = de, Codebuch = codebook), file.path(out, "survey_de.xlsx"))
if (nzchar(Sys.which("soffice"))) {
  for (fmt in c("xls", "ods")) {
    system2("soffice", c("--headless", "--convert-to", fmt, "--outdir", out, file.path(out, "survey_de.xlsx")),
            stdout = FALSE, stderr = FALSE, env = paste0("HOME=", tempdir()))   # LibreOffice needs a writable HOME
  }
}

# ---- edge cases ------------------------------------------------------------------
long <- paste(rep("Ich arbeite nachts in einer Bar und schlafe tagsüber, deshalb verpasse ich viele Vorlesungen.", 25), collapse = " ")
edge <- data.frame(id = c("E1", "E2", "E2", "E4", "", "E6", "E7"),
                   gruppe = c("A", "B", "A", "B", "", "A", "B"),
                   `Was belastet dich?` = c("Prüfungsangst 😟 vor jeder Klausur, seit dem ersten Semester.",
                                            'Mein Betreuer sagt immer "das wird schon", aber es wird nicht.',
                                            long, "   ", "", "Maria Schulz aus meiner Lerngruppe hilft mir sehr.",
                                            "Zu viele Abgaben; zu wenig Zeit; zu wenig Schlaf."),
                   `Was hilft dir?` = c("Sport am Abend.", "Gespräche mit Freundinnen und Freunden.", "", "Nichts, ehrlich gesagt.",
                                        "", "Die Lerngruppe mit Maria Schulz.", "Ein fester Wochenplan."),
                   `Was hilft dir?` = c("x", "y", "x", "y", "", "x", "y"),
                   stringsAsFactors = FALSE, check.names = FALSE)
w(edge, "edge_cases.csv", sep = ",", qmethod = "double", fileEncoding = "UTF-8")

# ---- examples for users (inst/extdata) -----------------------------------------------
utils::write.csv(tsv[, -2], file.path("inst", "extdata", "survey_demo_de.csv"), row.names = FALSE, fileEncoding = "UTF-8")
en <- utils::read.csv(file.path("inst", "extdata", "survey_demo.csv"), check.names = FALSE, colClasses = "character")
writexl::write_xlsx(list(answers = en), file.path("inst", "extdata", "survey_demo.xlsx"))
cat("written:", paste(list.files(out), collapse = ", "), "\n")
