#!/usr/bin/env bash
# dev/cran-build.sh -- build the package tarball for a CRAN submission.
#
#   bash dev/cran-build.sh            # writes jellyqda_<version>.tar.gz here
#
# Why: the repository's LICENSE holds the full MIT text, so that GitHub
# recognises the licence ("MIT" in the sidebar). CRAN instead wants, for
# "License: MIT + file LICENSE", only the two-line stub (YEAR / COPYRIGHT
# HOLDER), which lives in dev/cran/LICENSE. This script builds from a clean
# copy of the committed files with the stub in place of LICENSE, so the
# tarball for CRAN has exactly what CRAN expects. Nothing in the working
# directory is changed.
#
# Then check the result as CRAN does:
#   R CMD check --as-cran jellyqda_<version>.tar.gz
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git -C "$root" archive --format=tar HEAD | tar -x -C "$tmp"
cp "$root/dev/cran/LICENSE" "$tmp/LICENSE"
(cd "$tmp/.." && R CMD build "$(basename "$tmp")")
mv "$tmp/../"jellyqda_*.tar.gz .
ls -1 jellyqda_*.tar.gz
