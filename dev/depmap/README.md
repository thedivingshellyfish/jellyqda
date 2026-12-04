# Code map (dev/depmap)

The interactive page `/architecture/` (German: `/de/architektur/`) of the
website: every file in `R/` and `inst/app/www/`, who calls whom, which
packages each file uses, and the package tree of the Imports.

| File | What |
|---|---|
| `build_depmap.py` | static analysis of `R/`, `tests/`, `inst/app/www/`, `NAMESPACE`, `DESCRIPTION` + the page (English and German). Menu and footer are taken from the code maps overview that Hugo built (`maps/`, `de/karten/` in the site folder), so it runs after Hugo; with `--check` a bare header and footer stand in |
| `template.html` | the page: layout, colours, map drawing, search, panel |
| `groups.json` | which column each file in `R/` belongs to |
| `package_deps.R` | writes the package tree from the installed packages (used by `website.yml`) |

```sh
python3 dev/depmap/build_depmap.py . --check            # what CI runs (code-map workflow)
python3 dev/depmap/build_depmap.py . /tmp/site           # build the pages without the package tree
Rscript dev/depmap/package_deps.R /tmp/pkgdeps.json      # needs the Imports installed
python3 dev/depmap/build_depmap.py . /tmp/site --deps /tmp/pkgdeps.json
```

**New file in `R/`?** Add it to one column in `groups.json` (`app`, `daten`,
`analyse`, `ausgabe`, `fundament`) and start it with a header comment
(`# jellyqda :: name.R -- what it does`). The check fails until both are there.

**Same function name in two files?** The check also fails when a function is
defined at the top level of more than one file in `R/`: R keeps only the one
collated last, and the map could count it for one file only. Rename or remove
the other definition.

The website workflow (`.github/workflows/website.yml`) rebuilds the map on
every push to `main`, so it always shows the current code.
