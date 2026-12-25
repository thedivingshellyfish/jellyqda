# Releasing with a signature

`.github/workflows/release.yml` starts when a tag `vX.Y.Z` is pushed. It checks
that tag, `DESCRIPTION` and `NEWS.md` name the same version, builds the CRAN
tarball (`dev/cran-build.sh`), runs `R CMD check --as-cran`, signs the tarball
with Sigstore (no secret key to look after) and publishes the GitHub release.
Development versions (`X.Y.Z.9000` and up) are refused.

The release notes are the part `## In short` of the version in `NEWS.md`, with a link
to the whole file. Without that part the whole section is taken; if it is longer than
120,000 characters, the run stops (GitHub takes about 125,000).

When to release and what to change before: [MAINTAINING.md](../../MAINTAINING.md).
Do not publish the release by hand, push the tag:

```bash
git tag -a v0.12.0 -m "jellyqda 0.12.0"
```

```bash
git push origin v0.12.0
```

If the run is red, nothing is published, at most a draft. Repair the cause,
delete the draft and the tag, tag again.

## Once, in the settings of the repository

- *Settings → General → Releases*: "Enable release immutability".
- *Settings → Rules → Rulesets*: tag ruleset for `v*`, restrict updates and
  deletions.

## Sign an older release

*Actions → release → Run workflow*, with the tag. This works only for tags that
already have `dev/cran-build.sh`, which is v0.11.0 and later. The signature says
"built today from this tag", not "the same file as back then".

## Check a release

```bash
sha256sum -c SHA256SUMS
```

```bash
cosign verify-blob jellyqda_0.12.0.tar.gz \
  --bundle jellyqda_0.12.0.tar.gz.sigstore.json \
  --certificate-identity "https://github.com/thedivingshellyfish/jellyqda/.github/workflows/release.yml@refs/tags/v0.12.0" \
  --certificate-oidc-issuer "https://token.actions.githubusercontent.com"
```

For a release that was signed afterwards (by hand, from `main`) the identity
ends in `@refs/heads/main` instead of `@refs/tags/v…`.
