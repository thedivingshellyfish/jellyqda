# Pictures of the developer tools

SVG pieces read by the tools in `dev/`, so that no picture is written as a
string inside code (ClearFOSS RC-5a). The first line of each file is a
comment and is left out when the file is read.

| File | Used by | Content |
|------|---------|---------|
| `play.svg`, `share.svg`, `bloom.svg`, `bubble.svg`, `heart.svg` | `dev/badges/make_badges.py` | symbol of each badge (24x24, white); lines joined without separator |
| `badge-jelly.svg` | `dev/badges/make_badges.py` | the jellyfish on the badge medal (240x300 box) |

The preview images (`dev/og/make_og.js`) use the logo itself,
`website/jellyqda-logo.svg`.
