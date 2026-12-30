> 🌐 **English** · [Deutsch](de/Rueckgaengig-und-Datensicherheit.md)

# Undo & data safety

## Undo and redo

**Ctrl+Z** undoes the last action, **Ctrl+Y** (or Ctrl+Shift+Z) redoes it.
The buttons at the top do the same.

<img src="../screenshots/17-rueckgaengig.png" alt="Undo and redo" width="400">

The **tooltip** of the buttons shows what would happen, e.g. *"Undo: Code
deleted: 'Ambivalence' (with 0 subcodes and 4 codings)"*. After deleting,
coding, renaming or re-coding, a notification with an **Undo** link appears:

<img src="../screenshots/17b-rueckgaengig-meldung.png" alt="Notification with an undo link" width="426">

**Everything that changes content** can be undone: codings, comments, memos,
codes (create, rename, move, merge, **delete** with subcodes, codings and
memos), variables, summary grid, segments, coding guidelines, Mayring fields
and automatic coding (one step). The history survives a restart. As in every
editor: after a new action, "redo" is empty.

An **import** can **not** be undone: the document stays in the project, and Ctrl+Z
takes back the action before it. So check the file before you import it, above all
for real names. [Merging](Team-work.md) too goes back only with the backup.

In text fields Ctrl+Z works as usual for the text in the field only.

```r
qda_undo(); qda_redo()
qda_history()      # what would be undone / redone next?
```

## Saving

**Every action is written to the project file immediately**; the top bar
shows "All saved · time". The **Save** button (Ctrl+S) additionally writes the
file to disk and creates a backup, e.g. before closing your
laptop.

Text you are typing in the summary grid, a memo, the fields of a coding, the coding
guideline or the Mayring table is saved with the button of the field or with **Save**
(Ctrl+S). If the project holds a newer text by then, that one stays, and a message
shows you your draft. After Ctrl+S you can go on writing at once: a new memo and the
coding guideline stay open. If jellyqda cannot write to the project file right now (e.g.
another program is using it), a message says so and your text stays in its field. **Reset layout** and **DE / EN** load
the page again: what you are just writing is saved first, and what belongs to nothing yet
is shown in a message afterwards (*new in 0.11.0.9033*).

The memo field of the coding bar keeps its text after Ctrl+S; it is saved with the code
or with **Save memo**. Names typed in the **Cases** window stay as well, until you click
the button next to them.

## Backups

- **Save** button, **Export ▾ → Create backup** or `qda_backup("../backups")`: ZIP with the project file and the originals of its documents (not those of other projects in the same folder).
- **Automatically** in the app after every 25 actions (adjustable: `qda_open(..., auto_snapshot = 50)`).
- **In R scripts** jellyqda writes a backup only if you name a folder:
  `qda_open("my-thesis.jellyqda", backup_dir = "../backups")` switches the automatic
  backups on, `qda_backup("../backups")` writes one now (*new in 0.11.0.9035*).
  Before, jellyqda chose a folder itself. If your folder cannot be written to,
  `qda_backup()` and `qda_merge()` stop, and a failed automatic backup gives one
  warning (*new in 0.11.0.9036*).
- Quitting with the red **X** also creates a backup. What you are just writing is saved
  first; if something belongs to nothing yet, a message shows it, and the next click
  quits (*new in 0.11.0.9034*).
- Location in the app: `jellyqda-backups/` **outside** the project folder (if that is not
  writable: inside the project folder). The last 10 of each project are
  kept. The file name holds the project, a short key of its folder and the time.
  Backups from before a merge (`_before-merge.zip`) stay until you delete them.
  If the merge changed nothing or was stopped by an error, none is left behind.
- If an automatic backup fails, for example because the disk is full, jellyqda
  says so. Older backups are kept.

To restore: unzip and open the `.jellyqda` file with `qda_open()`.

## Audit trail

Every action is stored with a time stamp in the project file: import, new
codes, codings, memos, undo … An action and its entry are saved together or not
at all. For the methods section of your thesis:

```r
qda_events()             # look at it in R
qda_export("audit", "exports")      # export as CSV
```

The descriptions are written in the language of the interface at the time
of the action.

## Privacy

- jellyqda makes **no internet connection**. The app only runs on your own
  computer (`127.0.0.1`), even though it is shown in the browser. This is
  checked by the automatic tests.
- All data stays in **your** project file; nothing is uploaded.
- Names can be replaced while importing, before the text is frozen – see
  [Pseudonymising while importing](Importing-documents.md#pseudonymising-while-importing).
- Merging a team member's project ([Team work](Team-work.md)) is not undone
  with Ctrl+Z; jellyqda writes a backup right before it.
- Do **not** commit interview data to git: jellyqda does not create a
  `.gitignore`. Add `*.jellyqda`, `originals/`, `exports/`, `jellyqda-backups/` and your
  transcripts to it yourself.
