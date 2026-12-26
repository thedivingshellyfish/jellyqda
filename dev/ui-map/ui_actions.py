#!/usr/bin/env python3
"""UI action <-> R function <-> undo <-> wiki: one table for every action of the app.

    python3 dev/ui-map/ui_actions.py [JELLYQDA_DIR] [--md FILE] [--check]

Reads every shiny::observeEvent(input$...) in R/app_server*.R and reports
for each:
  - the button / input and its label (German, from the UI code),
  - the qda_*() functions it calls (the same action in R),
  - whether it changes the project (an SQL write in the handler or in a
    called function) and whether that change can be undone: log_event() with
    `changes =` (R/history.R) in the handler or in a called function,
  - whether the label appears in the German wiki and the function in the
    wiki page "R functions" (EN).
A heuristic, not a proof: helpers are followed three levels deep, inputs set
from JavaScript have no label. --check exits with 1 if an action writes to
the project without an undo step and is not listed in ALLOWED_NO_UNDO.
Standard library only.
"""
import re
import sys
from pathlib import Path

# writes that are on purpose not undoable (with the reason), see the table
ALLOWED_NO_UNDO = {
    "save_btn": "saves the file; nothing to undo",
    "undo_btn": "is the undo", "redo_btn": "is the redo",
    "survey_sheet": "only reads another sheet of the chosen file",
    "merge_go": "a backup is written first; undone by restoring it (the dialog says so)",
    "rescue_btn": "copies the whole project into a new file (old file is gone); texts being typed are saved in it as steps of their own",
}


def read(p):
    return p.read_text(encoding="utf-8")


def block_at(src, i, open_="{", close="}"):
    """The text of the {...} block (or (...) with open_="(") starting at or after index i."""
    j = src.index(open_, i)
    depth, k, q = 0, j, None
    while k < len(src):
        c = src[k]
        if q:
            if c == "\\":
                k += 2
                continue
            if c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "#":
            k = src.find("\n", k)
            if k < 0:
                break
            continue
        elif c == open_:
            depth += 1
        elif c == close:
            depth -= 1
            if depth == 0:
                return src[j:k + 1]
        k += 1
    return src[j:]


def functions(jq):
    """Top-level function name -> body, from R/*.R."""
    out = {}
    for f in sorted((jq / "R").glob("*.R")):
        src = read(f)
        for m in re.finditer(r"^([.\w]+)\s*<-\s*function\s*\(", src, re.M):
            try:
                out[m.group(1)] = block_at(src, m.end())
            except ValueError:
                pass
    return out


# a change of the project = a write to its SQLite database (exports and
# backups write files, not the project)
WRITE = re.compile(r"dbExecute|dbWriteTable|dbAppendTable|dbRemoveTable")
CALL = re.compile(r"(?<![\w.$])([.]?[A-Za-z][\w.]*)\s*\(")


def code_only(src):
    """R code without string literals and comments (example code in a help
    text is no call)."""
    out, k, q = [], 0, None
    while k < len(src):
        c = src[k]
        if q:
            if c == "\\":
                k += 2
                continue
            if c == q:
                q = None
                out.append('""')
        elif c in "\"'":
            q = c
        elif c == "#":
            n = src.find("\n", k)
            k = len(src) if n < 0 else n
            continue
        else:
            out.append(c)
        k += 1
    return "".join(out)


def traits(body, fns, depth=3, seen=None):
    """(writes, undo, logs) for a piece of code, following calls depth levels."""
    seen = seen or set()
    # VACUUM INTO only copies the project into another file (backup, rescue)
    body = re.sub(r'dbExecute\([^,"]+, "VACUUM INTO', '("', body)
    # copy_con: that copy inside a backup (.rename_originals(), R/backup.R), not the project
    body = code_only(re.sub(r"dbExecute\(copy_con,", "(", body))
    writes = bool(WRITE.search(body))
    undo = ".change_record(" in body or bool(re.search(r"changes\s*=\s*(list|c)\(", body))   # the undo record (R/history.R)
    logs = "log_event(" in body
    if depth:
        for name in set(CALL.findall(body)):
            if name in fns and name not in seen and name not in ("log_event", "qda_con", ".t"):
                seen.add(name)
                w, u, lg = traits(fns[name], fns, depth - 1, seen)
                writes, undo, logs = writes or w, undo or u, logs or lg
    return writes, undo, logs


def labels(jq):
    """input id -> German label, from actionButton/downloadButton/... calls."""
    out = {}
    for f in sorted((jq / "R").glob("app*.R")):
        src = read(f)
        for m in re.finditer(r'(?:actionButton|actionLink|downloadButton|checkboxInput|selectInput|fileInput|textInput)'
                             r'\(\s*"(\w+)"\s*,\s*(?:\.t\()?"((?:[^"\\]|\\.)*)"', src):
            out.setdefault(m.group(1), m.group(2).encode().decode("unicode_escape") if "\\u" in m.group(2) else m.group(2))
        # buttons written as HTML: data-* attributes sending an input are set
        # in JavaScript; only the id is known then
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    jq = Path(args[0] if args else ".").resolve()
    md = sys.argv[sys.argv.index("--md") + 1] if "--md" in sys.argv else None
    fns = functions(jq)
    labs = labels(jq)
    wiki_de = "\n".join(read(p) for p in sorted((jq / "docs" / "wiki" / "de").glob("*.md")))
    rfun = read(jq / "docs" / "wiki" / "R-functions.md")
    exported = set(re.findall(r"^export\((\w+)\)", read(jq / "NAMESPACE"), re.M))
    rows = []
    for f in sorted((jq / "R").glob("app_server*.R")):
        src = read(f)
        for m in re.finditer(r"observeEvent\(\s*input\$(\w+)", src):
            body = block_at(src, m.start(), "(", ")")      # the whole observeEvent(...) call
            called = sorted({c for c in CALL.findall(code_only(body)) if c.startswith("qda_") and c in exported})
            writes, undo, logs = traits(body, fns)
            lab = labs.get(m.group(1), "")
            plain = re.sub(r"\s*(…|\.\.\.)$", "", lab)
            rows.append(dict(file=f.name, input=m.group(1), label=lab, calls=called, writes=writes, undo=undo,
                             logs=logs, in_wiki=bool(plain) and plain in wiki_de,
                             r_doc=all(("`" + c + "(") in rfun for c in called) if called else None))
    bad = [r for r in rows if r["writes"] and not r["undo"] and r["input"] not in ALLOWED_NO_UNDO]
    lines = ["| file | input | label (DE) | R function | writes | undo | label in wiki (DE) | function in \"R functions\" |",
             "|---|---|---|---|---|---|---|---|"]
    yn = lambda x: "–" if x is None else ("yes" if x else "**no**")
    for r in rows:
        lines.append("| {file} | `{input}` | {label} | {calls} | {w} | {u} | {wk} | {rd} |".format(
            file=r["file"].replace("app_server_", "").replace(".R", ""), input=r["input"], label=r["label"] or "–",
            calls=", ".join("`%s()`" % c for c in r["calls"]) or "–",
            w="yes" if r["writes"] else "no",
            u=("yes" if r["undo"] else ("**no**" if r["writes"] else "–")) +
              (" (%s)" % ALLOWED_NO_UNDO[r["input"]] if r["input"] in ALLOWED_NO_UNDO and r["writes"] and not r["undo"] else ""),
            wk=yn(r["in_wiki"]) if r["label"] else "–", rd=yn(r["r_doc"])))
    summary = (f"{len(rows)} actions; {sum(r['writes'] for r in rows)} change the project, "
               f"{sum(r['writes'] and r['undo'] for r in rows)} of them undoable; "
               f"{len(bad)} without undo and not explained")
    text = "\n".join(lines) + "\n\n" + summary + "\n"
    if md:
        Path(md).write_text(text, encoding="utf-8")
    else:
        print(text)
    for r in bad:
        print(f"no undo: {r['file']} input${r['input']} ({r['label'] or 'set from JavaScript'})", file=sys.stderr)
    print(summary, file=sys.stderr)
    if "--check" in sys.argv:
        sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
