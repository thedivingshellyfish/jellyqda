# jellyqda :: build_announcement.py -- announcement box above the hero of the landing page
#
# Reads website/announcements/update-en.md and update-de.md. If a file has text
# outside HTML comments, pandoc turns it into HTML and it replaces the marker
#   <!-- announcement -->
# in the assembled site's index.html (English) / de/index.html (German), as a
# box above the hero (.announce in website/assets/scss/_announce.scss). Empty file or only
# the comment with the instructions: the marker stays, nothing is shown.
#
# Runs at build time in .github/workflows/website.yml (pandoc is installed
# there for the wiki), so the page needs no JavaScript and loads nothing extra.
# Local preview (needs pandoc):
#   cp -r website /tmp/site && python3 dev/announce/build_announcement.py website/announcements /tmp/site
#
# Usage: python3 build_announcement.py <announcements dir> <site dir>

import html
import pathlib
import re
import subprocess
import sys

MARKER = "<!-- announcement -->"
PAGES = {  # language: (markdown file, page, label for screen readers and the badge)
    "en": ("update-en.md", "index.html", "News"),
    "de": ("update-de.md", "de/index.html", "Aktuelles"),
}


def content(md: str) -> str:
    """The Markdown without HTML comments and surrounding blank space."""
    return re.sub(r"<!--.*?-->", "", md, flags=re.S).strip()


def to_html(md: str) -> str:
    # no raw HTML from the Markdown: the box is plain text, links and code
    out = subprocess.run(
        ["pandoc", "-f", "markdown-raw_html-raw_attribute", "-t", "html5", "--wrap=none"],
        input=md, capture_output=True, text=True, check=True)
    return out.stdout.strip()


def main(src_dir: str, site_dir: str) -> int:
    src, site = pathlib.Path(src_dir), pathlib.Path(site_dir)
    for lang, (md_name, page_name, label) in PAGES.items():
        page = site / page_name
        text = page.read_text(encoding="utf-8")
        if text.count(MARKER) != 1:
            print(f"{page}: marker {MARKER!r} not found exactly once", file=sys.stderr)
            return 1
        md_file = src / md_name
        md = content(md_file.read_text(encoding="utf-8")) if md_file.exists() else ""
        if not md:
            print(f"{lang}: no announcement")
            continue
        box = (f'<aside class="announce" role="note" aria-label="{html.escape(label)}">'
               f'<span class="announce-tag">{html.escape(label)}</span>'
               f'<div class="announce-body">{to_html(md)}</div></aside>')
        page.write_text(text.replace(MARKER, box), encoding="utf-8")
        print(f"{lang}: announcement shown ({len(md)} characters)")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__ or "usage: build_announcement.py <announcements dir> <site dir>", file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1], sys.argv[2]))
