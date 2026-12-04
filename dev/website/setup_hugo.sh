#!/usr/bin/env bash
# Installs Hugo and Dart Sass for building website/ (CI and locally on Linux
# x64): the official release files from GitHub, checked against pinned
# SHA-256 hashes, so no third-party action and no "latest". Prints the
# folder to put on PATH.
#
#   export PATH="$(bash dev/website/setup_hugo.sh ~/.cache/jellyqda-hugo):$PATH"
#
# Update: change the versions, then the hashes (Hugo: hugo_<v>_checksums.txt
# of the release; Dart Sass: sha256sum of the downloaded tar.gz).
set -euo pipefail
HUGO_VERSION="0.152.2"
HUGO_SHA256="52b6eda6c00f4449d96f0cbfd7300e834c26179c4fe68e0510ef566db52dba04"
SASS_VERSION="1.93.2"
SASS_SHA256="6495460029dd1356f358da2ad65c7827e83a022b3d8fc66f9e65116bca6d6761"

dir="${1:-${RUNNER_TEMP:-/tmp}/jellyqda-hugo}"
mkdir -p "$dir/bin"
cd "$dir"
if [ ! -x bin/hugo ] || ! bin/hugo version | grep -q "v$HUGO_VERSION"; then
  curl -sSLo hugo.tgz "https://github.com/gohugoio/hugo/releases/download/v${HUGO_VERSION}/hugo_${HUGO_VERSION}_linux-amd64.tar.gz"
  echo "$HUGO_SHA256  hugo.tgz" | sha256sum -c --quiet >&2
  tar xzf hugo.tgz -C bin hugo && rm hugo.tgz
fi
if [ ! -x dart-sass/sass ] || [ "$(dart-sass/sass --version)" != "$SASS_VERSION" ]; then
  curl -sSLo sass.tgz "https://github.com/sass/dart-sass/releases/download/${SASS_VERSION}/dart-sass-${SASS_VERSION}-linux-x64.tar.gz"
  echo "$SASS_SHA256  sass.tgz" | sha256sum -c --quiet >&2
  rm -rf dart-sass && tar xzf sass.tgz && rm sass.tgz
fi
echo "$dir/bin:$dir/dart-sass"
