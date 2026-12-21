# Contributing to jellyqda

> 🇩🇪 Kurz auf Deutsch: Mitmachen geht auch ganz ohne Code – teilen, Fragen
> stellen, Fehler melden, übersetzen, gestalten. Alle Wege, mit Quallen-Badges:
> [Tauch mit ein](https://thedivingshellyfish.github.io/jellyqda/de/mitmachen/).
> Fragen gern auf Deutsch in den
> [Discussions](https://github.com/thedivingshellyfish/jellyqda/discussions).

Thanks for your interest! 🪼 jellyqda is a small, offline-first QDA tool, built
by one person so far – every kind of help counts, and most of it needs no code.
All ways to help, with a jellyfish badge for each, are on the
[Join the bloom](https://thedivingshellyfish.github.io/jellyqda/join/) page.

Everyone taking part agrees to the [code of conduct](CODE_OF_CONDUCT.md): be
kind, be patient, and never post real interview data or names of research
participants – not in issues, not in Discussions, not in screenshots.

## Ways to help

| You like to … | Start here |
|---|---|
| **ask, answer, chat** (community) | [Discussions](https://github.com/thedivingshellyfish/jellyqda/discussions) – questions in English or German are welcome |
| **keep things friendly** (moderation) | Say hello in Discussions or write to jellyqda {@} systemli.org; moderators help welcome people, sort issues and keep the [code of conduct](CODE_OF_CONDUCT.md) |
| **find words** (translation) | [Translating](#translating) below, or the [translation form](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=4-translation.yml) |
| **write code** | [How to work on it](#how-to-work-on-it) below; issues labelled `good first issue` are a gentle start |
| **tell others** (promotion) | Share jellyqda – ready-made texts and hashtags on the [join page](https://thedivingshellyfish.github.io/jellyqda/join/#share); talk about it in your seminar or research group |
| **make it look good** (design) | Screenshots, icons, the website, the badges – share sketches as an [idea](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=3-idea.yml) |
| **report a bug or wish for something** | [Bug form](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=1-bug.yml) · [feature form](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=2-feature.yml) |

Code changes: keep them small, tested and dependency-light; the pull request
form has a short checklist. **Security problems** please report privately,
not as an issue: see [SECURITY.md](SECURITY.md).

## How to work on it

```r
# clone, then in RStudio or a shell:
pkgload::load_all(".")            # dev load (no install needed)
testthat::test_local(".")         # full test suite
R CMD build . && R CMD check --as-cran jellyqda_*.tar.gz   # package check
```

- R code in `R/` must stay **ASCII-only** (use `\u00e4` etc. for umlauts) so
  the package builds everywhere; code comments are written in English.
- User-facing texts are written in German as `.t("...")` (R) or `jqT('...')`
  (JS) and translated in `R/i18n_catalog_*.R`. `tests/testthat/test-i18n.R`
  fails if a translation is missing or loses a placeholder.
- Every user-facing function needs roxygen docs + at least one test in
  `tests/testthat/`.
- Never commit project data (`*.jellyqda`, `originals/`, backups, exports) —
  `.gitignore` protects you, but double-check `git status` before pushing.
- The interactive app: entry point in `R/app.R`, UI in `R/app_ui.R`, server
  in `R/app_server.R` + `R/app_server_*.R` (one file per topic), look in
  `inst/app/www/css/`, browser logic in `inst/app/www/js/` (overview:
  `inst/app/www/README.md`) -- see the README section "Customising the look and the texts".
- New file in `R/`? Give it a header comment (`# jellyqda :: name.R -- ...`)
  and a column in `dev/depmap/groups.json`; the check `code-map`
  (`python3 dev/depmap/build_depmap.py . --check`) fails otherwise. To find your
  way around first, see the
  [code maps](https://thedivingshellyfish.github.io/jellyqda/maps/): one per
  project (R package, website, assistant, converter, drift & play, demo).
- Examples must run in a temporary folder (`file.path(tempfile(), "x.jellyqda")`)
  so that `R CMD check --as-cran` stays clean.

## AI-assisted changes

jellyqda is developed with AI assistance (see "How jellyqda came about" in the
README). Every commit with AI contributions names it: `Co-Authored-By:` with the
tool (e.g. `Claude <noreply@anthropic.com>`, `Mistral Vibe`), or the tool as
author. Changes are read, tested (`testthat::test_local(".")`) and decided by a
human before they are merged.

## Releasing (maintainer)

A release is a version that is on CRAN (or, before that, a version that gets
a GitHub release and a Zenodo DOI). Development versions on `main` end in
`.9000`, `.9001`, … and are not tagged.

1. When CRAN accepts a version, go to the commit that was submitted (the
   release branch `release/X.Y.Z`; make one there if there is none) and set `version` and
   `date-released` in CITATION.cff there: Zenodo reads it from the tagged
   commit.
2. Tag that commit **`vX.Y.Z`** (e.g. `v0.11.0`) and push the tag: the
   workflow `release.yml` builds, checks and signs the tarball and publishes
   the GitHub release ([dev/release](dev/release/README.md)); Zenodo then
   makes the version DOI.
3. On `main` (already `X.Y.Z.9000` or later): the same `version` and
   `date-released` in CITATION.cff, and the new DOI under `identifiers`.
4. Also on `main`, the other places that name the released version: the
   citation in README.md and README.de.md ("Version X.Y.Z"), `cite.version`
   in `website/data/project.yaml` (citation and JSON-LD of the website), the
   "Which version is which?" box in both READMEs and the website hero, and
   the heading text of the version in NEWS.md.

Tags are `vX.Y.Z` since v0.9.1; the older tags `jellyqda-v010`,
`jellyqda-v042` and `jellyqda-v070` stay as they are: renaming them would
break links to them.

## Licence

`LICENSE` holds the full MIT text (GitHub shows it); for a CRAN submission build
with `bash dev/cran-build.sh` -- it uses the CRAN stub from `dev/cran/LICENSE`.
Because of this, `R CMD check` on the repository (locally, GitHub Actions,
r-universe) notes "License stub is invalid DCF"; that NOTE is expected. Do not
build the CRAN tarball with a plain `R CMD build` or `devtools::build()`.

## Translating

jellyqda speaks **English and German** – in the app, the report, the website
and the wiki. Help is welcome wherever a text sounds wrong or clumsy; you do not
need to know R for that: the [translation form](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=4-translation.yml)
is enough ("text now → better text", a screenshot helps).

If you want to change the files yourself:

| What | Where |
|---|---|
| App, report, messages | `R/i18n_catalog_*.R` – pairs of `"<German text>", "<English text>",` grouped by topic (app panels, analysis, cases, features, report). The German text is the key used in the code (`.t("...")` in R, `jqT('...')` in JavaScript); only change the English line. Keep placeholders such as `%s`, `%d`, `{0}` in the same order. `testthat::test_local(".", filter = "i18n")` checks that nothing is missing. |
| Website | `website/content/en/` (English) and `website/content/de/` (German); the start page's texts are in `website/data/home/en.yaml` and `de.yaml` – change both together (see `website/README.md`) |
| Wiki | `docs/wiki/*.md` (English) and `docs/wiki/de/*.md` (German) |
| README | `README.md` and `README.de.md` |
| Assistant, converter, drift & play | their own repositories (linked in the README) |

R files must stay ASCII-only: write umlauts as `\u00e4`, `\u00f6`, `\u00fc`,
`\u00df` (see above).

**A new language?** Wonderful – but the app can only switch between German and
English so far: `.t()` looks up one English table (`R/i18n.R`,
`R/i18n_lookup.R`). A third language first needs a small rework of that lookup.
Please open the [translation form](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=4-translation.yml)
("help with a new language") so we can plan it together before you translate
hundreds of texts.

## Reporting bugs / ideas

Use the issue forms – they ask for what helps:
[bug](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=1-bug.yml),
[feature](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=2-feature.yml),
[idea](https://github.com/thedivingshellyfish/jellyqda/issues/new?template=3-idea.yml).
Useful details: your R version (`R.version.string`), the output of
`qda_events()` if relevant, and whether the problem is in the console API or
the Shiny app. Not sure whether it's a bug? Ask in
[Discussions](https://github.com/thedivingshellyfish/jellyqda/discussions).
