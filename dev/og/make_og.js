// Social media preview images (Open Graph, 1200 x 630) for the website:
//   website/assets/og/{home,join,ethics}-{en,de}.png
// Shown by Mastodon, Bluesky, LinkedIn, messengers … when someone shares a
// link (og:image in the page heads). Rendered with Playwright's Chromium:
//
//   node dev/og/make_og.js
//
// Look: the jellyqda family gradient, the jellyfish of the logos, the
// headline of the page; the join images show the five thank-you badges
// (website/assets/badges/, see dev/badges/make_badges.py).
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..", "..", "website");
const out = path.join(root, "assets", "og");
const badge = (id, lang) => fs.readFileSync(path.join(root, "assets", "badges", `${id}-${lang}.svg`), "utf8")
  .replace(/id="(bg|gloss)-/g, `id="$1-${id}x-`).replace(/url\(#(bg|gloss)-/g, `url(#$1-${id}x-`);

const JELLY = `<svg viewBox="0 0 64 64" width="300" height="300" aria-hidden="true">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#a78bfa"/><stop offset="1" stop-color="#38bdf8"/></linearGradient>
  <linearGradient id="gl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".45"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient></defs>
  <rect width="64" height="64" rx="18" fill="url(#g)"/><rect width="64" height="64" rx="18" fill="url(#gl)"/>
  <path d="M16 32c0-9 7-16 16-16s16 7 16 16c0 2-1.5 3-3 3H19c-1.5 0-3-1-3-3z" fill="#fff"/>
  <path d="M22 37c0 6-3 8-3 12M28 37c0 6 2 8 0 13M36 37c0 6-2 8 0 13M42 37c0 6 3 8 3 12" stroke="#fff" stroke-width="3" fill="none" stroke-linecap="round"/>
  <circle cx="27" cy="27" r="2.3" fill="#4c3fb0"/><circle cx="37" cy="27" r="2.3" fill="#4c3fb0"/>
  <path d="M29.5 30.5q2.5 2 5 0" stroke="#4c3fb0" stroke-width="1.6" fill="none" stroke-linecap="round"/></svg>`;

const IMAGES = {
  "home-en": { kicker: "R package · free · open source", h: "Code your interviews in R.<br>Fully offline, every step on record.",
    p: ["Qualitative content analysis in RStudio", "Mayring · intercoder · REFI-QDA", "Your data never leaves your computer"], art: "jelly" },
  "home-de": { kicker: "R-Paket · kostenlos · Open Source", h: "Interviews kodieren in R.<br>Komplett offline, jeder Schritt nachvollziehbar.",
    p: ["Qualitative Inhaltsanalyse in RStudio", "Mayring · Intercoder · REFI-QDA", "Deine Daten verlassen nie deinen Rechner"], art: "jelly" },
  "join-en": { kicker: "jellyqda · get involved", h: "Join the bloom 🪼",
    p: ["Try it, share it, ask, give feedback, help build it", "Every step comes with a jellyfish badge"], art: "badges", lang: "en" },
  "join-de": { kicker: "jellyqda · mach mit", h: "Tauch mit ein 🪼",
    p: ["Ausprobieren, weitersagen, fragen, mitgestalten", "Für jeden Schritt ein Quallen-Abzeichen"], art: "badges", lang: "de" },
  "ethics-en": { kicker: "jellyqda · ethics", h: "AI, sovereignty<br>and responsibility",
    p: ["Built with AI – no AI in the analysis", "Data, infrastructure, design", "Open questions to discuss"], art: "jelly" },
  "ethics-de": { kicker: "jellyqda · Ethik", h: "KI, Souveränität<br>und Verantwortung",
    p: ["Mit KI gebaut – keine KI in der Auswertung", "Daten, Infrastruktur, Gestaltung", "Offene Fragen zum Mitdiskutieren"], art: "jelly" },
};

function html(c) {
  const art = c.art === "jelly"
    ? `<div class="art">${JELLY}</div>`
    : `<div class="badges">${["tried", "shared", "bloom", "feedback", "crew"].map((b) => `<div class="b">${badge(b, c.lang)}</div>`).join("")}</div>`;
  return `<!doctype html><html><head><meta charset="utf-8"><style>
  html,body{margin:0;width:1200px;height:630px;overflow:hidden}
  body{font-family:-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;color:#17202c;
    background:radial-gradient(1200px 700px at 100% 0%,#e9e3ff 0%,transparent 60%),radial-gradient(900px 600px at 0% 100%,#d9f3fb 0%,transparent 60%),#f6f8fb}
  .wrap{position:absolute;inset:0;padding:64px 72px;display:flex;gap:40px;align-items:center}
  .txt{flex:1;min-width:0}
  .k{font-size:22px;font-weight:800;letter-spacing:.12em;text-transform:uppercase;color:#5b6678;margin:0 0 22px}
  h1{font-size:${c.art === "jelly" ? 56 : 76}px;line-height:1.12;letter-spacing:-.02em;margin:0 0 30px;font-weight:850}
  ul{list-style:none;margin:0;padding:0;display:grid;gap:12px}
  li{font-size:27px;color:#3b4657;display:flex;gap:14px;align-items:center}
  li::before{content:"";width:12px;height:12px;border-radius:4px;background:linear-gradient(135deg,#a78bfa,#38bdf8);flex:none}
  .art svg{filter:drop-shadow(0 24px 40px rgba(76,63,176,.35))}
  .brand{position:absolute;left:72px;bottom:40px;font-size:24px;font-weight:800;color:#2c6fbb;display:flex;gap:10px;align-items:center}
  .url{position:absolute;right:72px;bottom:42px;font-size:21px;color:#5b6678}
  .badges{position:absolute;left:72px;right:72px;bottom:96px;display:flex;justify-content:space-between}
  .badges .b svg{width:190px;height:auto;filter:drop-shadow(0 14px 22px rgba(23,49,92,.22))}
  .badges .b:nth-child(odd){transform:rotate(-4deg) translateY(8px)} .badges .b:nth-child(even){transform:rotate(3deg)}
  .join .wrap{align-items:flex-start;padding-top:54px}
  </style></head><body class="${c.art === "jelly" ? "" : "join"}"><div class="wrap"><div class="txt">
  <p class="k">${c.kicker}</p><h1>${c.h}</h1>${c.art === "jelly" ? `<ul>${c.p.map((x) => `<li>${x}</li>`).join("")}</ul>` : `<ul style="display:flex;gap:30px">${c.p.map((x) => `<li style="font-size:24px;white-space:nowrap">${x}</li>`).join("")}</ul>`}
  </div>${c.art === "jelly" ? art : ""}</div>${c.art === "jelly" ? "" : art}
  <div class="url">thedivingshellyfish.github.io/jellyqda</div></body></html>`;
}

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, deviceScaleFactor: 1 });
  for (const [name, c] of Object.entries(IMAGES)) {
    await page.setContent(html(c));
    await page.screenshot({ path: path.join(out, name + ".png") });
    console.log("wrote website/assets/og/" + name + ".png");
  }
  await browser.close();
})();
