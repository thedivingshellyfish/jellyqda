#!/usr/bin/env python3
"""Build the interactive code map of jellyqda (website /architecture/, /de/architektur/).

    python3 dev/depmap/build_depmap.py ROOT SITE [--deps FILE] [--sha SHA]
    python3 dev/depmap/build_depmap.py ROOT --check

ROOT  the repository (R/, tests/, inst/app/www/, DESCRIPTION, website/)
SITE  the assembled website folder; writes SITE/architecture/index.html and
      SITE/de/architektur/index.html
--deps  JSON written by dev/depmap/package_deps.R (the dependency tree of the
        packages in Imports); without it the page shows no package tree
--check build into a temporary folder and fail (exit 1) if a file in R/ is
        missing from dev/depmap/groups.json, listed there twice or not at all
        present, has no header comment, a function is defined at the top
        level of two files, or the build itself breaks

Static analysis, no R needed: a function belongs to the file that defines it;
a file uses another file when it names one of that file's functions; package
use is counted from `pkg::fun` (NAMESPACE imports nothing, so that is
complete). Menu and footer are taken from the code maps overview that Hugo
built into SITE_DIR (maps/, de/karten/: same folder depth), so run it after Hugo.
"""
import collections
import datetime
import html
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
BASE_R = {"stats", "tools", "utils"}
COLS = ["browser", "app", "daten", "analyse", "ausgabe", "fundament", "pakete"]

# ---------------------------------------------------------------- analysis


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


# ---------------------------------------------------------------- graph


def build_graph(a, groups, deps):
    group_of = {f: k for k, v in groups.items() if not k.startswith("_") for f in v}
    nodes, edges = [], []
    for f in a["files"]:
        d = a["defs"][f]
        nodes.append(dict(id=f, g=group_of.get(f, "app"), n=a["src"][f].count("\n"),
                          h=header_comment(a["src"][f]),
                          ex=[x for x in d if x in a["exports"]],
                          fn=[x for x in d if x not in a["exports"]], de=len(d)))
        for t, w in sorted(a["calls"][f].items()):
            edges.append([f, t, w, "c"])
    use = collections.Counter()
    for f in a["files"]:
        for p, w in sorted(a["pkgs"][f].items()):
            edges.append([f, "pkg:" + p, w, "p"])
            use[p] += w
    for p in a["imports"] + a["suggests"]:
        kind = "base" if p in BASE_R else ("sug" if p in a["suggests"] else "imp")
        nodes.append(dict(id="pkg:" + p, g="pakete", n=use[p], kind=kind))
    for p, lines in a["assets"]:
        nodes.append(dict(id="www/" + p, g="browser", n=lines))
        base = os.path.basename(p)
        for f in a["files"]:
            if base in a["src"][f]:
                edges.append(["www/" + p, f, 1, "a"])
    tree = None
    if deps:
        pk = deps["packages"]
        direct = [p for p in deps["direct"] if p in pk]
        tree = dict(direct=direct,
                    pk={p: dict(v=str(v.get("version", "")),
                                d=sorted(x for x in (v.get("deps") or []) if x in pk))
                        for p, v in pk.items()})
    return dict(nodes=nodes, edges=edges, tests=a["tests"], tree=tree)


# ---------------------------------------------------------------- page

T = {
    "en": dict(
        lang="en", path="architecture/", other="../de/architektur/", other_label="DE",
        other_title="Deutsche Version", other_lang="de",
        title="Code map · jellyqda",
        desc="Interactive map of the jellyqda R package: which file calls which, which package each file uses, and the full package dependency tree. Rebuilt on every push.",
        eyebrow="For developers",
        h1="Code map: which file depends on which",
        lead="Every R file, browser file and package of jellyqda with all calls between them. <b>{a} of {n} R files call {f1}, {b} call {f2}.</b> Tap a file to see what it calls and who needs it.",
        lead_one="Every R file, browser file and package of jellyqda with all calls between them. <b>{a} of {n} R files call {f1}.</b> Tap a file to see what it calls and who needs it.",
        lead_none="Every R file, browser file and package of jellyqda with all calls between them. Tap a file to see what it calls and who needs it.",
        figs=["R files", "lines of R code", "functions, {x} exported", "links between R files", "CSS and JS files"],
        search="Search a file or function, e.g. qda_kwic",
        search_label="Search a file or function",
        layers="Show or hide columns:",
        calls="calls", called="is called by",
        cols=[["Browser", "inst/app/www"], ["App", "Shiny interface"], ["Data & coding", "project, import, codes"],
              ["Analysis", "queries, intercoder"], ["Output", "export, report, graphics"],
              ["Foundation", "helpers, language, undo"], ["R packages", "from DESCRIPTION"]],
        aria_map="Map of the jellyqda files in columns from browser to R packages, with every call between files as a line",
        hint="The coloured bar in each file shows its length in lines; for packages, the number of pkg:: calls. On narrow screens, swipe the map sideways.",
        pk_h="Packages: {d} direct, {i} come along",
        pk_sub="jellyqda names {d} packages itself in its DESCRIPTION (plus stats, tools and utils from base R); the other {i} are installed because those packages need them. shiny and DBI make up most of the calls.",
        tree_h="Which package brings which",
        tree_sub="Columns are steps away from jellyqda: what jellyqda imports itself, what those packages import, and so on. Tap a package to see everything it brings along and which of those come in only because of it.",
        tree_aria="Dependency tree of the packages jellyqda imports, in columns by distance from jellyqda",
        tree_none="The package tree is created when the website is built (dev/depmap/package_deps.R).",
        tree_cols=["imported by jellyqda", "step 2", "step 3", "step 4", "step 5", "step 6"],
        table=["Package", "pkg:: calls", "calls", "files"],
        method_h="How the map is made",
        method=[
            "<b>R files.</b> A function belongs to the file that defines it. When another file names it, that is a line. The numbers in the lists are how often that happens in the code.",
            "<b>Packages.</b> Counted are <code>pkg::function</code> calls. jellyqda's NAMESPACE imports nothing, so this count is complete. The package tree comes from the DESCRIPTION files (Depends, Imports, LinkingTo) of the installed packages.",
            "<b>Browser files.</b> All CSS and JS files are loaded by <code>.jellyqda_assets()</code> in app.R. The lines show in which R file a JS or CSS file is named, usually where both work together.",
            "<b>Tests.</b> Listed are test files that name functions of a file, including <code>testServer(.jellyqda_server)</code>. The map is rebuilt on every push to main; the check in <code>.github/workflows/depmap.yml</code> makes sure every new file in R/ gets a column.",
        ],
        stand="Built from commit {sha} on {date}. Source: dev/depmap/ in the repository.",
        js=dict(close="Close details", pkg="Package", base="base R", imp="imported directly", sug="suggested only (Suggests)",
                calls_in="calls in", files="files", used_by="Used by", lines="lines", functions="functions",
                js="JavaScript", css="CSS", loaded="Loaded with all other browser files by .jellyqda_assets() in app.R.",
                named_in="Named in", exported="Exported", internal="Internal", calls_n="Calls ({n} files)",
                called_n="Is called by ({n})", packages="Packages", www="Browser files named here",
                tests="Tests that name its functions", none="none", none_tests="none",
                found_none="Nothing found", in_="in", version="version", indirect="installed as a dependency",
                brings="Brings along ({n}, all steps)", only="Only there because of it ({n})",
                needed_by="Needed by", via="Comes into jellyqda via", direct="imported by jellyqda",
                tree_info="Package tree", step="step"),
    ),
    "de": dict(
        lang="de", path="de/architektur/", other="../../architecture/", other_label="EN",
        other_title="English version", other_lang="en",
        title="Code-Karte · jellyqda",
        desc="Interaktive Karte des R-Pakets jellyqda: welche Datei welche aufruft, welche Pakete jede Datei nutzt, und der ganze Paketbaum. Wird bei jedem Push neu gebaut.",
        eyebrow="Für Entwickler*innen",
        h1="Code-Karte: welche Datei hängt an welcher",
        lead="Jede R-Datei, jede Browser-Datei und jedes Paket von jellyqda, mit allen Aufrufen dazwischen. <b>{a} von {n} R-Dateien rufen {f1} auf, {b} rufen {f2} auf.</b> Tipp eine Datei an, um zu sehen, was sie aufruft und wer sie braucht.",
        lead_one="Jede R-Datei, jede Browser-Datei und jedes Paket von jellyqda, mit allen Aufrufen dazwischen. <b>{a} von {n} R-Dateien rufen {f1} auf.</b> Tipp eine Datei an, um zu sehen, was sie aufruft und wer sie braucht.",
        lead_none="Jede R-Datei, jede Browser-Datei und jedes Paket von jellyqda, mit allen Aufrufen dazwischen. Tipp eine Datei an, um zu sehen, was sie aufruft und wer sie braucht.",
        figs=["R-Dateien", "Zeilen R-Code", "Funktionen, {x} exportiert", "Verbindungen zwischen R-Dateien", "CSS- und JS-Dateien"],
        search="Datei oder Funktion suchen, z. B. qda_kwic",
        search_label="Datei oder Funktion suchen",
        layers="Spalten ein- und ausblenden:",
        calls="ruft auf", called="wird aufgerufen von",
        cols=[["Browser", "inst/app/www"], ["App", "Shiny-Oberfläche"], ["Daten & Codieren", "Projekt, Import, Codes"],
              ["Analyse", "Abfragen, Intercoder"], ["Ausgabe", "Export, Bericht, Grafik"],
              ["Fundament", "Helfer, Sprache, Undo"], ["R-Pakete", "aus der DESCRIPTION"]],
        aria_map="Karte der jellyqda-Dateien in Spalten von Browser bis R-Pakete, mit allen Aufrufen zwischen den Dateien als Linien",
        hint="Die farbige Leiste in jeder Datei zeigt ihre Länge in Zeilen, bei Paketen die Zahl der paket::-Aufrufe. Auf schmalen Bildschirmen lässt sich die Karte seitlich wischen.",
        pk_h="Pakete: {d} direkt, {i} kommen mit",
        pk_sub="jellyqda nennt {d} Pakete selbst in der DESCRIPTION (dazu stats, tools und utils aus Basis-R), die übrigen {i} werden mitinstalliert, weil diese Pakete sie brauchen. shiny und DBI machen den Großteil der Aufrufe aus.",
        tree_h="Welches Paket bringt welches mit",
        tree_sub="Die Spalten sind Schritte weg von jellyqda: was jellyqda selbst importiert, was diese Pakete importieren, und so weiter. Tipp ein Paket an, um zu sehen, was es alles mitbringt und was nur seinetwegen da ist.",
        tree_aria="Abhängigkeitsbaum der Pakete, die jellyqda importiert, in Spalten nach Abstand zu jellyqda",
        tree_none="Der Paketbaum entsteht beim Bauen der Website (dev/depmap/package_deps.R).",
        tree_cols=["von jellyqda importiert", "Schritt 2", "Schritt 3", "Schritt 4", "Schritt 5", "Schritt 6"],
        table=["Paket", "paket::-Aufrufe", "Aufrufe", "Dateien"],
        method_h="So entsteht die Karte",
        method=[
            "<b>R-Dateien.</b> Jede Funktion gehört zu der Datei, die sie definiert. Nennt eine andere Datei sie, entsteht eine Linie. Die Zahlen in den Listen zeigen, wie oft das im Code vorkommt.",
            "<b>Pakete.</b> Gezählt werden <code>paket::funktion</code>-Aufrufe. Die NAMESPACE von jellyqda importiert nichts, darum ist diese Zählung vollständig. Der Paketbaum kommt aus den DESCRIPTION-Dateien (Depends, Imports, LinkingTo) der installierten Pakete.",
            "<b>Browser-Dateien.</b> Alle CSS- und JS-Dateien lädt <code>.jellyqda_assets()</code> in app.R. Die Linien zeigen, in welcher R-Datei eine JS- oder CSS-Datei namentlich erwähnt wird, meist dort, wo beide zusammenarbeiten.",
            "<b>Tests.</b> Angegeben sind Testdateien, die Funktionen einer Datei nennen, auch über <code>testServer(.jellyqda_server)</code>. Die Karte wird bei jedem Push auf main neu gebaut; der Check in <code>.github/workflows/depmap.yml</code> sorgt dafür, dass jede neue Datei in R/ eine Spalte bekommt.",
        ],
        stand="Gebaut aus Commit {sha} vom {date}. Quelle: dev/depmap/ im Repository.",
        js=dict(close="Details schließen", pkg="Paket", base="Basis-R", imp="direkt importiert", sug="nur vorgeschlagen (Suggests)",
                calls_in="Aufrufe in", files="Dateien", used_by="Genutzt von", lines="Zeilen", functions="Funktionen",
                js="JavaScript", css="CSS", loaded="Wird mit allen anderen Browser-Dateien von .jellyqda_assets() in app.R geladen.",
                named_in="Erwähnt in", exported="Exportiert", internal="Intern", calls_n="Ruft auf ({n} Dateien)",
                called_n="Wird aufgerufen von ({n})", packages="Pakete", www="Browser-Dateien, die hier erwähnt werden",
                tests="Tests, die ihre Funktionen nennen", none="keine", none_tests="keine",
                found_none="Nichts gefunden", in_="in", version="Version", indirect="als Abhängigkeit mitinstalliert",
                brings="Bringt mit ({n}, alle Schritte)", only="Nur seinetwegen da ({n})",
                needed_by="Gebraucht von", via="Kommt in jellyqda über", direct="von jellyqda importiert",
                tree_info="Paketbaum", step="Schritt"),
    ),
}


def site_chrome(site, lang):
    """Menu (<header id="hdr">) and footer of the code maps overview built by
    Hugo (/maps/, /de/karten/), which sits at the same depth as the map. Its
    "Code maps" menu item stays marked: the map belongs to the maps. Without
    a built site (--check) a bare header and footer stand in."""
    page = os.path.join(site or "", "maps/index.html" if lang == "en" else "de/karten/index.html")
    if not site or not os.path.exists(page):
        return '<header id="hdr"></header>', "<footer></footer>"
    t = open(page, encoding="utf-8").read()
    head = re.search(r'<header id="hdr">.*?</header>', t, re.S).group(0)
    foot = re.search(r"<footer>.*?</footer>", t, re.S).group(0)
    # footer: "Code maps" links back to the overview instead of "this page"
    foot = foot.replace('<a href="./" aria-current="page">', '<a href="../maps/">' if lang == "en" else '<a href="../karten/">')
    # language switch: point to the other language of this page
    head = re.sub(r'<a class="pillbtn" href="[^"]*" title="[^"]*" lang="[^"]*">[A-Z]{2}</a>',
                  f'<a class="pillbtn" href="{T[lang]["other"]}" title="{T[lang]["other_title"]}" '
                  f'lang="{T[lang]["other_lang"]}">{T[lang]["other_label"]}</a>', head, count=1)
    return head, foot


def render(root, graph, lang, sha, date, site=None):
    t = T[lang]
    tpl = open(os.path.join(HERE, "template.html"), encoding="utf-8").read()
    rf = [n for n in graph["nodes"] if n["id"].endswith(".R")]
    indeg = collections.Counter(e[1] for e in graph["edges"] if e[3] == "c")
    top = indeg.most_common(2)   # fewer than two only in a (nearly) call-free code base
    lead_key = ("lead", "lead_one", "lead_none")[2 - len(top)]
    (f1, a), (f2, b) = (top + [("", 0), ("", 0)])[:2]
    direct = [n for n in graph["nodes"] if n["g"] == "pakete" and n.get("kind") == "imp"]
    n_ind = (len(graph["tree"]["pk"]) - len(graph["tree"]["direct"])) if graph["tree"] else None
    figs = [(len(rf), t["figs"][0]),
            (f"{sum(n['n'] for n in rf):,}".replace(",", "." if lang == "de" else ","), t["figs"][1]),
            (sum(n["de"] for n in rf), t["figs"][2].format(x=sum(len(n["ex"]) for n in rf))),
            (sum(1 for e in graph["edges"] if e[3] == "c"), t["figs"][3]),
            (sum(1 for n in graph["nodes"] if n["g"] == "browser"), t["figs"][4])]
    head, foot = site_chrome(site, lang)
    url = "https://thedivingshellyfish.github.io/jellyqda/"
    rep = {
        "LANG": lang, "TITLE": html.escape(t["title"]), "DESC": html.escape(t["desc"]),
        "CANON": url + t["path"], "EN": url + T["en"]["path"], "DE": url + T["de"]["path"],
        "OGLOCALE": "en_US" if lang == "en" else "de_DE",
        "ASSETS": "../assets/" if lang == "en" else "../../assets/",
        "ICON": "../" if lang == "en" else "../../",
        "HEADER": head, "FOOTER": foot,
        "EYEBROW": html.escape(t["eyebrow"]), "H1": html.escape(t["h1"]),
        "LEAD": t[lead_key].format(a=a, n=len(rf), f1=html.escape(f1), b=b, f2=html.escape(f2)),
        "FIGS": "".join(f"<div><strong>{v}</strong><span>{html.escape(l)}</span></div>" for v, l in figs),
        "SEARCH": html.escape(t["search"]), "SEARCH_LABEL": html.escape(t["search_label"]),
        "LAYERS": html.escape(t["layers"]), "ARIA_MAP": html.escape(t["aria_map"]),
        "HINT": html.escape(t["hint"]),
        "PK_H": html.escape(t["pk_h"].format(d=len(direct), i=n_ind if n_ind is not None else "…")),
        "PK_SUB": html.escape(t["pk_sub"].format(d=len(direct), i=n_ind if n_ind is not None else "…")),
        "TREE_H": html.escape(t["tree_h"]), "TREE_SUB": html.escape(t["tree_sub"]),
        "TREE_ARIA": html.escape(t["tree_aria"]), "TREE_NONE": html.escape(t["tree_none"]),
        "METHOD_H": html.escape(t["method_h"]),
        "METHOD": "".join(f"<p>{p}</p>" for p in t["method"]),
        "STAND": html.escape(t["stand"].format(sha=sha, date=date)),
    }
    strings = dict(t["js"], cols=t["cols"], calls=t["calls"], called=t["called"],
                   tree_cols=t["tree_cols"], table=t["table"])
    data = json.dumps(dict(g=graph, s=strings), ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    out = re.sub(r"%%([A-Z_0-9]+)%%", lambda m: rep[m.group(1)] if m.group(1) in rep else m.group(0), tpl)
    return out.replace("/*%%DATA%%*/null", data)


def commit_info(root, sha):
    sha = sha or os.environ.get("GITHUB_SHA", "")
    date = ""
    try:
        r = subprocess.run(["git", "-C", root, "log", "-1", "--format=%H %cs"], capture_output=True, text=True, check=True)
        h, date = r.stdout.split()
        sha = sha or h
    except Exception:
        pass
    return (sha or "unknown")[:7], date or datetime.date.today().isoformat()


def main(argv):
    if len(argv) < 2 or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 2
    root = argv[0]
    is_check = "--check" in argv
    deps_file = argv[argv.index("--deps") + 1] if "--deps" in argv else None
    sha = argv[argv.index("--sha") + 1] if "--sha" in argv else ""
    a = analyse(root)
    problems, groups = check(root, a)
    if problems:
        print("Code map check failed:\n  - " + "\n  - ".join(problems), file=sys.stderr)
        if is_check:
            return 1
    deps = None
    if deps_file:
        if os.path.exists(deps_file):
            deps = json.load(open(deps_file, encoding="utf-8"))
        else:
            print(f"warning: {deps_file} not found, building without the package tree", file=sys.stderr)
    graph = build_graph(a, groups, deps)
    sha, date = commit_info(root, sha)
    tmp = tempfile.TemporaryDirectory() if is_check else None
    site = tmp.name if tmp else argv[1]
    for lang in ("en", "de"):
        page = render(root, graph, lang, sha, date, None if is_check else site)
        if "%%" in re.sub(r"<script>.*?</script>", "", page, flags=re.S):
            print(f"unfilled placeholder in the {lang} page", file=sys.stderr)
            return 1
        out = os.path.join(site, T[lang]["path"], "index.html")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, "w", encoding="utf-8").write(page)
        print(f"wrote {out}")
    if tmp:
        tmp.cleanup()
    if is_check:
        print(f"code map ok: {len(a['files'])} R files, {len(graph['edges'])} links")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
