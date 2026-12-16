# dev/cran

`LICENSE` here is the two-line licence stub CRAN expects for
`License: MIT + file LICENSE` (YEAR / COPYRIGHT HOLDER). The repository root
keeps the full MIT text instead, so that GitHub recognises the licence.
`dev/cran-build.sh` builds the CRAN tarball with this stub in place.

Side effect: `R CMD check` on the repository itself (locally, GitHub Actions,
r-universe) notes "License stub is invalid DCF". That NOTE is expected; the
tarball from `dev/cran-build.sh` does not have it. A plain `R CMD build` or
`devtools::build()` would put the full text into the tarball, so use the script.
