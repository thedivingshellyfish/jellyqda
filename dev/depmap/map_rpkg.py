"""Map of the jellyqda R package (website /architecture/, /de/architektur/).

Static analysis, no R needed: a function belongs to the file in R/ that
defines it; a file uses another file when it names one of that file's
functions; package use is counted from `pkg::fun` (NAMESPACE imports nothing,
so that is complete). Columns come from dev/depmap/groups.json, checked by
check() (build_depmap.py --check). The package tree comes from the JSON
written by dev/depmap/package_deps.R.
"""
import collections
import json
import os
import re

import maplib
from maplib import L

HERE = os.path.dirname(os.path.abspath(__file__))
BASE_R = {"stats", "tools", "utils"}
COLS = ["browser", "app", "daten", "analyse", "ausgabe", "fundament", "pakete"]
REPO = maplib.OWNER + "/jellyqda"


def strip_r(src):
    """R source without comments and string contents (quotes are kept)."""
    out, q, i, n = [], None, 0, len(src)
    while i < n:
        c = src[i]
        if q:
            if c == "\\":
                i += 2
                continue
            if c == q:
                q = None
                out.append(c)
            elif c == "\n":
                out.append(c)
        elif c in "\"'`":
            q = c
            out.append(c)
        elif c == "#":
            while i < n and src[i] != "\n":
                i += 1
            continue
        else:
            out.append(c)
        i += 1
    return "".join(out)


def strip_r_keep_backticks(src):
    # backtick names are identifiers, not strings: treat them as code
    return strip_r(src.replace("`", ""))


IDENT = re.compile(r"(?<![\w.$@:])([.A-Za-z][.\w]*)(?![\w.])(?!\s*=[^=])(?!\s*<-)")
DEF = re.compile(r"^([.A-Za-z][.\w]*)\s*(?:<-|=)\s*function\b", re.M)
PKG = re.compile(r"(?<![\w.])([A-Za-z][\w.]*):::?(?=[.A-Za-z`])")


def desc_field(text, name):
    m = re.search(r"^" + name + r":(.*?)(?=^\S|\Z)", text, re.M | re.S)
    if not m:
        return []
    return [re.sub(r"\(.*?\)", "", x, flags=re.S).strip() for x in m.group(1).split(",") if x.strip()]


def header_comment(src):
    lines = []
    for line in src.split("\n")[:8]:
        if line.startswith("#") and not line.startswith("#'"):
            lines.append(line.lstrip("# ").strip())
        elif lines:
            break
    text = " ".join(x for x in lines if x)
    if len(text) > 280:
        text = text[:270].rsplit(" ", 1)[0] + " …"
    return text


def analyse(root):
    rdir = os.path.join(root, "R")
    files = sorted(f for f in os.listdir(rdir) if f.endswith(".R"))
    src = {f: open(os.path.join(rdir, f), encoding="utf-8").read() for f in files}
    clean = {f: strip_r_keep_backticks(s) for f, s in src.items()}
    defs, owner, where = {}, {}, collections.defaultdict(list)
    for f, s in clean.items():
        defs[f] = DEF.findall(s)
        for d in defs[f]:
            owner.setdefault(d, f)
            where[d].append(f)
    # A function defined at the top level of two files: R keeps the one that
    # is collated last, the map would count it for the first file only.
    # check() reports it instead of choosing silently.
    dupes = {d: fs for d, fs in where.items() if len(fs) > 1}
    ns = open(os.path.join(root, "NAMESPACE"), encoding="utf-8").read()
    exports = set(re.findall(r"^export\(([^)]+)\)", ns, re.M))
    desc = open(os.path.join(root, "DESCRIPTION"), encoding="utf-8").read()
    imports, suggests = desc_field(desc, "Imports"), desc_field(desc, "Suggests")
    known_pkgs = set(imports) | set(suggests)

    calls, pkgs = {}, {}
    for f, s in clean.items():
        c = collections.Counter()
        for m in IDENT.finditer(s):
            o = owner.get(m.group(1))
            if o and o != f:
                c[o] += 1
        calls[f] = c
        pkgs[f] = collections.Counter(p for p in PKG.findall(s) if p in known_pkgs)

    tests = collections.defaultdict(dict)
    tdir = os.path.join(root, "tests", "testthat")
    for t in sorted(os.listdir(tdir)):
        if not t.endswith(".R"):
            continue
        s = strip_r_keep_backticks(open(os.path.join(tdir, t), encoding="utf-8").read())
        c = collections.Counter(owner[m.group(1)] for m in IDENT.finditer(s) if m.group(1) in owner)
        for f, w in c.items():
            tests[f][t] = w

    www_root = os.path.join(root, "inst", "app", "www")
    assets = []
    for dp, _, fns in os.walk(www_root):
        for x in fns:
            if x.endswith((".js", ".css")):
                p = os.path.relpath(os.path.join(dp, x), www_root).replace(os.sep, "/")
                assets.append((p, open(os.path.join(dp, x), encoding="utf-8").read().count("\n")))
    assets.sort()

    return dict(files=files, src=src, defs=defs, exports=exports, calls=calls, pkgs=pkgs,
                tests=tests, assets=assets, imports=imports, suggests=suggests, dupes=dupes)


def check(root, a):
    problems = []
    groups = json.load(open(os.path.join(HERE, "groups.json"), encoding="utf-8"))
    seen = collections.Counter(f for k, v in groups.items() if not k.startswith("_") for f in v)
    for k in groups:
        if not k.startswith("_") and k not in COLS:
            problems.append(f"groups.json: unknown column '{k}' (allowed: {', '.join(COLS[1:-1])})")
    for f in a["files"]:
        if seen[f] == 0:
            problems.append(f"R/{f} is missing in dev/depmap/groups.json: add it to one column")
        elif seen[f] > 1:
            problems.append(f"R/{f} is listed {seen[f]} times in dev/depmap/groups.json")
        if not a["src"][f].startswith("#") or not header_comment(a["src"][f]):
            problems.append(f"R/{f} has no header comment (first line '# jellyqda :: {f} -- …')")
    for f in seen:
        if f not in a["files"]:
            problems.append(f"dev/depmap/groups.json lists {f}, but R/{f} does not exist")
    for d, fs in sorted(a["dupes"].items()):
        places = ", ".join(f"R/{f}" for f in fs)
        problems.append(f"{d}() is defined more than once ({places}): R keeps only one of them, "
                        f"the code map counts it for R/{fs[0]}; rename or remove the others")
    return problems, groups




# ---------------------------------------------------------------- links


def rd_topics(root):
    """{function: Rd file name} from man/*.Rd, for links into the pkgdown reference."""
    out = {}
    mdir = os.path.join(root, "man")
    for f in sorted(os.listdir(mdir)) if os.path.isdir(mdir) else []:
        if f.endswith(".Rd"):
            for a in re.findall(r"\\alias\{([^}]+)\}", maplib.read(os.path.join(mdir, f))):
                out.setdefault(a, f[:-3])
    return out


def wiki_pages(root):
    """{lang: [(file name, title, text)]} of docs/wiki (pages, not _Sidebar/_Footer)."""
    out = {}
    for lang, sub in (("en", ""), ("de", "de")):
        d = os.path.join(root, "docs", "wiki", sub)
        pages = []
        for f in sorted(os.listdir(d)) if os.path.isdir(d) else []:
            if f.endswith(".md") and not f.startswith("_"):
                t = maplib.read(os.path.join(d, f))
                m = re.search(r"^#\s+(.+?)\s*$", t, re.M)
                pages.append((f[:-3], m.group(1) if m else f[:-3], t))
        out[lang] = pages
    return out


# ---------------------------------------------------------------- spec


def spec(root, deps=None):
    a = analyse(root)
    problems, groups = check(root, a)
    group_of = {f: k for k, v in groups.items() if not k.startswith("_") for f in v}
    dates = maplib.git_dates(root)
    topics = rd_topics(root)
    wiki = wiki_pages(root)
    sha, date = maplib.commit_info(root)

    nodes, edges = [], []
    for f in a["files"]:
        d = a["defs"][f]
        ex = [x for x in d if x in a["exports"]]
        fn = [x for x in d if x not in a["exports"]]
        chips = []
        if ex:
            chips.append(dict(title=L("Exported, with its reference page", "Exportiert, mit Referenzseite"),
                              items=[[x + "()", "~/dev/reference/" + topics[x] + ".html" if x in topics else "", "ex"] for x in ex]))
        if fn:
            chips.append(dict(title=L("Internal", "Intern"), items=[[x + "()", "", ""] for x in fn]))
        t = sorted(a["tests"].get(f, {}).items(), key=lambda kv: -kv[1])
        chips.append(dict(title=L("Tests that name its functions", "Tests, die ihre Funktionen nennen"),
                          items=[[f"{tf} {w}×", maplib.blob(REPO, "tests/testthat/" + tf), ""] for tf, w in t]))
        wk = {}
        for lang, pages in wiki.items():
            hit = [(name, title) for name, title, text in pages
                   if any(re.search(r"(?<![\w.])" + re.escape(x) + r"(?![\w.])", text) for x in ex)]
            pre = "~/wiki/" if lang == "en" else "~/wiki/de/"
            wk[lang] = [[title, pre + name + ".html", ""] for name, title in hit]
        if ex:
            chips.append(dict(title=L("In the wiki", "Im Wiki"), items=wk))
        nodes.append(dict(id=f, col=group_of.get(f, "app"), label=f, path="R/" + f,
                          n=a["src"][f].count("\n"), info=header_comment(a["src"][f]),
                          meta=[[L("Functions", "Funktionen"), L(f"{len(d)}, {len(ex)} of them exported", f"{len(d)}, davon {len(ex)} exportiert")]],
                          chips=chips, find=[x + "()" for x in d]))
        for to, w in sorted(a["calls"][f].items()):
            edges.append([f, to, w, "c"])
    use, files_of = collections.Counter(), collections.Counter()
    for f in a["files"]:
        for p, w in sorted(a["pkgs"][f].items()):
            edges.append([f, "pkg:" + p, w, "p"])
            use[p] += w
            files_of[p] += 1
    tree_pk = {}
    if deps:
        pk = deps["packages"]
        tree_pk = {p: dict(v=str(v.get("version", "")), d=sorted(x for x in (v.get("deps") or []) if x in pk))
                   for p, v in pk.items()}
    kinds_txt = {"base": L("base R", "Basis-R"), "sug": L("suggested only (Suggests)", "nur vorgeschlagen (Suggests)"),
                 "imp": L("imported directly", "direkt importiert")}
    listed = a["imports"] + a["suggests"]
    for p in listed:
        kind = "base" if p in BASE_R else ("sug" if p in a["suggests"] else "imp")
        meta = [[L("Kind", "Art"), kinds_txt[kind]]]
        if p in tree_pk and tree_pk[p]["v"]:
            meta.append([L("Version", "Version"), tree_pk[p]["v"]])
        nodes.append(dict(id="pkg:" + p, col="pakete", label=p, path=None, n=use[p],
                          unit=L("pkg:: calls", "paket::-Aufrufe"), dim=kind != "imp", meta=meta,
                          links=[] if kind == "base" else [["CRAN", f"https://cran.r-project.org/package={p}"]]))
    for p in sorted(set(tree_pk) - set(listed)):
        meta = [[L("Kind", "Art"), L("installed as a dependency", "als Abhängigkeit mitinstalliert")]]
        if tree_pk[p]["v"]:
            meta.append([L("Version", "Version"), tree_pk[p]["v"]])
        nodes.append(dict(id="pkg:" + p, col="pakete", label=p, path=None, n=0, unit="", off=True, meta=meta,
                          links=[["CRAN", f"https://cran.r-project.org/package={p}"]]))
    for p, lines in a["assets"]:
        src = maplib.read(os.path.join(root, "inst", "app", "www", p))
        nodes.append(dict(id="www/" + p, col="browser", label=os.path.basename(p), path="inst/app/www/" + p, n=lines,
                          info=maplib.header_comment(src, os.path.splitext(p)[1])))
        base = os.path.basename(p)
        for f in a["files"]:
            if base in a["src"][f]:
                edges.append(["www/" + p, f, 1, "a"])
    maplib.stamp(nodes, dates)

    rf = [n for n in nodes if n["col"] not in ("browser", "pakete")]
    indeg = collections.Counter(e[1] for e in edges if e[3] == "c")
    top = indeg.most_common(2)
    lead_en = "Every R file, browser file and package of jellyqda with all calls between them."
    lead_de = "Jede R-Datei, jede Browser-Datei und jedes Paket von jellyqda, mit allen Aufrufen dazwischen."
    if len(top) == 2:
        (f1, x1), (f2, x2) = top
        lead_en += f" <b>{x1} of {len(rf)} R files call {f1}, {x2} call {f2}.</b>"
        lead_de += f" <b>{x1} von {len(rf)} R-Dateien rufen {f1} auf, {x2} rufen {f2} auf.</b>"
    lead_en += " Tap a file to see what it calls, who needs it, its tests and where the wiki explains it."
    lead_de += " Tipp eine Datei an: was sie aufruft, wer sie braucht, ihre Tests und wo das Wiki sie erklärt."
    n_direct = sum(1 for n in nodes if n["id"].startswith("pkg:") and not n.get("dim") and not n.get("off"))
    n_ind = len(tree_pk) - len([p for p in deps["direct"] if p in tree_pk]) if deps else None
    nexp = sum(len([x for x in a["defs"][f] if x in a["exports"]]) for f in a["files"])
    figs = [[len(rf), L("R files", "R-Dateien")], [sum(n["n"] for n in rf), L("lines of R code", "Zeilen R-Code")],
            [sum(len(a["defs"][f]) for f in a["files"]), L(f"functions, {nexp} exported", f"Funktionen, {nexp} exportiert")],
            [sum(1 for e in edges if e[3] == "c"), L("links between R files", "Verbindungen zwischen R-Dateien")],
            [len(a["assets"]), L("CSS and JS files", "CSS- und JS-Dateien")]]
    ind = "…" if n_ind is None else n_ind
    return dict(
        key="rpkg", repo=REPO, sha=sha, date=date,
        path=dict(en="architecture/", de="de/architektur/"),
        short=L("R package", "R-Paket"),
        title=L("Map of the R package", "Karte des R-Pakets"),
        h1=L("jellyqda, the R package: which file depends on which", "jellyqda, das R-Paket: welche Datei hängt an welcher"),
        desc=L("Interactive map of the jellyqda R package: which file calls which, its tests, wiki pages and packages, and the full package tree. Rebuilt on every push.",
               "Interaktive Karte des R-Pakets jellyqda: welche Datei welche aufruft, ihre Tests, Wiki-Seiten und Pakete, und der ganze Paketbaum. Wird bei jedem Push neu gebaut."),
        lead=L(lead_en, lead_de),
        search=L("Search a file or function, e.g. qda_kwic", "Datei oder Funktion suchen, z. B. qda_kwic"),
        aria=L("Map of the jellyqda files in columns from browser to R packages, with every call between files as a line",
               "Karte der jellyqda-Dateien in Spalten von Browser bis R-Pakete, mit allen Aufrufen zwischen den Dateien als Linien"),
        metric=L("its length in lines; for packages, the number of pkg:: calls", "ihre Länge in Zeilen, bei Paketen die Zahl der paket::-Aufrufe"),
        cols=[dict(id="browser", color=0, own=True, label=L("Browser"), sub=L("inst/app/www")),
              dict(id="app", color=1, label=L("App"), sub=L("Shiny interface", "Shiny-Oberfläche")),
              dict(id="daten", color=2, label=L("Data & coding", "Daten & Codieren"), sub=L("project, import, codes", "Projekt, Import, Codes")),
              dict(id="analyse", color=3, label=L("Analysis", "Analyse"), sub=L("queries, intercoder", "Abfragen, Intercoder")),
              dict(id="ausgabe", color=4, label=L("Output", "Ausgabe"), sub=L("export, report, graphics", "Export, Bericht, Grafik")),
              dict(id="fundament", color=5, label=L("Foundation", "Fundament"), sub=L("helpers, language, undo", "Helfer, Sprache, Undo")),
              dict(id="pakete", color=6, own=True, label=L("R packages", "R-Pakete"), sub=L("from DESCRIPTION", "aus der DESCRIPTION"))],
        kinds=dict(c=dict(name=L("calls", "Aufrufe"), out=L("Calls", "Ruft auf"), **{"in": L("Is called by", "Wird aufgerufen von")}),
                   p=dict(name=L("packages", "Pakete"), out=L("Packages", "Pakete"), **{"in": L("Used by", "Genutzt von")}),
                   a=dict(name=L("browser files", "Browser-Dateien"), out=L("Named in", "Erwähnt in"), **{"in": L("Browser files named here", "Browser-Dateien, die hier erwähnt werden")}, count=False, dash=True)),
        nodes=nodes, edges=edges, figs=figs, default="coding.R",
        start=[["jellyqda-package.R", L("the big picture", "der Überblick")],
               ["open.R", L("one project = one file", "ein Projekt = eine Datei")],
               ["schema.R", L("the tables", "die Tabellen")],
               ["app.R", L("the app starts here", "hier startet die App")],
               ["coding.R", L("the heart: codings", "das Herz: Codierungen")]],
        tasks=[
            dict(q=L("Change a text of the app or the report", "Einen Text der App oder des Berichts ändern"),
                 a=L("Texts are written in German as <code>.t(\"…\")</code> and translated in the catalogues; only change the English line.",
                     "Texte stehen deutsch als <code>.t(\"…\")</code> im Code und werden in den Katalogen übersetzt; nur die englische Zeile ändern."),
                 nodes=["i18n_catalog_app.R", "i18n_catalog_analysis.R", "i18n_catalog_report.R", "i18n.R"]),
            dict(q=L("A new panel or button in the app", "Ein neues Panel oder ein neuer Knopf in der App"),
                 a=L("Layout in app_ui.R, the server part in the app_server_*.R file of that topic, look and browser logic in inst/app/www.",
                     "Aufbau in app_ui.R, der Server-Teil in der app_server_*.R-Datei des Themas, Aussehen und Browser-Logik in inst/app/www."),
                 nodes=["app_ui.R", "app_server.R", "app_helpers.R", "www/css/01-layout.css", "www/js/11-page-load.js"]),
            dict(q=L("A new table or column in the project file", "Eine neue Tabelle oder Spalte in der Projektdatei"),
                 a=L("Create it in schema.R, migrate old projects in open.R; undo and the audit trail need to know about it.",
                     "In schema.R anlegen, alte Projekte in open.R umziehen; Undo und das Protokoll müssen davon wissen."),
                 nodes=["schema.R", "open.R", "history.R", "events.R"]),
            dict(q=L("A new export format or something in the report", "Ein neues Exportformat oder etwas im Bericht"),
                 a=L("Exports in export.R (REFI-QDA in export_qdpx.R), the HTML report via render.R and the report_*.R files.",
                     "Exporte in export.R (REFI-QDA in export_qdpx.R), der HTML-Bericht über render.R und die report_*.R-Dateien."),
                 nodes=["export.R", "export_qdpx.R", "render.R", "report_cases.R"]),
            dict(q=L("A new analysis", "Eine neue Auswertung"),
                 a=L("The R function in analysis.R or query.R (exported, with roxygen docs and a test), then a place in app_server_analysis.R.",
                     "Die R-Funktion in analysis.R oder query.R (exportiert, mit roxygen-Doku und Test), dann ein Platz in app_server_analysis.R."),
                 nodes=["analysis.R", "query.R", "stats.R", "app_server_analysis.R"]),
            dict(q=L("A new file in R/", "Eine neue Datei in R/"),
                 a=L("Header comment <code># jellyqda :: name.R -- …</code> and a column in dev/depmap/groups.json, or the code-map check fails.",
                     "Kopfkommentar <code># jellyqda :: name.R -- …</code> und eine Spalte in dev/depmap/groups.json, sonst schlägt der Karten-Check fehl."),
                 nodes=["jellyqda-package.R", "utils.R"]),
        ],
        method=[
            L("<b>R files.</b> A function belongs to the file that defines it. When another file names it, that is a line; the numbers are how often that happens. Exported functions link to their page in the R function reference.",
              "<b>R-Dateien.</b> Jede Funktion gehört zu der Datei, die sie definiert. Nennt eine andere Datei sie, entsteht eine Linie; die Zahlen zeigen, wie oft. Exportierte Funktionen führen zu ihrer Seite in der Funktionsreferenz."),
            L("<b>Packages.</b> Counted are <code>pkg::function</code> calls; the NAMESPACE imports nothing, so the count is complete. The package tree comes from the DESCRIPTION files (Depends, Imports, LinkingTo) of the installed packages.",
              "<b>Pakete.</b> Gezählt werden <code>paket::funktion</code>-Aufrufe; die NAMESPACE importiert nichts, darum ist die Zählung vollständig. Der Paketbaum kommt aus den DESCRIPTION-Dateien (Depends, Imports, LinkingTo) der installierten Pakete."),
            L("<b>Browser files, tests, wiki.</b> A CSS or JS file is linked to the R file that names it. Tests and wiki pages are listed when they name a file's functions. Dates come from git: the last commit that changed a file.",
              "<b>Browser-Dateien, Tests, Wiki.</b> Eine CSS- oder JS-Datei hängt an der R-Datei, die sie nennt. Tests und Wiki-Seiten stehen dabei, wenn sie Funktionen einer Datei nennen. Die Daten kommen aus git: der letzte Commit, der eine Datei geändert hat."),
            L("<b>When.</b> Rebuilt on every push to main with the website. The check <code>code-map</code> fails when a new file in R/ has no column or header comment.",
              "<b>Wann.</b> Neu gebaut bei jedem Push auf main mit der Website. Der Check <code>code-map</code> schlägt fehl, wenn eine neue Datei in R/ keine Spalte oder keinen Kopfkommentar hat."),
        ],
        sources=[[L("R analysis", "R-Analyse"), "dev/depmap/map_rpkg.py"], [L("columns", "Spalten"), "dev/depmap/groups.json"],
                 [L("package tree", "Paketbaum"), "dev/depmap/package_deps.R"], [L("shared parts", "gemeinsame Teile"), "dev/depmap/maplib.py"],
                 [L("page", "Seite"), "dev/depmap/template.html"], [L("package section", "Paketteil"), "dev/depmap/extra_rpkg.js"],
                 [L("build", "Bau"), "dev/depmap/build_depmap.py"], [L("check", "Check"), ".github/workflows/depmap.yml"]],
        extra=dict(direct=[p for p in deps["direct"] if p in tree_pk] if deps else [], pk=tree_pk, t=dict(
            h=L(f"Packages: {n_direct} direct, {ind} come along", f"Pakete: {n_direct} direkt, {ind} kommen mit"),
            sub=L(f"jellyqda names {n_direct} packages itself in its DESCRIPTION; the other {ind} are installed because those need them. The bar shows how many pkg:: calls jellyqda makes.",
                  f"jellyqda nennt {n_direct} Pakete selbst in der DESCRIPTION; die übrigen {ind} kommen mit, weil diese sie brauchen. Die Leiste zeigt, wie viele paket::-Aufrufe jellyqda macht."),
            legend=L("Dashed: base R or only suggested (Suggests).", "Gestrichelt: Basis-R oder nur vorgeschlagen (Suggests)."),
            tree_h=L("Which package brings which", "Welches Paket bringt welches mit"),
            tree_sub=L("Columns are steps away from jellyqda. Tap a package to see everything it brings along and what comes in only because of it.",
                       "Die Spalten sind Schritte weg von jellyqda. Tipp ein Paket an, um zu sehen, was es mitbringt und was nur seinetwegen da ist."),
            tree_aria=L("Dependency tree of the packages jellyqda imports", "Abhängigkeitsbaum der Pakete, die jellyqda importiert"),
            tree_none=L("The package tree is made when the website is built (dev/depmap/package_deps.R).", "Der Paketbaum entsteht beim Bauen der Website (dev/depmap/package_deps.R)."),
            cols=L(["imported by jellyqda", "step 2", "step 3", "step 4", "step 5", "step 6"], ["von jellyqda importiert", "Schritt 2", "Schritt 3", "Schritt 4", "Schritt 5", "Schritt 6"]),
            step=L("step", "Schritt"),
            brings=L("Brings along ({n}, all steps)", "Bringt mit ({n}, alle Schritte)"),
            only=L("Only there because of it ({n})", "Nur seinetwegen da ({n})"),
            needed_by=L("Needed by", "Gebraucht von"), via=L("Comes into jellyqda via", "Kommt in jellyqda über"),
            direct=L("imported by jellyqda", "von jellyqda importiert"))),
    ), problems


def extra_js():
    return maplib.read(os.path.join(HERE, "extra_rpkg.js"))
