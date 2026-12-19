"""Generate the jellyfish thank-you badges of the join page.

Writes website/assets/badges/<id>-<lang>.svg (5 badges x EN/DE). The PNG
versions (512 px wide) are rendered from these SVGs with dev/badges/png.js.

    python3 dev/badges/make_badges.py && node dev/badges/png.js

Look: the jellyfish of the jellyqda family logos on a coloured gradient
medal, a small symbol for the action, the badge name and "jellyqda" below.
The symbols and the jellyfish are SVG pieces in dev/assets/ (first line a
comment). Change names here, never in the generated SVG files themselves.
"""
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "website" / "assets" / "badges"

# id, gradient colours, symbol, English name, German name
BADGES = [
    ("tried", ("#38bdf8", "#a78bfa"), "play", "Tried it", "Ausprobiert"),
    ("shared", ("#f472b6", "#fb923c"), "share", "Spread the word", "Weitergesagt"),
    ("bloom", ("#818cf8", "#2dd4bf"), "bloom", "In the bloom", "Im Schwarm"),
    ("feedback", ("#facc15", "#f97316"), "bubble", "Gave feedback", "Feedback gegeben"),
    ("crew", ("#34d399", "#a78bfa", "#f78fb3"), "heart", "Co-creator", "Mitgestaltet"),
]

ASSETS = Path(__file__).resolve().parents[1] / "assets"


def asset_lines(name):
    """In: file name in dev/assets/. Out: its lines without the first one (the header comment)."""
    return (ASSETS / name).read_text(encoding="utf-8").rstrip("\n").split("\n")[1:]


# small symbols, drawn in a 24x24 box (white on the medal); lines joined without separator
SYMBOLS = {name: "".join(asset_lines(f"{name}.svg")) for name in ("play", "share", "bloom", "bubble", "heart")}

# the jellyfish on the medal (240x300 box), each line on its own line
JELLY = "\n" + "\n".join(asset_lines("badge-jelly.svg"))


def svg(bid, colours, symbol, name, lang):
    stops = "".join(
        f'<stop offset="{i / (len(colours) - 1):.2f}" stop-color="{c}"/>' for i, c in enumerate(colours))
    size = 24 if len(name) <= 14 else 21 if len(name) <= 18 else 18.5
    label = "Badge" if lang == "en" else "Abzeichen"
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 300" width="240" height="300" role="img" aria-label="jellyqda {label}: {name}">
  <title>jellyqda – {name}</title>
  <defs>
    <linearGradient id="bg-{bid}" x1="0" y1="0" x2="1" y2="1">{stops}</linearGradient>
    <linearGradient id="gloss-{bid}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".45"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></linearGradient>
  </defs>
  <rect x="4" y="4" width="232" height="292" rx="40" fill="#fff"/>
  <rect x="4" y="4" width="232" height="292" rx="40" fill="none" stroke="#e3e8f0" stroke-width="2"/>
  <rect x="20" y="20" width="200" height="200" rx="48" fill="url(#bg-{bid})"/>
  <rect x="20" y="20" width="200" height="200" rx="48" fill="url(#gloss-{bid})"/>
  <g>{JELLY}
  </g>
  <circle cx="184" cy="184" r="23" fill="#17202c" fill-opacity=".28"/>
  <g transform="translate(172 172)">{SYMBOLS[symbol]}</g>
  <text x="120" y="256" text-anchor="middle" font-family="-apple-system, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="{size}" font-weight="800" fill="#17202c">{name}</text>
  <text x="120" y="280" text-anchor="middle" font-family="-apple-system, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif" font-size="13" font-weight="700" letter-spacing="2" fill="#5b6678">JELLYQDA</text>
</svg>
'''


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for bid, colours, symbol, en, de in BADGES:
        for lang, name in (("en", en), ("de", de)):
            (OUT / f"{bid}-{lang}.svg").write_text(svg(bid, colours, symbol, name, lang), encoding="utf-8")
    print(f"{len(BADGES) * 2} badges written to {OUT}")
