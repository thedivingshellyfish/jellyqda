# UI action ↔ R function ↔ undo ↔ wiki

`ui_actions.py` reads every `observeEvent(input$...)` in `R/app_server*.R` and
makes one table: the button and its label, the `qda_*()` function that does
the same in R, whether the action changes the project (a write to its
database) and whether that change can be undone (an undo record
`log_event(changes = ...)`, `R/history.R`), and whether the label and the
function are in the wiki.

```bash
python3 dev/ui-map/ui_actions.py .
```
```bash
python3 dev/ui-map/ui_actions.py . --md /tmp/ui-actions.md
```
```bash
python3 dev/ui-map/ui_actions.py . --check
```

`--check` (run by `.github/workflows/depmap.yml`) fails if an action changes
the project without an undo step and is not listed in `ALLOWED_NO_UNDO`
with its reason (saving, undo/redo themselves, merging: a backup is written
first). A heuristic, not a proof: helpers are followed three levels deep,
strings and comments are ignored, inputs set from JavaScript have no label,
and "label in the wiki" only looks for the exact words.

State on 5 December 2026: 102 actions, 43 change the project, 40 of them can
be undone, the other 3 are explained; every one of them has a `qda_*()`
function.
