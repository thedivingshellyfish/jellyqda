# website/ – the jellyqda website

Built with [Hugo](https://gohugo.io) and Dart Sass, deployed to GitHub Pages
by `.github/workflows/website.yml` (pkgdown goes to `/dev/`, the wiki to
`/wiki/`, the code map to `/architecture/`).

The site is moving to Hugo **page by page**, without changing its look.
Pages already on Hugo are Markdown in `content/`; every other file in this
folder is still copied as it is (see the `static` mount in `hugo.toml`).

| On Hugo | Text |
|---|---|
| Start page | `data/home/en.yaml`, `data/home/de.yaml` (all texts), `data/install.yaml` (install commands, shared), `announcements/update-{en,de}.md` (box above the hero) |
| Legal notice & privacy | `content/en/impressum.md`, `content/de/impressum.md` (German binding) |
| Code maps (overview) | `content/en/maps/`, `content/de/karten/` (one `.md` per map) |
| AI & ethics | `content/en/ethics.md`, `content/de/ethik.md` |
| Join the bloom | `content/en/join.md`, `content/de/mitmachen.md` (badges: `data/badges.yaml`) |
| Wiki | `../docs/wiki/*.md`, `../docs/wiki/de/*.md` – stays where it is, see below |

All pages are on Hugo now. Only the code map is built by its own script
(`dev/depmap/`); it takes its menu and footer from the built code maps
overview.

**The wiki** stays in `docs/wiki/` (English) and `docs/wiki/de/` (German),
plain Markdown that reads the same on GitHub: no front matter, links to
other pages as `Coding.md`, screenshots as `../screenshots/x.png`. Hugo
reads the folder directly (mount in `hugo.toml`) and makes one page per
file (`content/<language>/wiki/_content.gotmpl` →
`layouts/_partials/wiki/adapter.html`):

- address `/wiki/<file>.html`, German `/wiki/de/<file>.html` (as before);
- title from the first `# ` heading; headings get the same ids as on GitHub;
- `Page.md` links become `Page.html`, screenshots `/img/…`, links to files
  of the repository (`../../demo/x.R`) lead to GitHub;
- the language switch in the header finds the other page through the line
  `> 🌐 **English** · [Deutsch](de/Kodieren.md)` at the top of each page;
- `_Sidebar.md` is the sidebar, `_Footer.md` the line under the page;
  the wiki has its own small menu (`menus.wiki` in `hugo.toml`).

A new wiki page is a new `.md` file plus a line in `_Sidebar.md` (both
languages). Nothing else to do.

## Where things are

```
hugo.toml          languages, main menu (one list for every page), folders
content/{en,de}/   page text (Markdown)
data/project.yaml  repository, DOI, e-mail, postal address, version (cite.version)
data/footer.yaml   the four footer columns
data/home/         texts of the start page, one file per language
data/install.yaml  install commands of the start page (both languages)
announcements/     box above the hero of the start page (Markdown, empty = no box)
../docs/wiki/      the wiki (read by Hugo, see above); ../docs/screenshots/ -> /img/
i18n/{en,de}.toml  short texts of header and footer
layouts/           page frame (baseof.html), page types, _partials/, _shortcodes/
assets/scss/       styles -> /assets/style.css (every page), gallery, install, legal, maps, ethics, join, wiki .css
assets/            everything else (JS, images, old CSS): copied unchanged
```

**A new menu item** is one entry in `hugo.toml` (English and German).

**The start page** (`layouts/home.html`, parts in `layouts/_partials/home/`)
is built from data instead of Markdown, because it is mostly cards:

- `data/home/<language>.yaml`: hero, facts, the feature gallery
  (`overview.groups` → `features`: one card each, numbered automatically;
  `new: true` marks the button, `since: "0.9"` the card), script example,
  tools, install guide, about. Text fields may contain inline HTML
  (`<code>`, `<b>`, `<a href="/wiki/…">`); links starting with `/` are made
  relative by Hugo. Change both languages together.
- `data/install.yaml`: every command of the install guide once; a step
  refers to it with `cmd: apt_libs`. The two pages can no longer drift apart.
- Screenshots of the gallery: file name in `img:`, taken from `/img/`
  (German page: `/img/de/`), copied there from `docs/screenshots/` by CI.

**The 404 page** ("Lost at sea", `layouts/404.html`) is one self-contained
file: GitHub Pages shows it at any wrong address, also deep ones, so its
style (`assets/scss/lost.scss`) and script (`assets/lost.js`) are built into
the page and its links are absolute (`params.siteURL`). The big jellyfish
says sayings from `data/lost.yaml` (EN/DE, inline HTML allowed); the five
jellyfish of the family swim around the pointer and link to their tools.
German visitors (path, referrer or browser language) get German texts.
With reduced motion or without JavaScript the jellyfish rest in a row.

**Building blocks** for Markdown (`layouts/_shortcodes/`):

| Block | Does |
|---|---|
| `{{< section id="x" title="…" >}} … {{< /section >}}` | titled part with anchor `#x` |
| `{{< address >}}` | postal address from `data/project.yaml` |
| `{{< mail >}}` | e-mail address, link made by `main.js` (no plain `mailto:` in the HTML) |
| `{{< other-lang "German version" >}}` | link to this page in the other language |
| `{{< toc >}}` | row of links to the parts of the page (list in the front matter, `toc:`) |
| `{{< box callout >}} … {{< /box >}}` | box around Markdown: `callout`, `counter` |
| `{{< group qpair >}} … {{< /group >}}` | row/grid of blocks: `qpair`, `levels`, `positions`, `disc`, `twocol`, `bcards` |
| `{{< qcard yes "Question?" "Yes" >}}` | question card with a big yes/no (ethics) |
| `{{< level scope=… title=… q=… rating=strong label=… >}}` | one level of sovereignty (ethics) |
| `{{< position num=… stance=… title=… >}}` | numbered position card; `mine=true` highlighted |
| `{{< checklist >}} - **Item:** … {{< /checklist >}}` | list with green ticks |
| `{{< question label=… ask=… discussion="36" >}}` | discussion question with a button to GitHub Discussions |
| `{{< copy conceptdoi >}}10.5281/…{{< /copy >}}` | text with a copy button |
| `{{< cite >}}` | APA citation from `data/project.yaml` (update `cite.version` with each release) |
| `{{< joinhero >}}` | top of "Join the bloom" with all badges |
| `{{< badge id=… badge=tried step=… title=… name=… >}}` | one step with its badge, thank-you line and downloads |
| `{{< buttons >}} {{< button href=… primary=true new=true >}}Text{{< /button >}} {{< /buttons >}}` | row of buttons (`new`: new tab with ↗) |
| `{{< link "https://…" >}}Text{{< /link >}}` | link in a sentence that opens a new tab and counts for the badge |
| `{{< note lock >}}` / `{{< note "🎁" >}}` | small note with an icon |
| `{{< share on="#a #b" off="#c" >}}Text{{< /share >}}` | share box (Mastodon, Bluesky, LinkedIn, copy) |
| `{{< mailbox >}}` | e-mail box for people without GitHub |
| `{{< roles >}} {{< role icon=… title=… href=… >}}Text{{< /role >}} {{< /roles >}}` | roles to pick |

Classes go under a paragraph or list: `{.small}`, `{.facts-list}`, `{.lede}`;
an anchor after a heading: `### Heading {#anchor}`. Front matter of a page:
`css: [ethics]` and `js: [join]` load its own styles and script, `og:` its
link preview image (`assets/og/`), `wrap_class` / `article_class` the
column it sits in.

## Build and look at it

Linux x64 (CI does the same):

```bash
export PATH="$(bash dev/website/setup_hugo.sh ~/.cache/jellyqda-hugo):$PATH"
```
```bash
hugo server --source website
```

Then open http://localhost:1313/. On macOS or Windows install Hugo
(0.152 or newer) and Dart Sass instead, see
<https://gohugo.io/installation/> and <https://sass-lang.com/install/>.
Links to `/dev/` and `/architecture/` only work in the deployed site.

Before a pull request, the same check as CI (`website-check.yml`):

```bash
hugo --source website --destination /tmp/site --panicOnWarning && python3 dev/website/check_site.py /tmp/site
```

It fails if a Hugo page has a different menu or footer than the others, or
if any page loads something from another server.
