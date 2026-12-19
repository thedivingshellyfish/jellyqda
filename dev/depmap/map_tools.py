"""Maps of the family tools: assistant, converter, drift & play, demo.

All three browser tools are plain scripts that share one scope (the assistant
and converter are joined into one function by build.py, drift & play loads
them with <script> tags). So the analysis is the same as for R: a name
belongs to the file that defines it at the top level, a file uses another
file when it names one of its names. On top of that:
  styles   a CSS class defined in one CSS file and named in a script
  names    a page, build script, tool or workflow naming a file by its path
Text files with the same name in en/ and de/ are one node (both linked).
The demo is an R script: its links are the jellyqda functions it calls.
"""
import collections
import os
import re

import maplib
from maplib import L, T

REPOS = {"assistant": "jellyqda-assistant", "converter": "jellyqda-converter",
         "drift": "jellyqda-drift-and-play", "demo": "jellyqda-demo"}
PAGES = {"assistant": "https://thedivingshellyfish.github.io/jellyqda-assistant/",
         "converter": "https://thedivingshellyfish.github.io/jellyqda-converter/",
         "drift": "https://thedivingshellyfish.github.io/jellyqda-drift-and-play/",
         "demo": "https://thedivingshellyfish.github.io/jellyqda-demo/"}

KINDS = dict(
    c=dict(name=L("uses names", "nutzt Namen"), out=L("Uses names from", "Nutzt Namen aus"), **{"in": L("Its names are used by", "Seine Namen nutzen")}),
    s=dict(name=L("styles", "Styles"), out=L("Uses classes from", "Nutzt Klassen aus"), **{"in": L("Its classes are used by", "Seine Klassen nutzen")}, hidden=True, dash=True),
    n=dict(name=L("loads & names files", "lädt & nennt Dateien"), out=L("Loads or names", "Lädt oder nennt"), **{"in": L("Loaded or named by", "Geladen oder genannt von")}, count=False, dash=True),
)


class Builder:
    """Collects nodes (one or two files each) and finds the lines between them."""

    def __init__(self, key, root):
        self.key, self.root = key, root
        self.repo = maplib.OWNER + "/" + REPOS[key]
        self.files = maplib.git_files(root)
        self.dates = maplib.git_dates(root)
        self.sha, self.date = maplib.commit_info(root)
        self.nodes, self.edges = {}, []
        self.text = {}

    def read(self, f):
        if f not in self.text:
            self.text[f] = maplib.read(os.path.join(self.root, f))
        return self.text[f]

    def add(self, id, col, label, files, js=False, css=False, path=None, **kw):
        """files: [path] or [en path, de path] (a pair: same name, two languages)."""
        files = [f for f in files if f]
        main = files[0]
        n = dict(id=id, col=col, label=label, path=path or (main if len(files) == 1 or files[0] == files[-1] else L(files[0], files[1])), **kw)
        if "n" not in n:
            n["n"] = maplib.lines(self.read(main)) if len(files) == 1 else L(*[maplib.lines(self.read(f)) for f in files[:2]])
        if "info" not in n:
            ext = os.path.splitext(main)[1].lower()
            if len(files) == 2 and files[0] != files[1]:
                n["info"] = L(maplib.header_comment(self.read(files[0]), ext), maplib.header_comment(self.read(files[1]), ext))
            else:
                n["info"] = maplib.header_comment(self.read(main), ext)
        if len(files) == 2 and files[0] != files[1]:
            n.setdefault("chips", []).insert(0, dict(title=L("Files", "Dateien"),
                                                     items=[[f, maplib.blob(self.repo, f), ""] for f in files]))
        ds = [self.dates[f] for f in files if f in self.dates]
        if ds:
            d = max(ds)
            n["changed"], n["sha"] = d[0], d[1][:7]
        n["_files"], n["_js"], n["_css"] = files, js, css
        self.nodes[id] = n
        return n

    def edge(self, a, b, w, kind):
        if a != b and a in self.nodes and b in self.nodes:
            self.edges.append([a, b, w, kind])

    # ---- analyses
    def js_scope(self, props=False):
        """Lines between the script nodes of one shared scope."""
        clean, defs = {}, {}
        for id, n in self.nodes.items():
            if n["_js"]:
                clean[id] = "\n".join(maplib.strip_js(self.read(f)) for f in n["_files"])
                defs[id] = set(maplib.js_defs(clean[id]))
                if props:   # LABS.git = …, JQC.simple = … (drift & play)
                    defs[id] |= {"." + p for p in re.findall(r"^(?:window\.)?[A-Z][A-Za-z]*\.([A-Za-z_$][\w$]{3,})\s*=", clean[id], re.M)}
        owners = collections.defaultdict(list)
        for id, ds in defs.items():
            for d in ds:
                owners[d].append(id)
        for id, c in clean.items():
            cnt = collections.Counter()
            names = (m.group(1) for m in maplib.JS_IDENT.finditer(c))
            cnt.update(o for name in names if name not in defs[id] for o in owners.get(name, ()))
            if props:
                used_props = ("." + m.group(1) for m in re.finditer(r"\.([A-Za-z_$][\w$]{3,})\b", c))
                cnt.update(o for p in used_props if p not in defs[id] for o in owners.get(p, ()))
            for o, w in cnt.items():
                self.edge(id, o, w, "c")
        for id, ds in defs.items():
            names = sorted(d for d in ds if not d.startswith("."))
            if names:
                self.nodes[id].setdefault("chips", []).append(dict(title=L("Defines", "Definiert"), items=[[d, "", ""] for d in names]))
                self.nodes[id]["find"] = self.nodes[id].get("find", []) + names

    def css_use(self, users=None):
        """Script/page nodes that name a class defined in exactly one CSS node."""
        where = collections.defaultdict(set)
        for id, n in self.nodes.items():
            if not n["_css"]:
                continue
            for f in n["_files"]:
                for c in maplib.css_classes(self.read(f)):
                    where[c].add(id)
        only = {c: next(iter(s)) for c, s in where.items() if len(s) == 1}
        for id, n in self.nodes.items():
            if n["_css"] or not (n["_js"] or (users and id in users)):
                continue
            cnt = collections.Counter()
            for f in n["_files"]:
                for c, w in maplib.class_uses(self.read(f), set(only)).items():
                    cnt[only[c]] += w
            for o, w in cnt.items():
                self.edge(id, o, w, "s")

    def names(self, sources):
        """A page, build script, tool or workflow naming a file by its path."""
        for s in sources:
            if s not in self.nodes:
                continue
            t = "\n".join(self.read(f) for f in self.nodes[s]["_files"])
            for id, n in self.nodes.items():
                if id == s:
                    continue
                if any(re.search(r"(?<![\w./-])" + re.escape(p) + r"(?![\w-])", t) for p in self._name_forms(n)):
                    self.edge(s, id, 1, "n")

    def _name_forms(self, n):
        forms = set()
        for f in n["_files"]:
            forms.add(f)
            parts = f.split("/")
            if len(parts) > 1:
                forms.add("/".join(parts[1:]))     # src/js/x.js named as js/x.js
            if len(parts) > 2:
                forms.add("/".join(parts[-2:]))
        return [x for x in forms if len(x) > 6]

    def finish(self, **kw):
        merged = collections.Counter()
        for a, b, w, k in self.edges:
            merged[(a, b, k)] += w
        nodes = []
        for n in self.nodes.values():
            for k in ("_files", "_js", "_css"):
                n.pop(k, None)
            nodes.append(n)
        d = dict(key=self.key, repo=self.repo, sha=self.sha, date=self.date, kinds=KINDS,
                 path=dict(en=f"maps/{REPOS[self.key][len('jellyqda-'):]}/", de=f"de/karten/{REPOS[self.key][len('jellyqda-'):]}/"),
                 nodes=nodes, edges=[[a, b, w, k] for (a, b, k), w in sorted(merged.items())])
        d.update(kw)
        return d

    def pairs(self, pattern):
        """{name: [en file, de file]} for files matching pattern with (en|de) as group 1."""
        out = collections.defaultdict(lambda: [None, None])
        for f in self.files:
            m = re.match(pattern, f)
            if m:
                out[m.group(2)][0 if m.group(1) == "en" else 1] = f
        return {k: [v[0] or v[1], v[1] or v[0]] for k, v in sorted(out.items())}

    def tool_nodes(self, col, extra=()):
        """Build script, tools, workflows: one node each."""
        for f in self.files:
            if (f in ("build.py",) or f.startswith("tools/") or f.startswith(".github/workflows/") or f in extra) \
                    and f.endswith((".py", ".js", ".sh", ".yml", ".yaml", ".R", ".html")):
                self.add("f:" + f, col, f.split("/")[-1] if not f.startswith(".github") else "workflow " + f.split("/")[-1], [f])


def common(b, short_en, short_de, live):
    return dict(short=L(short_en, short_de),
                metric=L("its length in lines", "ihre Länge in Zeilen"),
                links=[[L("Open the tool", "Werkzeug öffnen"), live]])


def method(extra):
    """In: the text on what is special about this tool (from T or L). Out: the method texts of a tool map."""
    return [
        T("tools.method.names-the-scripts-share"),
        T("tools.method.styles-off-at-first"),
        extra,
        T("tools.method.when-rebuilt-with-the"),
    ]


SOURCES = [[L("tool analysis", "Werkzeug-Analyse"), "dev/depmap/map_tools.py"], [L("shared parts", "gemeinsame Teile"), "dev/depmap/maplib.py"],
           [L("page", "Seite"), "dev/depmap/template.html"], [L("build", "Bau"), "dev/depmap/build_depmap.py"]]


# ---------------------------------------------------------------- assistant

def assistant(root):
    b = Builder("assistant", root)
    for name, fs in b.pairs(r"src/content/(en|de)/(\d[^/]*\.js)$").items():
        b.add("t:" + name, "texts", name, fs, js=True)
    for name, fs in b.pairs(r"src/content/(en|de)/basics/([^/]+\.js)$").items():
        b.add("b:" + name, "basics", name, fs, js=True)
    for f in b.files:
        if re.match(r"src/js/[^/]+\.js$", f):
            b.add("js:" + f, "js", os.path.basename(f), [f], js=True)
        elif re.match(r"src/css/[^/]+\.css$", f):
            b.add("css:" + f, "css", os.path.basename(f), [f], css=True)
    b.add("f:src/shell.html", "build", "shell.html", ["src/shell.html"])
    b.tool_nodes("build")
    b.js_scope()
    b.css_use(users={"f:src/shell.html"})
    b.names(["f:build.py", "f:tools/check_tour.py", "f:tools/check_intercoder.js", "f:tools/family_footer.py",
             "f:.github/workflows/check-jellyqda.yml", "f:.github/workflows/pages.yml"])
    for id in [i for i in b.nodes if i.startswith(("t:", "b:", "js:", "css:"))]:
        b.edges.append(["f:build.py", id, 1, "n"])
    nt = sum(1 for n in b.nodes.values() if n["col"] in ("texts", "basics"))
    return b.finish(
        **common(b, "Assistant", "Assistenz", PAGES["assistant"]),
        title=L("Map of the assistant", "Karte der Assistenz"),
        h1=L("jellyqda assistant: which file depends on which", "jellyqda-Assistenz: welche Datei hängt an welcher"),
        desc=T("tools.assistant.interactive-map-of-the"),
        lead=T("tools.assistant.the-assistant-is-one", nt=nt),
        cols=[dict(id="texts", color=1, label=L("Texts", "Texte"), sub=L("src/content/en, de")),
              dict(id="basics", color=3, label=L("Basics modules", "Grundlagen-Module"), sub=L("src/content/*/basics")),
              dict(id="js", color=2, label=L("App logic", "App-Logik"), sub=L("src/js")),
              dict(id="css", color=0, label=L("Styles"), sub=L("src/css")),
              dict(id="build", color=5, label=L("Build & checks", "Build & Checks"), sub=L("build.py, tools/, workflows"))],
        figs=[[nt, L("text files, each in EN and DE", "Textdateien, je EN und DE")],
              [sum(1 for n in b.nodes.values() if n["col"] == "js"), L("script files", "Skriptdateien")],
              [sum(1 for n in b.nodes.values() if n["col"] == "css"), L("style files", "Style-Dateien")],
              [sum(1 for e in b.edges if e[3] == "c"), L("links by names", "Verbindungen über Namen")]],
        default="js:src/js/07-views.js",
        start=[["f:build.py", L("how the page is made", "wie die Seite entsteht")],
               ["js:src/js/09-router.js", L("the app starts here", "hier startet die App")],
               ["js:src/js/07-views.js", L("the views", "die Ansichten")],
               ["t:00-ui.js", L("interface texts", "Oberflächentexte")]],
        tasks=[
            dict(q=L("Change a text", "Einen Text ändern"), a=T("tools.assistant.the-file-in-src"),
                 nodes=["t:00-ui.js", "t:06-glossary.js", "t:07-literature.js"]),
            dict(q=L("A new basics module", "Ein neues Grundlagen-Modul"), a=T("tools.assistant.a-new-file-in"),
                 nodes=["b:00-list.js", "b:010-qda.js"]),
            dict(q=L("A new tour step", "Ein neuer Tour-Schritt"), a=T("tools.assistant.an-entry-with-a"),
                 nodes=["t:04-tour.js", "f:tools/check_tour.py"]),
            dict(q=L("A new diagram", "Ein neues Diagramm"), a=T("tools.assistant.drawing-in-src-js"),
                 nodes=["js:src/js/05-diagrams-analysis.js", "t:11-diagram-texts-analysis.js", "css:src/css/05-diagrams-analysis.css"]),
        ],
        method=method(T("tools.assistant.two-languages-build-py")),
        sources=SOURCES + [[L("how the assistant is built", "wie die Assistenz gebaut ist"), "README.md", b.repo]],
    )


# ---------------------------------------------------------------- converter

def converter(root):
    b = Builder("converter", root)
    order = re.findall(r'^\s*"([^"]+\.js)",', b.read("build.py"), re.M) if "build.py" in b.files else []
    cols = {"core": "base", "i18n": "base", "zip": "base", "xml": "base", "refi": "read", "text": "text",
            "model": "model", "sqlite": "sqlite", "ui": "ui"}
    for f in b.files:
        m = re.match(r"src/js/(?:([^/]+)/)?([^/]+\.js)$", f)
        if not m:
            continue
        rel = f[len("src/js/"):]
        meta = [[L("Folder", "Ordner"), m.group(1) or "src/js"]]
        if rel in order:
            meta.append([L("Place in JS_FILES", "Platz in JS_FILES"), f"{order.index(rel) + 1} / {len(order)}"])
        b.add("js:" + rel, cols.get(m.group(1), "ui"), rel, [f], js=True, meta=meta)
    for f in ("src/shell-head.html", "src/converter-body.html"):
        if f in b.files:
            b.add("f:" + f, "build", os.path.basename(f), [f], css=f.endswith("shell-head.html"))
    b.tool_nodes("build", extra=[f for f in b.files if f.startswith(("tests/", "testkit/")) and f.endswith((".js", ".py", ".sh", ".R"))])
    b.js_scope()
    b.css_use(users={"f:src/converter-body.html"})
    b.names([i for i in b.nodes if i.startswith("f:") and not i.startswith("f:src/")])
    n_js = sum(1 for i in b.nodes if i.startswith("js:"))
    return b.finish(
        **common(b, "Converter", "Converter", PAGES["converter"]),
        title=L("Map of the converter", "Karte des Converters"),
        h1=T("tools.converter.jellyqda-converter-from-refi"),
        desc=T("tools.converter.interactive-map-of-the"),
        lead=T("tools.converter.script-files-one-function", n_js=n_js),
        cols=[dict(id="base", color=5, label=L("Basics", "Grundlagen"), sub=L("core, i18n, zip, xml")),
              dict(id="read", color=1, label=L("1 Read", "1 Lesen"), sub=L("refi/")),
              dict(id="text", color=3, label=L("Text positions", "Textpositionen"), sub=L("text/")),
              dict(id="model", color=2, label=L("2 Model", "2 Modell"), sub=L("model/")),
              dict(id="sqlite", color=4, label=L("3 SQLite"), sub=L("sqlite/")),
              dict(id="ui", color=0, label=L("Page", "Seite"), sub=L("ui/, main.js")),
              dict(id="build", color=7, label=L("Build & tests", "Build & Tests"), sub=L("build.py, tests/, testkit/"))],
        figs=[[n_js, L("script files", "Skriptdateien")], [sum(1 for e in b.edges if e[3] == "c"), L("calls between files", "Aufrufe zwischen Dateien")],
              [sum(1 for i in b.nodes if i.startswith("f:tests") or i.startswith("f:testkit")), L("test files", "Testdateien")]],
        default="js:refi/read-project.js",
        start=[["js:main.js", L("entry point", "Einstieg")], ["js:ui/handle-file.js", L("one file, start to end", "eine Datei, von Anfang bis Ende")],
               ["js:refi/read-project.js", L("step 1", "Schritt 1")], ["js:model/build-model.js", L("step 2", "Schritt 2")],
               ["js:sqlite/sqlite-bytes.js", L("step 3", "Schritt 3")]],
        tasks=[
            dict(q=L("Read something new from REFI-QDA", "Etwas Neues aus REFI-QDA lesen"),
                 a=T("tools.converter.a-reader-in-refi"),
                 nodes=["js:refi/read-project.js", "js:model/build-model.js", "f:build.py"]),
            dict(q=L("Positions of codings are off", "Positionen von Codierungen stimmen nicht"),
                 a=T("tools.converter.text-how-the-export"),
                 nodes=["js:text/convert-text.js", "js:text/detect-counting.js", "js:text/detect-shift.js"]),
            dict(q=L("A text on the page", "Ein Text auf der Seite"), a=T("tools.converter.both-dictionaries-in-i18n"),
                 nodes=["js:i18n/texts-en.js", "js:i18n/texts-de.js", "js:i18n/tx.js"]),
            dict(q=L("Test a change", "Eine Änderung testen"), a=T("tools.converter.tests-roundtrip-run-sh"),
                 nodes=["f:tests/roundtrip/run.sh", "f:tests/donated/check.js"]),
        ],
        method=method(T("tools.converter.one-function-per-file")),
        sources=SOURCES + [[L("how the converter is built", "wie der Converter gebaut ist"), "README.md", b.repo]],
    )


# ---------------------------------------------------------------- drift & play

def drift(root):
    b = Builder("drift", root)
    cols = {"core": "core", "views": "views", "labs": "labs", "games": "games", "extras": "extras"}
    for f in b.files:
        if f.startswith("vendor/"):
            continue
        m = re.match(r"js/(?:([^/]+)/)?([^/]+\.js)$", f)
        if m:
            b.add("js:" + f, cols.get(m.group(1), "core"), f[3:], [f], js=True)
        elif re.match(r"content/.+\.js$", f) or f == "data/jq-data.js":
            b.add("js:" + f, "content", f, [f], js=True,
                  **({"info": T("tools.drift.generated-by-tools-build")} if f.startswith("data/") else {}))
        elif re.match(r"css/[^/]+\.css$", f):
            b.add("css:" + f, "css", os.path.basename(f), [f], css=True)
    b.add("f:index.html", "pages", "index.html", ["index.html"], info=T("tools.drift.page-skeleton-english-loads"))
    b.tool_nodes("pages")
    if any(f.startswith("vendor/") for f in b.files):
        b.add("f:vendor", "pages", "vendor/", ["vendor/README.md"], path="vendor", dir=True)
    b.js_scope(props=True)
    b.css_use()
    b.names(["f:index.html"] + [i for i in b.nodes if i.startswith("f:tools") or i.startswith("f:.github")])
    nj = sum(1 for i in b.nodes if i.startswith("js:js/"))
    return b.finish(
        **common(b, "drift & play", "drift & play", PAGES["drift"]),
        title=L("Map of drift & play", "Karte von drift & play"),
        h1=T("tools.drift.jellyqda-drift-play-which"),
        desc=T("tools.drift.interactive-map-of-jellyqda"),
        lead=T("tools.drift.script-files-without-a", nj=nj),
        cols=[dict(id="content", color=6, own=True, label=L("Content & data", "Inhalte & Daten"), sub=L("content/, data/")),
              dict(id="core", color=1, label=L("Core", "Kern"), sub=L("js/core, router.js")),
              dict(id="views", color=2, label=L("Views", "Ansichten"), sub=L("js/views")),
              dict(id="labs", color=3, label=L("Labs", "Labore"), sub=L("js/labs")),
              dict(id="games", color=4, label=L("Jellyfish", "Quallen"), sub=L("js/games")),
              dict(id="extras", color=7, label=L("Learning games", "Lernspiele"), sub=L("js/extras")),
              dict(id="css", color=0, label=L("Styles"), sub=L("css/")),
              dict(id="pages", color=5, label=L("Page & tools", "Seite & Werkzeuge"), sub=L("index.html, tools/"))],
        figs=[[nj, L("script files", "Skriptdateien")], [sum(1 for i in b.nodes if i.startswith("css:")), L("style files", "Style-Dateien")],
              [sum(1 for e in b.edges if e[3] == "c"), L("links by names", "Verbindungen über Namen")]],
        default="js:js/router.js",
        start=[["f:index.html", L("load order", "Ladereihenfolge")], ["js:js/router.js", L("which view is shown", "welche Ansicht erscheint")],
               ["js:js/core/08-rahmen.js", L("tabs and view()", "Reiter und view()")], ["js:content/grundlagen.js", L("the lessons", "die Lektionen")]],
        tasks=[
            dict(q=L("Change a lesson", "Eine Lektion ändern"), a=T("tools.drift.lessons-are-objects-in"),
                 nodes=["js:content/grundlagen.js", "js:content/jellyqda.js", "js:content/en/inhalte.js"]),
            dict(q=L("A new lab", "Ein neues Labor"), a=T("tools.drift.a-file-in-js"),
                 nodes=["js:js/labs/00-gemeinsam.js", "f:index.html"]),
            dict(q=L("A new bug for the bug hunt", "Ein neuer Bug für die Bug-Jagd"),
                 a=T("tools.drift.the-list-bugs-in"),
                 nodes=["js:js/extras/bug-jagd.js"]),
            dict(q=L("New jellyqda version", "Neue jellyqda-Version"), a=T("tools.drift.python3-tools-build-data"),
                 nodes=["f:tools/build_data.py", "js:data/jq-data.js"]),
            dict(q=L("A text without English version", "Ein Text ohne englische Fassung"),
                 a=T("tools.drift.interface-texts-in-js"),
                 nodes=["js:js/core/00-en.js", "js:js/core/00-sprache.js", "f:tools/i18n_check.js"]),
        ],
        method=method(T("tools.drift.properties-too-labs-and")),
        sources=SOURCES + [[L("how drift & play is built", "wie drift & play gebaut ist"), "README.md", b.repo]],
    )


# ---------------------------------------------------------------- demo

def demo(root, jq_root):
    import map_rpkg
    b = Builder("demo", root)
    for f in b.files:
        if f.startswith("app/data/"):
            b.add("f:" + f, "data", os.path.basename(f), [f], info=T("tools.demo.fictional-interview-of-the"))
    if "app/app.R" in b.files:
        src = b.read("app/app.R")
        clean = map_rpkg.strip_r_keep_backticks(src)
        defs = map_rpkg.DEF.findall(clean)
        b.add("f:app/app.R", "app", "app.R", ["app/app.R"], chips=[dict(title=L("Defines", "Definiert"), items=[[d + "()", "", ""] for d in defs])], find=defs,
              info=maplib.header_comment(src, ".r"))
    for f in ("loader/index.html", "README.md", "README.de.md"):
        if f in b.files:
            b.add("f:" + f, "pages", f, [f])
    b.tool_nodes("publish")
    # jellyqda functions the demo calls: one node each, linked to the reference
    topics = map_rpkg.rd_topics(jq_root)
    if "f:app/app.R" in b.nodes:
        try:
            ra = map_rpkg.analyse(jq_root)
            owner = {d: f for f, ds in ra["defs"].items() for d in ds}
            exports = ra["exports"]
        except Exception:
            owner, exports = {}, set()
        used = collections.Counter()
        for m in re.finditer(r"(?:jellyqda:::?)?(?<![\w.])([.A-Za-z][.\w]*)\s*\(", clean):
            fn = m.group(1)
            if fn in owner and fn not in defs:
                used[fn] += 1
        for fn, w in sorted(used.items()):
            id = "jq:" + fn
            links = [[L("Reference", "Referenz"), f"~/dev/reference/{topics[fn]}.html"]] if fn in topics else []
            links.append([L("In the R package map", "In der Karte des R-Pakets"), "~/" + "architecture/#" + re.sub(r"[^A-Za-z0-9]+", "-", owner[fn]).strip("-")])
            b.nodes[id] = dict(id=id, col="jq", label=fn + "()", path="R/" + owner[fn], repo=maplib.OWNER + "/jellyqda", n=0, unit="",
                               info=L(f"{'Exported' if fn in exports else 'Internal'} function of jellyqda, defined in R/{owner[fn]}.",
                                      f"{'Exportierte' if fn in exports else 'Interne'} Funktion von jellyqda, definiert in R/{owner[fn]}."),
                               links=[[L(lab["en"], lab["de"]) if isinstance(lab, dict) else lab, u] for lab, u in links],
                               _files=[], _js=False, _css=False)
            b.edge("f:app/app.R", id, w, "c")
        # links between localised link labels are dicts already; keep them
    if "f:app/app.R" in b.nodes and re.search(r"[\"']data[\"'/]", src):
        for i in [i for i in b.nodes if i.startswith("f:app/data/")]:
            b.edge("f:app/app.R", i, 1, "n")
    b.names(["f:app/app.R", "f:loader/index.html"] + [i for i in b.nodes if i.startswith("f:.github") or i.startswith("f:tools")])
    kinds = dict(KINDS, c=dict(name=L("calls jellyqda", "ruft jellyqda auf"), out=L("Calls", "Ruft auf"), **{"in": L("Called by", "Aufgerufen von")}),
                 n=dict(KINDS["n"], hidden=False))
    nj = sum(1 for i in b.nodes if i.startswith("jq:"))
    return b.finish(
        **common(b, "Demo", "Demo", PAGES["demo"]),
        title=L("Map of the demo", "Karte der Demo"),
        h1=L("jellyqda demo: the app in the browser", "jellyqda Demo: die App im Browser"),
        desc=T("tools.demo.interactive-map-of-the"),
        lead=T("tools.demo.a-small-repository-the", nj=nj),
        kinds=kinds,
        cols=[dict(id="data", color=6, label=L("Sample data", "Beispieldaten"), sub=L("app/data")),
              dict(id="app", color=1, label=L("App"), sub=L("app/app.R")),
              dict(id="jq", color=2, label=L("jellyqda functions", "jellyqda-Funktionen"), sub=L("from the R package", "aus dem R-Paket")),
              dict(id="pages", color=0, label=L("Loading page & docs", "Ladeseite & Doku"), sub=L("loader/, README")),
              dict(id="publish", color=5, label=L("Publishing", "Veröffentlichen"), sub=L("workflow, tools/"))],
        figs=[[nj, L("jellyqda functions called", "aufgerufene jellyqda-Funktionen")],
              [sum(1 for i in b.nodes if i.startswith("f:app/data/")), L("fictional interviews", "erfundene Interviews")]],
        default="f:app/app.R",
        start=[["f:app/app.R", L("the demo", "die Demo")], ["f:.github/workflows/pages.yml", L("how it gets online", "wie sie online kommt")],
               ["f:loader/index.html", L("the loading page", "die Ladeseite")]],
        tasks=[
            dict(q=L("Change the sample project", "Das Beispielprojekt ändern"), a=T("tools.demo.build-demo-in-app"),
                 nodes=["f:app/app.R"]),
            dict(q=L("The demo does not start", "Die Demo startet nicht"), a=T("tools.demo.the-loading-page-shows"),
                 nodes=["f:loader/index.html", "f:.github/workflows/pages.yml"]),
        ],
        method=[
            T("tools.demo.jellyqda-functions-a-function"),
            T("tools.demo.loads-names-a-file"),
            T("tools.demo.when-rebuilt-with-the"),
        ],
        sources=SOURCES + [[L("what is in the demo", "was in der Demo steckt"), "README.md", b.repo]],
    )


def spec(key, path, jq_root=None):
    if key == "demo":
        return demo(path, jq_root)
    return {"assistant": assistant, "converter": converter, "drift": drift}[key](path)
