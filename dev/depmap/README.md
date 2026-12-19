# Code maps (dev/depmap)

Interactive maps of how jellyqda and its family are built, one per project,
listed at `/maps/` (German: `/de/karten/`):

| Map | Page | Module |
|---|---|---|
| R package (`R/`, `inst/app/www/`, tests, wiki, package tree) | `/architecture/`, `/de/architektur/` | `map_rpkg.py` (+ `extra_rpkg.js`, `groups.json`, `package_deps.R`) |
| website (Hugo pages, wiki, templates, styles, data) | `/maps/website/` | `map_website.py` |
| assistant, converter, drift & play, demo | `/maps/<name>/` | `map_tools.py` |

Every map shows the files of one repository in columns with the lines between
them; every file links to GitHub, its history and, where there is one, its
page. Each map has "Start here", "Where do I change what?" (hand-written in
its module: please keep it up to date when you move things), a search, column
and line switches, "changed in the last 30 days" (from git) and a row to the
other maps.

| File | What |
|---|---|
| `build_depmap.py` | builds all maps; menu and footer come from the maps overview Hugo built, so it runs after Hugo |
| `maplib.py` | shared parts: reading files, small JavaScript/CSS analysis, git dates, GitHub links, the page |
| `template.html`, `template.css`, `template.js` | the page of every map: layout, colours, drawing, search, panel (put together by `maplib.template()`) |
| `map_*.py` | one analysis per map; returns a *spec* (described at the top of `maplib.py`) |
| `texts.json` | the long texts of the maps in English and German; `T(key)` in `maplib.py` reads them, short labels stay as `L(en, de)` |

```sh
python3 dev/depmap/build_depmap.py . --check                              # what CI runs (code-map workflow)
python3 dev/depmap/build_depmap.py . SITE --repos ../                     # into a Hugo-built SITE, with the tool repos cloned next to jellyqda
Rscript dev/depmap/package_deps.R /tmp/pkgdeps.json                       # package tree; needs the Imports installed
python3 dev/depmap/build_depmap.py . SITE --deps /tmp/pkgdeps.json --repos ../
```

Dates of the last change need a full git history (`fetch-depth: 0`); in a
shallow clone the maps simply leave them out.

**New file in `R/`?** Add it to one column in `groups.json` (`app`, `daten`,
`analyse`, `ausgabe`, `fundament`) and start it with a header comment
(`# jellyqda :: name.R -- what it does`). The check fails until both are there.

**Same function name in two files?** The check also fails when a function is
defined at the top level of more than one file in `R/`: R keeps only the one
collated last. Rename or remove the other definition.

**A new map?** A module `map_<name>.py` that returns a spec, one line in
`build_depmap.py`, and an entry `.md` in `website/content/en/maps/` and
`website/content/de/karten/` (with `link:` to its page).

The website workflow (`.github/workflows/website.yml`) rebuilds all maps on
every push to `main` and once a day, so they follow the tool repositories too.
