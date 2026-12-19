#!/usr/bin/env python3
"""Build the code maps of jellyqda and its family (website /maps/, /de/karten/).

    python3 dev/depmap/build_depmap.py ROOT SITE [--deps FILE] [--repos DIR]
    python3 dev/depmap/build_depmap.py ROOT --check [--repos DIR]

ROOT     the jellyqda repository
SITE     the website Hugo built (menu and footer are taken from its maps
         overview, so run this after Hugo); the maps are written into it:
           R package       SITE/architecture/            SITE/de/architektur/
           website         SITE/maps/website/            SITE/de/karten/website/
           assistant …     SITE/maps/<name>/             SITE/de/karten/<name>/
--deps   JSON written by dev/depmap/package_deps.R (the R package tree);
         without it the R package map shows no tree
--repos  folder with clones of the family repositories (jellyqda-assistant,
         jellyqda-converter, jellyqda-drift-and-play, jellyqda-demo); a map
         whose repository is missing there is left out with a warning
--check  build into a temporary folder; fail (exit 1) if a file in R/ has no
         column in dev/depmap/groups.json or no header comment, a function is
         defined in two files, or a map does not build

One module per map (map_*.py) reads its repository and returns a spec;
maplib.py turns a spec into a page with template.html. See README.md.
"""
import datetime
import json
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maplib            # noqa: E402
import map_rpkg          # noqa: E402
import map_website       # noqa: E402
import map_tools         # noqa: E402


def arg(argv, name):
    return argv[argv.index(name) + 1] if name in argv else None


def main(argv):
    if len(argv) < 2 or argv[0] in ("-h", "--help"):
        print(__doc__)
        return 2
    root = os.path.abspath(argv[0])
    is_check = "--check" in argv
    deps_file, repos = arg(argv, "--deps"), arg(argv, "--repos")
    deps = None
    if deps_file:
        if os.path.exists(deps_file):
            deps = json.load(open(deps_file, encoding="utf-8"))
        else:
            print(f"warning: {deps_file} not found, building without the package tree", file=sys.stderr)

    specs, extras = [], {}
    rpkg, problems = map_rpkg.spec(root, deps)
    if problems:
        print("Code map check failed:\n  - " + "\n  - ".join(problems), file=sys.stderr)
        if is_check:
            return 1
    specs.append(rpkg)
    extras["rpkg"] = map_rpkg.extra_js()
    specs.append(map_website.spec(root))
    for key, folder in map_tools.REPOS.items():
        path = os.path.join(repos, folder) if repos else None
        if not path or not os.path.isdir(path):
            if repos or not is_check:
                print(f"warning: {folder} not found{' in ' + repos if repos else ' (no --repos)'}, map '{key}' left out", file=sys.stderr)
            continue
        specs.append(map_tools.spec(key, path, root))

    index = [dict(key=s["key"], short=s["short"], path=s["path"]) for s in specs]
    built = datetime.date.today().isoformat()
    check_dir = tempfile.TemporaryDirectory() if is_check else None
    site = check_dir.name if check_dir else argv[1]
    for s in specs:
        maplib.write_map(s, site, index, built, extras.get(s["key"], ""))
    if check_dir:
        check_dir.cleanup()
    for s in specs:
        print(f"map {s['key']}: {len(s['nodes'])} nodes, {len(s['edges'])} lines")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
