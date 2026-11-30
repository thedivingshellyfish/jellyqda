// Render website/assets/badges/*.svg to PNG (512 px wide, transparent corners)
// with Playwright's Chromium: node dev/badges/png.js
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const dir = path.join(__dirname, '..', '..', 'website', 'assets', 'badges');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 240, height: 300 }, deviceScaleFactor: 512 / 240 });
  for (const f of fs.readdirSync(dir).filter((n) => n.endsWith('.svg'))) {
    const svg = fs.readFileSync(path.join(dir, f), 'utf8');
    await page.setContent(`<html><body style="margin:0;background:transparent">${svg}</body></html>`);
    await page.locator('svg').screenshot({ path: path.join(dir, f.replace(/\.svg$/, '.png')), omitBackground: true });
  }
  await browser.close();
  console.log('PNGs written to', dir);
})();
