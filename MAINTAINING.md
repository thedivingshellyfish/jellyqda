# Maintaining jellyqda

For the person who looks after jellyqda, today or later: how to build, test and
release it, and what happens if nobody can do that any more.

Maintainer: Shelly Pröhl ([ORCID](https://orcid.org/0009-0007-8371-9465)),
jellyqda {@} systemli.org.

**There is no deputy at the moment** (December 2026). jellyqda is maintained by one
person. If this person does not answer, nobody else can merge changes, publish a release,
answer CRAN or read security reports. What works without them: installed versions go on
working, projects stay readable, and everybody may continue jellyqda in a repository of
their own ([If maintenance ends](#if-maintenance-ends)). Once there is a deputy, the name
belongs here.

## Find your way

| Question | Where |
|---|---|
| Which file does what? | [README](README.md#for-developers), [code maps](https://thedivingshellyfish.github.io/jellyqda/maps/) |
| Rules for changes, tests, AI | [CONTRIBUTING.md](CONTRIBUTING.md) |
| How do we know that it is right? | [VALIDITY.md](VALIDITY.md) |
| Names, exceptions from the readability rules | [READABILITY.md](READABILITY.md) |
| Security reports | [SECURITY.md](SECURITY.md) |

## Build and test

```bash
Rscript -e 'testthat::test_local(".")'
```

```bash
bash dev/cran-build.sh
```

```bash
R CMD check --as-cran jellyqda_*.tar.gz
```

The second command builds the package file for CRAN. Do not use a plain
`R CMD build` for that (why: [CONTRIBUTING.md](CONTRIBUTING.md#licence)).

After changes to how the app saves text, and before every release, also run the
[browser test](dev/browser-test/README.md). GitHub runs it on pull requests that change
the app:

```bash
node dev/browser-test/typing.js
```

## Which versions there are

This rhythm starts with **0.12.0**. CRAN asked for changes to 0.11.0 in December 2026;
0.12.0 has them, but was not submitted: CRAN takes nothing until 7 January 2027.

| Kind | Number | When | Tag and release |
|---|---|---|---|
| Monthly release | `0.12.0`, `0.13.0`, … | once a month at most; a month without changes has none | yes |
| Urgent release | `0.12.1`, `0.12.2`, … | only for lost data, wrong results or a security problem | yes |
| Development | `0.12.0.9000`, `.9001`, … | any time, on `main` and r-universe | never |

After 0.12.0, a monthly release does **not** wait for CRAN. CRAN asks for no more than one
update every one to two months, so about every second release goes there. Urgent
releases always do.

## Release, step by step

Example: 0.12.0.

1. **Branch** `release/0.12.0` from `main`.
2. **Enter the version:**
   - `DESCRIPTION`: `Version: 0.12.0`
   - `NEWS.md`: the top heading becomes `# jellyqda 0.12.0`; the part `## In short`
     right below it is brought up to date (at most 15 points). The workflow takes the
     release notes from this part.
   - `CITATION.cff`: `version`, `date-released` and the status in the comment.
     Zenodo reads this file from the tagged commit, so it must be right before
     the tag.
   - `README.md` and `README.de.md`: "Which version is which?" and the citation
     (version and year). `inst/CITATION` takes the year from the built package.
   - `cran-comments.md`, if the release goes to CRAN: the version in the first paragraph and
     what was changed since the last submission
   - `website/data/project.yaml` (`cite.version`), `website/data/home/en.yaml`
     and `de.yaml` (`eyebrow`)
   - `website/announcements/update-en.md` and `update-de.md` (box on the start page): version
     and date. Both change with every development version, too
3. **Browser test** on the release branch: `node dev/browser-test/typing.js`.
   **Pull request**, wait until all checks are green, merge.
4. **Tag the merged commit on `main`** and push the tag:

   ```bash
   git tag -a v0.12.0 -m "jellyqda 0.12.0"
   ```

   ```bash
   git push origin v0.12.0
   ```

   The workflow `release.yml` checks, builds, signs and publishes
   ([dev/release](dev/release/README.md)). Zenodo then makes the version DOI.
5. **Back to development** in a second pull request: `Version: 0.12.0.9000`, a new
   heading `# jellyqda (development version)` in `NEWS.md`, the new DOI in
   `CITATION.cff` (`identifiers`) and `GLASSBOX.md`.
6. **CRAN**, if it is its turn: check the `.tar.gz` of the release (made with
   `dev/cran-build.sh`; a plain `R CMD build` holds the wrong licence file) with
   [win-builder](https://win-builder.r-project.org/) (R-devel), enter date and result in
   `cran-comments.md` and submit exactly this file. `test-cran-review.R` and `test-cran-rules.R` check what CRAN
   reads by hand and `R CMD check` does not report. If CRAN wants a change, it goes into the next number
   (`0.12.1`): a published version is never changed.

Tags are `vX.Y.Z` since v0.9.1. The older tags `jellyqda-v010`, `jellyqda-v042`
and `jellyqda-v070` stay as they are: renaming them would break links.

## Merging a pull request

GitHub writes everybody who made a commit of the branch into the squash commit as
`Co-authored-by:`. Read these lines before you confirm and delete names that are no real
contributor, such as `t <t@example.invalid>` from a test environment. It cannot be
corrected later without rewriting the history, so `f168e1a` stays as it is.

## Regular work

- **Every January:** the new year in `inst/CITATION` and `test-citation.R`. An installation with
  the script takes the year from there.
- **Every week:** Dependabot suggests new versions of the GitHub Actions
  (once a month also of fast-check for the fuzzing and Playwright for the browser test).
- **Once a month** the workflow `coverage` measures which lines the tests run; the numbers
  are on the page of the run. There is no limit to reach.
- **After a red night run** of `fuzz`: [dev/fuzz](dev/fuzz/README.md).
- **With every release:** check [GLASSBOX.md](GLASSBOX.md),
  [VALIDITY.md](VALIDITY.md) and the known limits.

## What a new maintainer needs access to

GitHub repository and its settings · the mailbox above (CRAN writes to the
maintainer address in `DESCRIPTION`) · Zenodo · r-universe
(`thedivingshellyfish.r-universe.dev`) · OpenSSF Best Practices entry. Passwords
and keys never go into this repository. Releases need no secret key.

## If maintenance ends

1. Say so at the top of both READMEs, on the website and in the Discussions, with
   a date.
2. Look for new maintainers there first. Hand over the access listed above.
3. Publish a last release, so that the final state is on Zenodo with a DOI.
4. Tell CRAN: a new maintainer address, or the package is archived.
5. Set the GitHub repository to *archived*. Code and history stay readable.

These steps need somebody with access. While there is no deputy, they can only be done by
the maintainer. If the maintainer is not there any more, a copy (fork) of the repository
under a new name is the way: the licence allows it, and building, testing and releasing
need nothing that is not in the repository.

Nobody loses data: a project is one SQLite file on your own computer, and
`qda_export()` and `qda_export_qdpx()` write open formats. The MIT licence allows
everybody to continue jellyqda.
