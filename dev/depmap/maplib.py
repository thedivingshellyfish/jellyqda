"""Shared parts of the code maps (dev/depmap): reading sources, small static
analysers for JavaScript and CSS, git dates, links to GitHub, and the page
itself (template.html, with the menu and footer of the Hugo site).

A map is a plain dict (a "spec"), built by one module per map (map_*.py):

    key      short name, e.g. "assistant"
    path     {"en": "maps/assistant/", "de": "de/karten/assistant/"}
    repo     "thedivingshellyfish/jellyqda-assistant" (GitHub links)
    title, h1, desc, lead          {"en": ..., "de": ...}; lead may hold <b>
    cols     [{"id", "label": {en,de}, "sub": {en,de}}]   left to right
    nodes    [{"id", "col", "label", "path" (in repo) or None, "repo" (other
              repo), "live" (URL of the page it becomes), "n" (bar), "info"
              (header comment), "meta": [[{en,de}, text]], "chips": [{"title":
              {en,de}, "items": [[text, url or "", strong?]]}], "changed",
              "sha"}]
    edges    [[from, to, weight, kind]]
    kinds    {kind: {"out": {en,de}, "in": {en,de}, "hidden": bool}}
    metric   {en,de}: what the bar in each node shows
    figs     [[value, {en,de}]]
    start    [[node id, {en,de}]]           "start here"
    tasks    [{"q": {en,de}, "a": {en,de}, "nodes": [ids]}]   "where do I change what"
    method   [{en,de}]                       how the map is made (HTML)
    sources  [[label, repo path]]            files that make the map (linked)
    default  node selected at first
    extra    optional dict for map-specific blocks (the R package tree)
"""
import collections
import datetime
import html
import json
import os
import re
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
SITE_URL = "https://thedivingshellyfish.github.io/"
GH = "https://github.com/"
OWNER = "thedivingshellyfish"


# ---------------------------------------------------------------- files

def read(path):
    """A file's text. A tracked file that is not on disk (the website workflow
    moves docs/ aside before pkgdown runs) is read from git (HEAD) instead."""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except FileNotFoundError:
        top = os.path.dirname(os.path.abspath(path))
        while top != os.path.dirname(top) and not os.path.exists(os.path.join(top, ".git")):
            top = os.path.dirname(top)
        rel = os.path.relpath(os.path.abspath(path), top).replace(os.sep, "/")
        r = subprocess.run(["git", "-C", top, "show", "HEAD:" + rel], capture_output=True)
        if r.returncode != 0:
            raise
        return r.stdout.decode("utf-8", errors="replace")


# long texts of the maps in both languages (see T() below)
TEXTS = json.loads(read(os.path.join(HERE, "texts.json")))


def git_files(root, exclude=()):
    """Files tracked by git (falls back to a walk without .git)."""
    try:
        r = subprocess.run(["git", "-C", root, "ls-files"], capture_output=True, text=True, check=True)
        files = [x for x in r.stdout.splitlines() if x]
    except Exception:
        files = []
        for dp, dn, fn in os.walk(root):
            dn[:] = [d for d in dn if d != ".git"]
            files += [os.path.relpath(os.path.join(dp, f), root).replace(os.sep, "/") for f in fn]
    return sorted(f for f in files if not any(f.startswith(e) for e in exclude))


def lines(text):
    return text.count("\n") + (0 if text.endswith("\n") or not text else 1)


def git_dates(root):
    """{path: (date, sha)} of the last commit that touched each file; empty
    for a shallow clone (its dates would all be the clone date)."""
    try:
        if subprocess.run(["git", "-C", root, "rev-parse", "--is-shallow-repository"],
                          capture_output=True, text=True).stdout.strip() != "false":
            return {}
        r = subprocess.run(["git", "-C", root, "log", "--format=@%H %cs", "--name-only", "--no-renames"],
                           capture_output=True, text=True, check=True)
    except Exception:
        return {}
    out, cur = {}, None
    for ln in r.stdout.splitlines():
        if ln.startswith("@"):
            sha, date = ln[1:].split()
            cur = (date, sha)
        elif ln and cur and ln not in out:
            out[ln] = cur
    return out


def commit_info(root):
    try:
        r = subprocess.run(["git", "-C", root, "log", "-1", "--format=%H %cs"], capture_output=True, text=True, check=True)
        sha, date = r.stdout.split()
        return sha, date
    except Exception:
        return os.environ.get("GITHUB_SHA", "unknown"), datetime.date.today().isoformat()


def blob(repo, path, ref="main"):
    return f"{GH}{repo}/blob/{ref}/{path}"


def tree(repo, path, ref="main"):
    return f"{GH}{repo}/tree/{ref}/{path}"


def history(repo, path, ref="main"):
    return f"{GH}{repo}/commits/{ref}/{path}"


# ---------------------------------------------------------------- comments

_DECOR = re.compile(r"^[\s=*\-–—·#/]*$")


def _slash_comment_lines(text):
    """The leading // comment lines of a JS/CSS file, without the //; a
    "use strict" line or a blank line may follow the comment."""
    body = []
    for ln in text.splitlines():
        line = ln.strip()
        if line.startswith("//"):
            body.append(line[2:])
            continue
        if line in ('"use strict";', "'use strict';", "") and not body:
            continue
        break
    return body


def _hash_comment_lines(text):
    """The leading # comment lines of an R/shell/YAML/TOML file, without the
    #; a #! line is skipped, roxygen lines (#') end the comment."""
    body = []
    for ln in text.splitlines():
        if ln.startswith("#!"):
            continue
        if ln.startswith("#") and not ln.startswith("#'"):
            body.append(ln.lstrip("#"))
            continue
        if body or ln.strip():
            break
    return body


def header_comment(text, ext, limit=300):
    """The first comment block of a file as one line of plain text."""
    t = text.lstrip("﻿")
    body = []
    if ext in (".js", ".css", ".scss"):
        m = re.match(r"\s*/\*+(.*?)\*/", t, re.S)
        body = m.group(1).splitlines() if m else _slash_comment_lines(t)
    elif ext in (".py",):
        m = re.match(r'(?:#![^\n]*\n)?\s*(?:"""|\'\'\')(.*?)(?:"""|\'\'\')', t, re.S)
        if m:
            body = m.group(1).splitlines()
        else:
            body = [ln[1:] for ln in t.splitlines()[:12] if ln.startswith("#") and not ln.startswith("#!")]
    elif ext in (".r", ".sh", ".yml", ".yaml", ".toml"):
        body = _hash_comment_lines(t)
    elif ext in (".html", ".gotmpl", ".xml"):
        m = re.search(r"\{\{-?\s*/\*(.*?)\*/\s*-?\}\}", t[:4000], re.S) or re.search(r"<!--(.*?)-->", t[:4000], re.S)
        if m:
            body = m.group(1).splitlines()
    elif ext == ".md":
        m = re.search(r"^title:\s*(.+)$", t, re.M) if t.startswith("---") else None
        if m:
            return m.group(1).strip().strip('"\'')
        m = re.search(r"^#\s+(.+)$", t, re.M)
        return m.group(1).strip() if m else ""
    words = []
    for ln in body:
        s = ln.strip().lstrip("*").strip()
        if not s or _DECOR.match(s) or s.startswith("@"):
            continue
        words.append(s)
    out = re.sub(r"\s+", " ", " ".join(words)).strip()
    if len(out) > limit:
        out = out[:limit - 8].rsplit(" ", 1)[0] + " …"
    return out


# ---------------------------------------------------------------- JavaScript

def strip_js(src):
    """JavaScript without comments and string contents; the code inside
    ${...} of template literals is kept (it calls functions too)."""
    out, i, n = [], 0, len(src)
    stack = []          # template literal nesting: brace depth at each ${
    depth = 0
    mode = None         # None, "'", '"', "`"
    while i < n:
        c = src[i]
        if mode in ("'", '"'):
            if c == "\\":
                i += 2
                continue
            if c == mode or c == "\n":
                mode = None
                out.append(c)
            i += 1
            continue
        if mode == "`":
            if c == "\\":
                i += 2
                continue
            if c == "`":
                mode = None
                out.append(c)
            elif c == "$" and i + 1 < n and src[i + 1] == "{":
                stack.append(depth)
                mode = None
                out.append(" ")
                i += 2
                depth += 1
                continue
            elif c == "\n":
                out.append(c)
            i += 1
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            j = src.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append("\n" * src.count("\n", i, j))
            i = j
            continue
        if c in "'\"`":
            mode = c
            out.append(c)
            i += 1
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if stack and depth == stack[-1]:
                stack.pop()
                mode = "`"
                out.append(" ")
                i += 1
                continue
        out.append(c)
        i += 1
    return "".join(out)


JS_DEF = re.compile(r"^(?:export\s+)?(?:async\s+)?(?:function\s*\*?\s*([A-Za-z_$][\w$]*)|(?:const|let|var|class)\s+([A-Za-z_$][\w$]*))", re.M)
JS_DEF_MULTI = re.compile(r"^(?:var|let|const)\s+([^;=\n]+?)\s*[=;]", re.M)
JS_WIN = re.compile(r"^window\.([A-Za-z_$][\w$]*)\s*=", re.M)
JS_IDENT = re.compile(r"(?<![\w$.])([A-Za-z_$][\w$]*)(?![\w$])")
JS_SKIP = set("""function var let const class return if else for while do switch case break continue new this typeof
instanceof in of try catch finally throw delete void true false null undefined async await yield default export import
from window document console Math JSON Object Array String Number Boolean Date Promise Set Map RegExp Error localStorage
setTimeout clearTimeout setInterval requestAnimationFrame parseInt parseFloat isNaN encodeURIComponent decodeURIComponent
navigator location history event e i j k n x y s t a b c d el""".split())


def js_defs(clean):
    names = set()
    for m in JS_DEF.finditer(clean):
        names.add(m.group(1) or m.group(2))
    for m in JS_DEF_MULTI.finditer(clean):
        for part in m.group(1).split(","):
            p = part.strip().split("=")[0].strip()
            if re.fullmatch(r"[A-Za-z_$][\w$]*", p):
                names.add(p)
    names |= set(JS_WIN.findall(clean))
    return sorted(n for n in names if n and n not in JS_SKIP and len(n) > 1)


def js_uses(clean, owners, me):
    """Counter {file: n}: how often this file names definitions of other files.
    owners: {name: [files]} (a name defined in two language files counts for both)."""
    c = collections.Counter()
    for m in JS_IDENT.finditer(clean):
        for o in owners.get(m.group(1), ()):
            if o != me:
                c[o] += 1
    return c


def css_classes(text):
    t = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    t = re.sub(r"\{[^{}]*\}", "{}", t)            # declarations away, selectors stay
    return set(re.findall(r"\.([A-Za-z][\w-]{2,})", t))


def class_uses(raw, classes):
    """Counter of CSS class names that appear as words in strings / attributes."""
    c = collections.Counter()
    for groups in re.findall(r"""class(?:Name)?\s*[=:]\s*["'`]([^"'`]+)|classList\.(?:add|remove|toggle|contains)\(\s*["'`]([^"'`]+)|["'`]([\w\- ]{3,80})["'`]""", raw):
        c.update(w for chunk in groups for w in chunk.split() if w in classes)
    return c


# ---------------------------------------------------------------- page

def _rebase(fragment, depth):
    """Make the relative links of a header/footer taken from a page one level
    up work `depth` levels deeper."""
    if depth <= 0:
        return fragment
    pre = "../" * depth

    def fix(m):
        attr, q, url = m.group(1), m.group(2), m.group(3)
        if re.match(r"^([a-z][\w+.-]*:|#|/|data:)", url):
            return m.group(0)
        return f"{attr}={q}{pre}{url}{q}"
    return re.sub(r'\b(href|src)=(["\'])([^"\']*)\2', fix, fragment)


def site_chrome(site, lang, rebase, other_href, other_title, other_label, other_lang):
    """Menu and footer of the code maps overview that Hugo built (maps/,
    de/karten/). Its "Code maps" menu item stays marked: every map belongs to
    the maps. `rebase` = how many folders deeper the map page sits. Without a
    built site (--check) a bare header and footer stand in."""
    page = os.path.join(site or "", "maps/index.html" if lang == "en" else "de/karten/index.html")
    if not site or not os.path.exists(page):
        return '<header id="hdr"></header>', "<footer></footer>"
    t = read(page)
    head = re.search(r'<header id="hdr">.*?</header>', t, re.S).group(0)
    foot = re.search(r"<footer>.*?</footer>", t, re.S).group(0)
    over = "../maps/" if lang == "en" else "../karten/"
    foot = foot.replace('<a href="./" aria-current="page">', f'<a href="{over}">')
    head, foot = _rebase(head, rebase), _rebase(foot, rebase)
    head = re.sub(r'<a class="pillbtn" href="[^"]*" title="[^"]*" lang="[^"]*">[A-Z]{2}</a>',
                  f'<a class="pillbtn" href="{other_href}" title="{other_title}" lang="{other_lang}">{other_label}</a>',
                  head, count=1)
    return head, foot


def pick(v, lang):
    if isinstance(v, dict) and ("en" in v or "de" in v):
        return v.get(lang, v.get("en", ""))
    return v


def localise(obj, lang):
    """Turn every {"en":..,"de":..} in a spec into the text of one language."""
    if isinstance(obj, dict):
        if set(obj) <= {"en", "de"} and obj:
            return obj.get(lang, obj.get("en"))
        return {k: localise(v, lang) for k, v in obj.items()}
    if isinstance(obj, list):
        return [localise(v, lang) for v in obj]
    return obj


UI = {
    "en": dict(eyebrow="Code maps", maps="All maps:", search="Search a file or a name", start="Start here:",
               recent="Changed in the last 30 days", close="Close details", github="On GitHub", hist="History",
               live="Page", changed="last changed", lines="lines", none="none", found_none="Nothing found",
               tasks_h="Where do I change what?", method_h="How the map is made", sources="The files that build this map:", in_="in",
               stand="Built from {repo} at commit {sha} on {date}.", other="Deutsch", other_title="Deutsche Version",
               hint=TEXTS["ui.hint"]["en"],
               kind_shown="shown", kind_hidden="hidden", dir_out="leads to", dir_in="comes from", files="files"),
    "de": dict(eyebrow="Code-Karten", maps="Alle Karten:", search="Datei oder Namen suchen", start="Hier anfangen:",
               recent="In den letzten 30 Tagen geändert", close="Details schließen", github="Auf GitHub", hist="Verlauf",
               live="Seite", changed="zuletzt geändert", lines="Zeilen", none="keine", found_none="Nichts gefunden",
               tasks_h="Wo ändere ich was?", method_h="So entsteht die Karte", sources="Diese Dateien bauen die Karte:", in_="in",
               stand="Gebaut aus {repo}, Commit {sha} vom {date}.", other="English", other_title="English version",
               hint=TEXTS["ui.hint"]["de"],
               kind_shown="an", kind_hidden="aus", dir_out="führt zu", dir_in="kommt von", files="Dateien"),
}


def render(spec, lang, site, maps_index, built, extra_js=""):
    """The page of one map in one language."""
    ui = UI[lang]
    path = spec["path"][lang]
    depth = path.strip("/").count("/") + 1          # folders below the site root
    base = 1 if lang == "en" else 2                 # maps/ or de/karten/, where the chrome comes from
    other = "de" if lang == "en" else "en"
    root = "../" * depth
    head, foot = site_chrome(site, lang, depth - base, root + spec["path"][other], ui["other_title"],
                             other.upper(), other)
    Ls = localise(spec, lang)
    maps = [dict(t=pick(m["short"], lang), href=root + m["path"][lang], me=m["key"] == spec["key"]) for m in maps_index]
    data = dict(spec=Ls, ui=ui, maps=maps, built=built, repo=spec["repo"], self=OWNER + "/jellyqda",
                gh=GH, root=root, lang=lang)
    tpl = template()
    rep = {
        "LANG": lang, "TITLE": html.escape(Ls["title"] + " · jellyqda"), "DESC": html.escape(Ls["desc"]),
        "CANON": SITE_URL + "jellyqda/" + path,
        "EN": SITE_URL + "jellyqda/" + spec["path"]["en"], "DE": SITE_URL + "jellyqda/" + spec["path"]["de"],
        "OGLOCALE": "en_US" if lang == "en" else "de_DE", "ROOT": root,
        "HEADER": head, "FOOTER": foot,
        "EYEBROW": html.escape(ui["eyebrow"]), "H1": html.escape(Ls["h1"]), "LEAD": Ls["lead"],
        "SEARCH": html.escape(Ls.get("search") or ui["search"]), "TASKS_H": html.escape(ui["tasks_h"]),
        "METHOD_H": html.escape(ui["method_h"]), "MAPS_LABEL": html.escape(ui["maps"]),
        "ARIA": html.escape(Ls.get("aria") or Ls["h1"]),
    }
    out = re.sub(r"%%([A-Z_0-9]+)%%", lambda m: rep.get(m.group(1), m.group(0)), tpl)
    blob_ = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    out = out.replace("/*%%EXTRA%%*/", extra_js)
    return out.replace("/*%%DATA%%*/null", blob_)


def template():
    """template.html with template.css and template.js put in; the first
    line of each file (its header comment) is left out."""
    part = lambda name: read(os.path.join(HERE, name)).split("\n", 1)[1]
    page = part("template.html")
    page = page.replace("/*%%TEMPLATE_CSS%%*/\n", part("template.css"))
    return page.replace("/*%%TEMPLATE_JS%%*/\n", part("template.js"))


def write_map(spec, site, maps_index, built, extra_js=""):
    for lang in ("en", "de"):
        page = render(spec, lang, site, maps_index, built, extra_js)
        if re.search(r"%%[A-Z_]+%%", re.sub(r"<script\b[^>]*>.*?</script\b[^>]*>", "", page, flags=re.S | re.I)):
            raise SystemExit(f"unfilled placeholder in the {spec['key']} map ({lang})")
        out = os.path.join(site, spec["path"][lang], "index.html")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, "w", encoding="utf-8") as f:
            f.write(page)
        print(f"wrote {out}")


# ---------------------------------------------------------------- helpers for map modules

def node(id, col, label, path=None, repo=None, n=0, info="", **kw):
    d = dict(id=id, col=col, label=label, path=path, n=n, info=info)
    if repo:
        d["repo"] = repo
    d.update(kw)
    return d


def stamp(nodes, dates):
    for nd in nodes:
        p = nd.get("path")
        if p and p in dates:
            nd["changed"], nd["sha"] = dates[p][0], dates[p][1][:7]
    return nodes


def L(en, de=None):
    """In: English text, German text (missing: the English one). Out: {"en": ..., "de": ...}."""
    return {"en": en, "de": de if de is not None else en}



def T(key, **values):
    """In: key of a long text in texts.json; values for its {name} places, if it has any.
    Out: the text in both languages, as L(en, de) gives it."""
    fill = (lambda s: s.format(**values)) if values else (lambda s: s)
    text = TEXTS[key]
    return L(fill(text["en"]), fill(text["de"]) if "de" in text else None)


def edges_from(counter_by_file, kind):
    out = []
    for a, c in counter_by_file.items():
        for b, w in c.items():
            if a != b:
                out.append([a, b, w, kind])
    return out
