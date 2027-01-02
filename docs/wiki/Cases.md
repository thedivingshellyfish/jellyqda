> 🌐 **English** · [Deutsch](de/Faelle.md)

# Cases

*New in version 0.10.0.*

A **case** is what you want to compare: a person, a team, an organisation, a
school. Very often a case is simply one interview – then
[document variables](Importing-documents.md#document-variables) are
all you need. Cases are for the situations where that does not fit:

| Situation | What belongs to the case |
|---|---|
| a person was interviewed twice (longitudinal study), or interview + field notes on the same team | **several whole documents** |
| a group interview or focus group: every participant is a case | **passages** of one document – the turns of each speaker |
| an organisation with several interviewees | several documents (one case "organisation") – and each person can still be compared via document variables |

A document can belong to several cases, and a case can have its own
**case variables** (e.g. *site = North*, *age group = 30–39*), independent of
the document variables. Codings count for a case when they lie in one of its
documents or passages.

<img src="../screenshots/47-faelle.png" alt="Cases dialog: create a case, assign documents and passages, case variables" width="800">

## Creating cases in the app

In the documents panel: **Cases …**. The dialog has three parts:

1. **Create** – type a name, tick *with the open document* if the open
   document belongs to it, **Create case**.
2. **Build many at once**
   - **One case per speaker (open document)**: for group interviews. Every
     speaker label at the start of a segment (`B1:`, `[00:03:10] Anna:`)
     becomes a case with all turns of that person; interviewer labels (`I`,
     `Interviewer`, `Moderator`, `Mod` …) are left out. Segment the document by speaker
     turns first ([Segments](Segments.md)). Paragraphs without a label belong
     to the speaker before them (*new in 0.12.0.9000*), also a note of the
     transcriber: take it out with **×** if it does not belong there. A label is
     **one word**: after "Mr Smith:", "[Person B]:", "??:" or "B1 (laughs):" jellyqda
     does not know who speaks, leaves these paragraphs out and says so
     (*more ways to write a speaker since 0.12.0.9001*, *"??:", "int.:" and "Voice from
     the back:" since 0.12.0.9002*, *"female voice:", "tn 3:" and "B2?:yes" since
     0.12.0.9003*, *"female respondent 2:" since 0.12.0.9004*). Mark them and assign them yourself. Labels
     such as `B1` or `PersonB` are the easiest.
     **Only the start of a segment counts:** if somebody else speaks in it, too,
     jellyqda names the segment (*new in 0.12.0.9001*). Segment the document by
     speaker turns or split the segment by hand, and click again. Another click
     takes nothing out of a case: jellyqda then names the passages that still hold
     words of somebody else (*new in 0.12.0.9003*). Take them out with **×**.
     If the label in the first segment stands below a heading, the segment is in no
     case, and jellyqda says so (*new in 0.12.0.9002*): split it before the label.
     There, it knows a name such as "Anna:" only if it comes again or a label such
     as "I:" stands above it.
     **Look through the new cases:** a paragraph that begins with one word and a
     colon ("Important: …") counts as a person of its own, unless it is a heading
     above the first time stamp. And several words that are used only once and are not
     all written like a name ("the mother:", "Everybody at once:") look like the
     beginning of a sentence and stay with the speaker before.
     **Cases made before 0.12.0.9000:** click the button again. It adds the
     missing paragraphs; then make your comparisons and reports again.
     **Cases made with 0.12.0.9000 to 0.12.0.9003:** delete them and make them again
     if the transcript has such labels. In these versions paragraphs could go to the
     wrong person, and another click takes nothing out. **Deleting a case also
     deletes its variables and its description.** If you have added some, keep the
     case and take the wrong passages out with **×**.
   - **One case per value** of a document variable: give the documents a
     variable that names the case (e.g. `person = P07` on both interviews of
     P07), choose the variable, click – one case per value, with the
     documents as a whole.
3. **Edit case** – choose the case, then
   - **Assign the open document** or **Assign the marked passage** (mark the
     text in the document first, then open the dialog),
   - **×** takes a document or passage out of the case,
   - set and delete **case variables**, rename, delete the case.

Every step can be undone with **Ctrl+Z**. At the bottom, *All cases* lists
every case with its documents, passages and variables.

## Comparing cases

In the **code matrix**, *Columns* now also offers

- **Cases** – one column per case,
- **Case variable: …** – one column per value of a case variable (e.g. North
  vs. South), with the number of cases per column.

<img src="../screenshots/48-matrix-faelle.png" alt="Code matrix with the columns of a case variable" width="420">

A coding that belongs to two cases of the same group counts once for the
group. The [query](Analysis.md#query-codes-combined-and--or--not) can be
limited to cases as well (in R: `qda_query(..., case = "Person A")`).

## Cases in the report and in exports

- The **report** has a section *Cases*: every case with what belongs to it
  and its variables, codes per case (up to 12 cases) and codes per value of
  each case variable.
- **Export all** writes `cases_<time>.csv`: one row per document or passage
  of a case, with the case variables as columns.
- The **REFI-QDA export** (`.qdpx`) contains the cases with their documents,
  passages and variables, so MAXQDA, ATLAS.ti or NVivo know them too.

## In R

```r
qda_case_add("Person A", sources = c("int_p01_wave1.docx", "int_p01_wave2.docx"))
qda_case_set_var("Person A", "site", "North")
qda_case_assign("Person A", "group_2.txt", segment = c(4, 9, 15))   # turns in a group interview
qda_cases()                                       # all cases with their variables
qda_case_members("Person A")                      # what belongs to a case

qda_cases_from_speakers("group_1.txt")            # group interview: one case per speaker
qda_cases_from_variable("person")                 # one case per value of a document variable

qda_case_matrix(unit = "case")                    # codes x cases
qda_case_matrix("site", unit = "case")            # codes x values of a case variable
qda_query(all = c("Workload", "Leadership"), case = "Person A")
```

A case variable called like a column of `qda_cases()` (`id`, `name`, `description`,
`documents`, `passages`, `sources`) has the column `id 1` there; in `qda_case_matrix()` it
keeps its name. Up to 0.11.0.9033 such a variable mixed up cases: please make comparisons,
reports and QDPX exports from then again (*new in 0.11.0.9034*).

Further: `qda_case_update()` (rename, description), `qda_case_unassign()`,
`qda_case_del_var()`, `qda_case_delete()`.
