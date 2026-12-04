"""Map of the jellyqda website (Hugo, website/ and docs/wiki/): which page is
made by which template, which building blocks, styles, scripts and data it
uses, and where the text of each page lives (both languages in one node).

Static reading of the files, no Hugo needed:
  pages       content/{en,de}/**.md, paired by translationKey
  wiki        docs/wiki/*.md and docs/wiki/de/*.md, paired by the German
              page's language line "[English](../Coding.md)"
  templates   partial "x.html", T "key", site.Data.x, resources.Get "x",
              (dict "name" "x") for styles, the shortcodes a page uses
  front matter  layout, css: [...], js: [...] of a page
  links       Markdown links between pages and wiki pages, the menu in
              hugo.toml and data/footer.yaml (off by default)
"""
import collections
import os
import re

import maplib
from maplib import L

REPO = maplib.OWNER + "/jellyqda"
W = "website/"


def front(text):
    m = re.match(r"---\n(.*?)\n---\n?", text, re.S)
    return (m.group(1), text[m.end():]) if m else ("", text)


def fm_value(fm, key):
    m = re.search(r"^" + key + r":\s*(.+?)\s*$", fm, re.M)
    return m.group(1).strip().strip("\"'") if m else None


def fm_list(fm, key):
    v = fm_value(fm, key)
    if not v:
        return []
    return [x.strip().strip("\"'") for x in v.strip("[]").split(",") if x.strip()]


def page_url(lang, rel, fm):
    u = fm_value(fm, "url")
    if u:
        return u
    rel = re.sub(r"(_index|index)?\.md$", "", rel)
    rel = rel.rstrip("/")
    return ("/de/" if lang == "de" else "/") + (rel + "/" if rel else "")


def live(u):
    return "~/" + u.lstrip("/")


def spec(root):
    files = maplib.git_files(root)
    dates = maplib.git_dates(root)
    sha, date = maplib.commit_info(root)
    text = {f: maplib.read(os.path.join(root, f)) for f in files
            if (f.startswith(W) or f.startswith("docs/wiki/")) and f.endswith((".md", ".html", ".scss", ".js", ".yaml", ".toml", ".gotmpl", ".py"))}

    nodes, edges = {}, []

    def add(id, col, label, path, **kw):
        n = dict(id=id, col=col, label=label, path=path, **kw)
        p = path["en"] if isinstance(path, dict) else path
        if "n" not in n:
            n["n"] = maplib.lines(text.get(p, "")) if p else 0
        if "info" not in n and p in text:
            n["info"] = maplib.header_comment(text[p], os.path.splitext(p)[1])
        nodes[id] = n
        return n

    def files_chip(en, de):
        return dict(title=L("Files", "Dateien"),
                    items=[["EN " + en, maplib.blob(REPO, en), ""], ["DE " + de, maplib.blob(REPO, de), ""]])

    # ---- pages (content/{en,de}), paired by translationKey (or file name)
    pages = collections.defaultdict(dict)
    for f in files:
        m = re.match(W + r"content/(en|de)/(.+\.(md|gotmpl))$", f)
        if not m:
            continue
        lang, rel = m.group(1), m.group(2)
        fm, body = front(text[f])
        if rel.endswith(".gotmpl"):
            key = "wiki-adapter"
        else:
            key = fm_value(fm, "translationKey") or rel
        if rel.startswith(("maps/", "karten/")) and not rel.endswith("_index.md"):
            key = "mapentry-" + (fm_value(fm, "link") or rel).strip("/").split("/")[-1]
            key = {"architektur": "architecture"}.get(key.split("-", 1)[1], key.split("-", 1)[1])
            key = "mapentry-" + key
        pages[key][lang] = (f, rel, fm, body)
    page_of_url = {}
    for key, by in sorted(pages.items()):
        en = by.get("en") or by.get("de")
        de = by.get("de") or by.get("en")
        id = "page:" + key
        title_en = fm_value(en[2], "title") or os.path.basename(en[1])
        title_de = fm_value(de[2], "title") or os.path.basename(de[1])
        if key == "wiki-adapter":
            title_en, title_de = "wiki pages (adapter)", "Wiki-Seiten (Adapter)"
        if key == "home":
            title_en, title_de = "start page", "Startseite"
        u_en, u_de = page_url("en", en[1], en[2]), page_url("de", de[1], de[2])
        page_of_url[u_en.strip("/")] = id
        page_of_url[u_de.strip("/")] = id
        links = [] if key.startswith(("mapentry-", "wiki-adapter")) else [[L("Page", "Seite"), L(live(u_en), live(u_de))]]
        fm_l = fm_value(en[2], "link")
        if fm_l:
            links = [[L("Map", "Karte"), L(live(fm_l), live(fm_value(de[2], "link") or fm_l))]]
        n = add(id, "pages", L(title_en, title_de), L(en[0], de[0]), links=links,
                info=L(fm_value(en[2], "description") or fm_value(en[2], "summary") or maplib.header_comment(text[en[0]], ".md"),
                       fm_value(de[2], "description") or fm_value(de[2], "summary") or maplib.header_comment(text[de[0]], ".md")),
                n=L(maplib.lines(text[en[0]]), maplib.lines(text[de[0]])),
                chips=[files_chip(en[0], de[0])] if en[0] != de[0] else [],
                find=[os.path.basename(en[0]), os.path.basename(de[0]), u_en, u_de])
        n["_by"] = by
        n["_paths"] = [en[0], de[0]]

    # ---- wiki (docs/wiki), paired by the German language line
    wen = {os.path.basename(f)[:-3]: f for f in files if re.match(r"docs/wiki/[^/]+\.md$", f)}
    wde = {os.path.basename(f)[:-3]: f for f in files if re.match(r"docs/wiki/de/[^/]+\.md$", f)}
    pair = {}
    for name, f in wde.items():
        m = re.search(r"\[English\]\(\.\./([^)#]+)\.md", text[f])
        pair[m.group(1) if m else name] = name
    wiki_of = {}
    for name in sorted(wen):
        if name.startswith("_"):
            continue
        dname = pair.get(name, name)
        fe, fd = wen[name], wde.get(dname, wen[name])
        te = maplib.header_comment(text[fe], ".md") or name
        td = maplib.header_comment(text[fd], ".md") or dname
        id = "wiki:" + name
        add(id, "wiki", L(te, td), L(fe, fd), n=L(maplib.lines(text[fe]), maplib.lines(text[fd])),
            info=L(_first_para(text[fe]), _first_para(text[fd])),
            links=[[L("Page", "Seite"), L(f"~/wiki/{name}.html", f"~/wiki/de/{dname}.html")],
                   [L("Edit on GitHub", "Auf GitHub bearbeiten"), L(f"https://github.com/{REPO}/edit/main/{fe}", f"https://github.com/{REPO}/edit/main/{fd}")]],
            chips=[files_chip(fe, fd)], find=[name, dname, name.replace("-", " "), dname.replace("-", " ")])
        nodes[id]["_paths"] = [fe, fd]
        wiki_of[name] = id
        wiki_of[dname] = id
    side = [f for f in (wen.get("_Sidebar"), wde.get("_Sidebar"), wen.get("_Footer"), wde.get("_Footer")) if f]
    if side:
        add("wiki:_nav", "wiki", L("sidebar & footer", "Seitenleiste & Fußzeile"),
            L(wen.get("_Sidebar", side[0]), wde.get("_Sidebar", side[0])),
            info=L("The wiki's own menu (_Sidebar.md) and footer (_Footer.md); the website reads its menu from hugo.toml (menus.wiki).",
                   "Eigenes Menü (_Sidebar.md) und Fußzeile (_Footer.md) des Wikis; die Website liest ihr Menü aus hugo.toml (menus.wiki)."),
            chips=[dict(title=L("Files", "Dateien"), items=[[f, maplib.blob(REPO, f), ""] for f in side])])
        nodes["wiki:_nav"]["_paths"] = side

    # ---- templates, styles, scripts, data
    def tpl_id(f):
        return "tpl:" + f[len(W) + len("layouts/"):]

    for f in files:
        if not f.startswith(W + "layouts/") or not f.endswith(".html"):
            continue
        rel = f[len(W) + len("layouts/"):]
        if rel.startswith("_partials/"):
            col, label = "partials", rel[len("_partials/"):]
        elif rel.startswith("_shortcodes/"):
            col, label = "shortcodes", rel[len("_shortcodes/"):-5]
        else:
            col, label = "layouts", rel
        add(tpl_id(f), col, label, f, find=[label])
    for f in files:
        if f.startswith(W + "assets/scss/") and f.endswith(".scss"):
            add("scss:" + os.path.basename(f)[:-5].lstrip("_") + ("" if not os.path.basename(f).startswith("_") else "/part"),
                "assets", os.path.basename(f), f)
        elif re.match(W + r"assets/[^/]+\.js$", f):
            add("js:" + os.path.basename(f)[:-3], "assets", os.path.basename(f), f)
    for f in files:
        m = re.match(W + r"data/(.+)\.yaml$", f)
        if m and "/" not in m.group(1):
            add("data:" + m.group(1), "data", "data/" + m.group(1) + ".yaml", f, find=[m.group(1)])
    homes = [f for f in files if re.match(W + r"data/home/(en|de)\.yaml$", f)]
    if homes:
        e = W + "data/home/en.yaml"
        d = W + "data/home/de.yaml"
        add("data:home", "data", "data/home/", L(e, d), chips=[files_chip(e, d)], n=L(maplib.lines(text.get(e, "")), maplib.lines(text.get(d, ""))))
        nodes["data:home"]["_paths"] = [e, d]
    e, d = W + "i18n/en.toml", W + "i18n/de.toml"
    if e in text:
        keys = re.findall(r"^\s*\[?([a-z_0-9]+)\]?\s*=", text[e], re.M)
        add("i18n", "data", "i18n/", L(e, d), chips=[files_chip(e, d)], find=keys,
            n=L(maplib.lines(text[e]), maplib.lines(text.get(d, ""))),
            meta=[[L("Keys", "Schlüssel"), str(len(keys))]])
        nodes["i18n"]["_paths"] = [e, d]
    if W + "hugo.toml" in text:
        add("hugo.toml", "data", "hugo.toml", W + "hugo.toml")
    e, d = W + "announcements/update-en.md", W + "announcements/update-de.md"
    if e in text:
        add("announcements", "data", "announcements/", L(e, d), chips=[files_chip(e, d)],
            info=L("Box above the hero of the start page (Markdown, empty = no box).", "Kasten über dem Hero der Startseite (Markdown, leer = kein Kasten)."))
        nodes["announcements"]["_paths"] = [e, d]
    sh = [f for f in files if f.startswith(W + "shared/")]
    if sh:
        add("shared", "data", "shared/", W + "shared/README.md", dir=True,
            info=L("The family footer shared with the tools (assistant, converter, drift & play, demo); their tools/family_footer.py copies it.",
                   "Die gemeinsame Fußzeile der Familie (Assistenz, Converter, drift & play, Demo); deren tools/family_footer.py kopiert sie."),
            chips=[dict(title=L("Files", "Dateien"), items=[[f[len(W):], maplib.blob(REPO, f), ""] for f in sh])])
        nodes["shared"]["path"] = W + "shared"

    # ---- edges
    def edge(a, b, kind, w=1):
        if a in nodes and b in nodes and a != b:
            edges.append([a, b, w, kind])

    def scss_node(name):
        return "scss:" + name if "scss:" + name in nodes else ("scss:" + name + "/part" if "scss:" + name + "/part" in nodes else None)

    data_names = {k[5:] for k in nodes if k.startswith("data:")}

    def template_uses(src_id, t):
        for p, w in collections.Counter(re.findall(r'partial(?:Cached)?\s+"([^"]+)"', t)).items():
            edge(src_id, "tpl:_partials/" + p, "u", w)
        for p, w in collections.Counter(re.findall(r'(?:site|hugo|\.Site)\.Data\.([A-Za-z_]+)', t)).items():
            if p in data_names:
                edge(src_id, "data:" + p, "u", w)
        n_t = len(re.findall(r'\{\{-?\s*(?:T|i18n)\s+"', t)) + len(re.findall(r'\|\s*(?:T|i18n)\b', t))
        if n_t:
            edge(src_id, "i18n", "u", n_t)
        for name in re.findall(r'\(dict\s+"name"\s+"([^"]+)"\)', t):
            if scss_node(name):
                edge(src_id, scss_node(name), "u")
        for a in re.findall(r'resources\.Get\s+"([^"]+)"', t) + re.findall(r'"assets/([a-z_-]+\.js)"', t):
            base = os.path.basename(a)
            if base.endswith(".js"):
                edge(src_id, "js:" + base[:-3], "u")
            elif base.endswith(".scss") and scss_node(base[:-5]):
                edge(src_id, scss_node(base[:-5]), "u")
        if "announcements/" in t:
            edge(src_id, "announcements", "u")
        if re.search(r'define\s+"main"', t):
            edge(src_id, "tpl:baseof.html", "u")
        if "wiki/" in t and "resources.Match" in t:
            for k in [k for k in nodes if k.startswith("wiki:")]:
                edge(src_id, k, "u")

    for id, n in list(nodes.items()):
        if id.startswith("tpl:"):
            template_uses(id, text[n["path"]])
    for f in files:
        if f.startswith(W + "assets/scss/") and f.endswith(".scss"):
            me = "scss:" + os.path.basename(f)[:-5].lstrip("_") + ("/part" if os.path.basename(f).startswith("_") else "")
            for u in re.findall(r'@(?:use|import|forward)\s+"([^"]+)"', text[f]):
                if scss_node(os.path.basename(u)):
                    edge(me, scss_node(os.path.basename(u)), "u")

    # pages: layout, shortcodes, css/js, links
    for id, n in list(nodes.items()):
        if not id.startswith("page:"):
            continue
        by = n.pop("_by")
        sc = collections.Counter()
        for lang, (f, rel, fm, body) in by.items():
            sc.update(re.findall(r"\{\{[<%]\s*([a-z][\w-]*)", body))
            for c in fm_list(fm, "css"):
                if scss_node(c):
                    edge(id, scss_node(c), "u")
            for j in fm_list(fm, "js"):
                edge(id, "js:" + j, "u")
            for u in re.findall(r"\]\(([^)\s#]+)", body):
                tgt = page_of_url.get(re.sub(r"^(\.\./)+|^/", "", u).strip("/"))
                if tgt:
                    edge(id, tgt, "l")
        for s, w in sc.items():
            edge(id, "tpl:_shortcodes/" + s + ".html", "u", w)
        f, rel, fm, body = by.get("en") or by.get("de")
        key = id[5:]
        if key == "wiki-adapter":
            template_uses(id, text[f])
            continue
        layout = fm_value(fm, "layout")
        if key.startswith("mapentry-") or rel.startswith(("maps/", "karten/")):
            edge(id, "tpl:maps/list.html", "u")
        elif rel == "_index.md":
            edge(id, "tpl:home.html", "u")
        elif rel.startswith("wiki/"):
            edge(id, "tpl:wiki/list.html", "u")
        elif layout and "tpl:" + layout + ".html" in nodes:
            edge(id, "tpl:" + layout + ".html", "u")
        else:
            edge(id, "tpl:single.html", "u")
        if fm_value(fm, "link"):
            n["meta"] = [[L("Map page", "Kartenseite"), fm_value(fm, "link")],
                         [L("Built by", "Gebaut von"), "dev/depmap/build_depmap.py"]]
    for name, id in wiki_of.items():
        if name not in wen:
            continue
        edge(id, "tpl:wiki/single.html" if name != "Home" else "tpl:wiki/list.html", "u")
        for f in nodes[id]["_paths"]:
            for u in re.findall(r"\]\(([^)\s#]+?)(?:\.md)?(?:#[^)]*)?\)", text[f]):
                tgt = wiki_of.get(os.path.basename(u))
                if tgt:
                    edge(id, tgt, "l")
    # menu (hugo.toml) and footer (data/footer.yaml) -> pages
    for src in ("hugo.toml", "data:footer"):
        if src not in nodes:
            continue
        t = text[nodes[src]["path"]]
        for u in re.findall(r'(?:pageRef|url|page|href)\s*[=:]\s*"?([^"\s]+)"?', t):
            tgt = page_of_url.get(u.strip("/"))
            if tgt:
                edge(src, tgt, "l")
    # merge duplicate edges
    merged = collections.Counter()
    for a, b, w, k in edges:
        merged[(a, b, k)] += w
    edges = [[a, b, w, k] for (a, b, k), w in sorted(merged.items())]

    # ---- dates (newest of both files), paths
    for n in nodes.values():
        paths = n.pop("_paths", None)
        if not paths:
            paths = [n["path"]] if isinstance(n["path"], str) else [n["path"]["en"], n["path"]["de"]]
        ds = [dates[p] for p in paths if p in dates]
        if ds:
            d = max(ds)
            n["changed"], n["sha"] = d[0], d[1][:7]
    nl = list(nodes.values())
    n_pages = sum(1 for n in nl if n["col"] == "pages")
    n_md = sum(1 for f in text if f.endswith(".md") and (f.startswith(W + "content/") or f.startswith("docs/wiki/")))
    return dict(
        key="website", repo=REPO, sha=sha, date=date,
        path=dict(en="maps/website/", de="de/karten/website/"),
        short=L("Website"),
        title=L("Map of the website", "Karte der Website"),
        h1=L("The jellyqda website: which page is made from what", "Die jellyqda-Website: woraus jede Seite entsteht"),
        desc=L("Interactive map of the jellyqda website (Hugo): pages and wiki in both languages, templates, building blocks, styles, scripts and data, linked to their files.",
               "Interaktive Karte der jellyqda-Website (Hugo): Seiten und Wiki in beiden Sprachen, Vorlagen, Bausteine, Styles, Skripte und Daten, verlinkt mit ihren Dateien."),
        lead=L(f"Every page and wiki page with the Markdown files behind it, in both languages, and the templates, building blocks, styles and data that make it. <b>{n_md} Markdown files in {n_pages} pages and {len(set(wiki_of.values()))} wiki pages.</b> Tap a page to open its text on GitHub.",
               f"Jede Seite und jede Wiki-Seite mit den Markdown-Dateien dahinter, in beiden Sprachen, und die Vorlagen, Bausteine, Styles und Daten, aus denen sie entsteht. <b>{n_md} Markdown-Dateien in {n_pages} Seiten und {len(set(wiki_of.values()))} Wiki-Seiten.</b> Tipp eine Seite an, um ihren Text auf GitHub zu öffnen."),
        search=L("Search a page, file or text key, e.g. Coding", "Seite, Datei oder Textschlüssel suchen, z. B. Kodieren"),
        metric=L("its length in lines (in the language of this page)", "ihre Länge in Zeilen (in der Sprache dieser Seite)"),
        cols=[dict(id="wiki", color=3, own=True, label=L("Wiki"), sub=L("docs/wiki")),
              dict(id="pages", color=1, own=True, label=L("Pages", "Seiten"), sub=L("content/en, content/de")),
              dict(id="shortcodes", color=2, own=True, label=L("Building blocks", "Bausteine"), sub=L("layouts/_shortcodes")),
              dict(id="layouts", color=0, own=True, label=L("Page types", "Seitentypen"), sub=L("layouts/")),
              dict(id="partials", color=4, own=True, label=L("Parts", "Teile"), sub=L("layouts/_partials")),
              dict(id="assets", color=7, own=True, label=L("Styles & scripts", "Styles & Skripte"), sub=L("assets/")),
              dict(id="data", color=5, own=True, label=L("Data & texts", "Daten & Texte"), sub=L("data/, i18n/, hugo.toml"))],
        kinds=dict(u=dict(name=L("uses", "nutzt"), out=L("Uses", "Nutzt"), **{"in": L("Used by", "Genutzt von")}),
                   l=dict(name=L("links & menu", "Links & Menü"), out=L("Links to", "Verlinkt"), **{"in": L("Linked from", "Verlinkt von")}, hidden=True, dash=True)),
        nodes=nl, edges=edges, default="page:join",
        figs=[[n_md, L("Markdown files with text", "Markdown-Dateien mit Text")],
              [len(set(wiki_of.values())), L("wiki pages, each in EN and DE", "Wiki-Seiten, je EN und DE")],
              [sum(1 for n in nl if n["col"] in ("layouts", "partials")), L("templates and parts", "Vorlagen und Teile")],
              [sum(1 for n in nl if n["col"] == "shortcodes"), L("building blocks for Markdown", "Bausteine für Markdown")],
              [sum(1 for n in nl if n["col"] == "assets"), L("style and script files", "Style- und Skript-Dateien")]],
        start=[["hugo.toml", L("languages, menu, folders", "Sprachen, Menü, Ordner")],
               ["tpl:baseof.html", L("the frame of every page", "der Rahmen jeder Seite")],
               ["page:home", L("the start page", "die Startseite")],
               ["data:home", L("texts of the start page", "Texte der Startseite")],
               ["wiki:Home", L("the wiki", "das Wiki")]],
        tasks=[
            dict(q=L("Change the text of a page", "Den Text einer Seite ändern"),
                 a=L("Open the page here: both Markdown files are linked. Change English and German together.",
                     "Die Seite hier antippen: beide Markdown-Dateien sind verlinkt. Englisch und Deutsch zusammen ändern."),
                 nodes=["page:ethics", "page:join", "page:impressum"]),
            dict(q=L("Change the start page", "Die Startseite ändern"),
                 a=L("Mostly data, not Markdown: data/home/&lt;language&gt;.yaml, install commands in data/install.yaml, parts in layouts/_partials/home/.",
                     "Vor allem Daten, kein Markdown: data/home/&lt;Sprache&gt;.yaml, Installationsbefehle in data/install.yaml, Teile in layouts/_partials/home/."),
                 nodes=["data:home", "data:install", "tpl:home.html", "announcements"]),
            dict(q=L("Fix or extend the wiki", "Das Wiki verbessern oder ergänzen"),
                 a=L("docs/wiki/*.md (English) and docs/wiki/de/*.md (German); a German page names its English twin in its language line.",
                     "docs/wiki/*.md (Englisch) und docs/wiki/de/*.md (Deutsch); eine deutsche Seite nennt ihren englischen Zwilling in der Sprachzeile."),
                 nodes=["wiki:Home", "wiki:_nav", "tpl:_partials/wiki/adapter.html"]),
            dict(q=L("A new menu item or footer link", "Ein neuer Menüpunkt oder Fußzeilen-Link"),
                 a=L("Menu: one entry per language in hugo.toml. Footer: data/footer.yaml. Short texts of header and footer: i18n/.",
                     "Menü: ein Eintrag je Sprache in hugo.toml. Fußzeile: data/footer.yaml. Kurze Texte von Kopf- und Fußzeile: i18n/."),
                 nodes=["hugo.toml", "data:footer", "i18n", "tpl:_partials/header.html"]),
            dict(q=L("A new building block for Markdown", "Ein neuer Baustein für Markdown"),
                 a=L("A file in layouts/_shortcodes/, its look in assets/scss/; list it in website/README.md.",
                     "Eine Datei in layouts/_shortcodes/, ihr Aussehen in assets/scss/; in website/README.md aufführen."),
                 nodes=["tpl:_shortcodes/box.html", "tpl:_shortcodes/section.html"]),
            dict(q=L("Change colours or the look", "Farben oder Aussehen ändern"),
                 a=L("Colours in _tokens.scss, every page loads style.scss; a page's own styles come from css: [...] in its front matter.",
                     "Farben in _tokens.scss, jede Seite lädt style.scss; eigene Styles einer Seite kommen aus css: [...] in ihrem Kopf."),
                 nodes=["scss:tokens/part", "scss:style", "tpl:_partials/css.html"]),
        ],
        method=[
            L("<b>Pages and wiki.</b> One node per page with both languages: pages are paired by <code>translationKey</code>, wiki pages by the German page's language line. The length is the file of the language you are reading in.",
              "<b>Seiten und Wiki.</b> Ein Knoten je Seite mit beiden Sprachen: Seiten werden über <code>translationKey</code> gepaart, Wiki-Seiten über die Sprachzeile der deutschen Seite. Die Länge ist die der Datei in der Sprache, in der du liest."),
            L("<b>Templates.</b> A line means: names it. <code>partial \"x.html\"</code>, <code>site.Data.x</code>, <code>T \"key\"</code>, <code>resources.Get</code>, the building blocks a page uses, its <code>layout</code>, <code>css</code> and <code>js</code>. Hugo's lookup rules are applied simply: home, wiki, maps, layout, else single.",
              "<b>Vorlagen.</b> Eine Linie heißt: nennt sie. <code>partial \"x.html\"</code>, <code>site.Data.x</code>, <code>T \"key\"</code>, <code>resources.Get</code>, die Bausteine einer Seite, ihr <code>layout</code>, <code>css</code> und <code>js</code>. Hugos Suchregeln sind einfach nachgebaut: Startseite, Wiki, Karten, layout, sonst single."),
            L("<b>Links and menu</b> (off at first): Markdown links between pages and wiki pages, the main menu in hugo.toml and the footer in data/footer.yaml.",
              "<b>Links und Menü</b> (anfangs aus): Markdown-Links zwischen Seiten und Wiki-Seiten, das Hauptmenü in hugo.toml und die Fußzeile in data/footer.yaml."),
            L("<b>When.</b> Rebuilt with the website on every push to main. Dates are the last commit of either language file.",
              "<b>Wann.</b> Neu gebaut mit der Website bei jedem Push auf main. Die Daten sind der letzte Commit an einer der beiden Sprachdateien."),
        ],
        sources=[[L("website analysis", "Website-Analyse"), "dev/depmap/map_website.py"], [L("shared parts", "gemeinsame Teile"), "dev/depmap/maplib.py"],
                 [L("page", "Seite"), "dev/depmap/template.html"], [L("build", "Bau"), "dev/depmap/build_depmap.py"],
                 [L("how the website works", "wie die Website funktioniert"), "website/README.md"]],
    )


def _first_para(t):
    for para in re.split(r"\n\s*\n", t):
        p = para.strip()
        if p and not p.startswith(("#", "[", "|", "!", "<", "```", "-", "*", ">")):
            p = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", p)
            p = re.sub(r"[*_`]", "", re.sub(r"\s+", " ", p))
            return p[:260] + (" …" if len(p) > 260 else "")
    return ""
