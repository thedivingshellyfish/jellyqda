# website/ – the jellyqda website

Built with [Hugo](https://gohugo.io) and Dart Sass, deployed to GitHub Pages
by `.github/workflows/website.yml` (pkgdown goes to `/dev/`, the wiki to
`/wiki/`, the code map to `/architecture/`).

The site is moving to Hugo **page by page**, without changing its look.
Pages already on Hugo are Markdown in `content/`; every other file in this
folder is still copied as it is (see the `static` mount in `hugo.toml`).

| On Hugo | Markdown |
|---|---|
| Legal notice & privacy | `content/en/impressum.md`, `content/de/impressum.md` (German binding) |
| Code maps (overview) | `content/en/maps/`, `content/de/karten/` (one `.md` per map) |

Still hand-written HTML: start page, ethics, get involved (`index.html`,
`ethics/`, `join/` and their German pages in `de/`). The wiki and the code
map are built by their own scripts (`dev/wiki/`, `dev/depmap/`).

## Where things are

```
hugo.toml          languages, main menu (one list for every page), folders
content/{en,de}/   page text (Markdown)
data/project.yaml  repository, DOI, e-mail, postal address
data/footer.yaml   the four footer columns
i18n/{en,de}.toml  short texts of header and footer
layouts/           page frame (baseof.html), page types, _partials/, _shortcodes/
assets/scss/       styles -> /assets/style.css (every page), legal.css, maps.css
assets/            everything else (JS, images, old CSS): copied unchanged
```

**A new menu item** is one entry in `hugo.toml` (English and German). The
pages not on Hugo yet still have their own copy of the menu.

**Building blocks** for Markdown (`layouts/_shortcodes/`):

| Block | Does |
|---|---|
| `{{< section id="x" title="…" >}} … {{< /section >}}` | titled part with anchor `#x` |
| `{{< address >}}` | postal address from `data/project.yaml` |
| `{{< mail >}}` | e-mail address, link made by `main.js` (no plain `mailto:` in the HTML) |
| `{{< other-lang "German version" >}}` | link to this page in the other language |

Classes go under a paragraph or list: `{.small}`, `{.facts-list}`; an anchor
after a heading: `### Heading {#anchor}`.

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
Links to `/dev/`, `/wiki/` and `/architecture/` only work in the deployed
site.

Before a pull request, the same check as CI (`website-check.yml`):

```bash
hugo --source website --destination /tmp/site --panicOnWarning && python3 dev/website/check_site.py /tmp/site
```

It fails if a Hugo page has a different menu or footer than the others, or
if any page loads something from another server.
