#!/usr/bin/env python3
"""Checks the built website (output of hugo, website-check.yml).

1. Same menu and footer: every page built by Hugo (it carries
   <meta name="generator" content="Hugo ...">) has the same main menu and the
   same footer links as the other Hugo pages of its language. The wiki
   (<body class="wiki">) has its own small menu: wiki pages are compared
   with each other, the footer is the same everywhere. Links are
   compared as resolved paths, so "../join/" and "../../join/" from a deeper
   page count as the same link. A link to the page itself or one of its
   sections ("./", #privacy, #privacy-policy) may stand where the other
   pages link to that page.
2. Nothing from other servers: no page, style sheet or script in the site
   loads a script, style sheet, font, image, frame or video from another
   host. Plain links (<a href>) are fine.

Usage: python3 dev/website/check_site.py SITE_DIR      (exit code 1 on a problem)
"""
import re
import sys
from html.parser import HTMLParser
from pathlib import Path
from posixpath import normpath
from urllib.parse import urljoin, urlsplit


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.hugo = False
        self.lang = ""
        self.wiki = False
        self.where = []          # stack: "nav" (header menu) / "footer"
        self.in_header = False
        self.menu, self.footer = [], []
        self.href = None
        self.text = ""
        self.loads = []          # (tag, url) of resources the page loads

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "html":
            self.lang = a.get("lang", "")
        if tag == "body" and "wiki" in (a.get("class") or "").split():
            self.wiki = True
        if tag == "meta" and a.get("name") == "generator" and "Hugo" in a.get("content", ""):
            self.hugo = True
        if tag == "header" and a.get("id") == "hdr":
            self.in_header = True
        if tag == "nav" and self.in_header and not self.where:
            self.where.append("nav")
        if tag == "footer":
            self.where.append("footer")
        if tag == "a" and self.where:
            self.href, self.text = a.get("href", ""), ""
        for key in ("src", "poster"):
            if a.get(key):
                self.loads.append((tag, a[key]))
        if tag == "link" and a.get("rel") in ("stylesheet", "preload", "modulepreload", "icon") and a.get("href"):
            self.loads.append((tag, a["href"]))

    def handle_endtag(self, tag):
        if tag == "header":
            self.in_header = False
        if tag in ("nav", "footer") and self.where and self.where[-1] == ("nav" if tag == "nav" else "footer"):
            self.where.pop()
        if tag == "a" and self.href is not None:
            (self.menu if self.where[-1] == "nav" else self.footer).append((" ".join(self.text.split()), self.href))
            self.href = None

    def handle_data(self, data):
        if self.href is not None:
            self.text += data


def resolve(page_url, href):
    """Absolute path of a link; links to the page itself -> "(this page)"."""
    if href.startswith("#"):
        return "(this page)"
    if urlsplit(href).scheme:
        return href
    u = urlsplit(urljoin(page_url, href))
    path = u.path if u.path.endswith("/") else normpath(u.path)
    if path.endswith("/index.html"):
        path = path[: -len("index.html")]
    here = page_url[: -len("index.html")] if page_url.endswith("/index.html") else page_url
    if path == here:
        return "(this page)"
    return path + ("#" + u.fragment if u.fragment else "")


def main(site):
    site = Path(site)
    problems = []
    groups = {}
    feet = {}
    for f in sorted(site.rglob("*.html")):
        rel = f.relative_to(site).as_posix()
        p = Page()
        p.feed(f.read_text(encoding="utf-8", errors="replace"))
        url = "/" + rel
        for tag, src in p.loads:
            host = urlsplit(src).netloc
            if src.startswith("//") or (urlsplit(src).scheme in ("http", "https") and host):
                problems.append(f"{rel}: <{tag}> loads from another server: {src}")
        if p.hugo:
            menu = [(t, resolve(url, h)) for t, h in p.menu]
            foot = [(t, resolve(url, h)) for t, h in p.footer]
            groups.setdefault((p.lang, "wiki" if p.wiki else "site"), []).append((rel, url, menu, foot))
            feet.setdefault(p.lang, []).append((rel, foot))
    for f in sorted(site.rglob("*.css")):
        for m in re.finditer(r"""(?:@import\s+(?:url\()?|url\()\s*['"]?((?:https?:)?//[^'")\s]+)""", f.read_text(errors="replace")):
            problems.append(f"{f.relative_to(site)}: loads from another server: {m.group(1)}")
    def compare(name, ref_rel, a, rel, b, where):
        same = len(a) == len(b) and all(
            x == y or (x[0] == y[0] and "(this page)" in (x[1], y[1])) for x, y in zip(a, b))
        if not same:
            diff = [(x, y) for x, y in zip(a, b)
                    if x != y and not (x[0] == y[0] and "(this page)" in (x[1], y[1]))]
            diff = diff or [f"{len(a)} vs {len(b)} links"]
            problems.append(f"{rel}: {name} differs from {ref_rel} ({where}): {diff}")

    for (lang, kind), pages in sorted(groups.items()):
        ref_rel, _, ref_menu, _ = pages[0]
        for rel, url, menu, foot in pages[1:]:
            compare("menu", ref_rel, ref_menu, rel, menu, f"{lang}, {kind}")
        print(f"{lang} {kind}: {len(pages)} Hugo pages, menu {len(ref_menu)} items")
    for lang, pages in sorted(feet.items()):
        ref_rel, ref_foot = pages[0]
        for rel, foot in pages[1:]:
            compare("footer", ref_rel, ref_foot, rel, foot, lang)
        print(f"{lang}: footer {len(ref_foot)} links on all {len(pages)} Hugo pages")
    if problems:
        print("\n".join(problems))
        return 1
    print("ok: menu and footer the same on every Hugo page; nothing loaded from other servers")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "public"))
