# The jellyqda family footer

One footer for every jellyqda site: the landing page links, the live demo,
the assistant, the converter, drift & play, the join page, the ethics page
(AI, sovereignty and responsibility), GitHub and the
legal notice & privacy policy.

| File | What |
|---|---|
| `family-footer.de.html`, `family-footer.en.html` | **the source** – change links or texts here, both languages together |
| `family_footer.py` | master copy of the script that puts the footer into a page; each tool repository has a copy in `tools/family_footer.py` |

How it reaches the tools: every tool page has the markers
`<!-- jq-family-footer:de:start -->` … `<!-- jq-family-footer:de:end -->` (and/or
`:en:`). `tools/family_footer.py <tool> FILE…` downloads the current source from
this repository (`main`) and replaces what is between the markers; the link of
the current tool gets `aria-current="page"`.

- converter, assistant: in `pages.yml` after `build.py`, on every push and every Monday
- demo: in `pages.yml` before the loading page is copied, on every push and every Monday
- drift & play (no build step): workflow `family-footer.yml` every Monday,
  commits the updated pages if something changed

So after a change here, the tools follow by the next Monday – or at once via
**Actions → (workflow) → Run workflow** in the tool repository. The pages in
the tool repositories also hold the footer as committed HTML, so they work
offline, without JavaScript and even if the download fails (the script then
keeps the footer it has and only warns).
