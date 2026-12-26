// jellyqda :: dev/screenshots/shoot.js -- make the app screenshots again
//
// Starts the app on a fresh, fictional demo project (dev/screenshots/app.R,
// project.R) once per language and takes the screenshots listed in SHOTS
// with Playwright (Chromium), at 2x like the existing ones:
//   English -> docs/screenshots/<name>.png
//   German  -> docs/screenshots/de/<name>.png
//
// Usage, from the root of the source folder (needs R with the package's
// dependencies, Node.js and Playwright with Chromium):
//   node dev/screenshots/shoot.js                 all shots, both languages
//   node dev/screenshots/shoot.js 15 16           only these (name prefixes)
//   OUT=/tmp/shots node dev/screenshots/shoot.js  write somewhere else
//   LANGS=de node dev/screenshots/shoot.js        one language
//
// Only the screenshots listed here are made by the script; the others in
// docs/screenshots are still made by hand. Add a shot: one entry in SHOTS.
// The assistant tour uses byte-equal copies of some screenshots: copy them
// over after a change (see jellyqda-assistant).

const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs');
const http = require('http');

const ROOT = path.resolve(__dirname, '..', '..');
const OUT = process.env.OUT || path.join(ROOT, 'docs', 'screenshots');
const LANGS = (process.env.LANGS || 'en,de').split(',');
const ONLY = process.argv.slice(2);
const PORT = Number(process.env.PORT || 8790);

// wait until Shiny is idle (no "busy" class, nothing recalculating)
async function idle(page, ms = 400) {
  await page.waitForTimeout(150);
  await page.waitForFunction(() => !document.documentElement.classList.contains('shiny-busy') &&
    !document.querySelector('.recalculating'), null, { timeout: 30000 });
  await page.waitForTimeout(ms);
}
async function openPanel(page, id) {
  await page.evaluate((id) => jqSetPanel(id, false), id);
  await idle(page);
}
// as a click on the code (without hovering, so its action buttons stay hidden)
async function selectCode(page, n = 0) {
  await page.evaluate((n) => {
    const id = parseInt(document.querySelectorAll('#code_tree [data-selcode]')[n].getAttribute('data-selcode'), 10);
    jqMarkSelCode(id);
    Shiny.setInputValue('sel_code', id, { priority: 'event' });
  }, n);
  await idle(page, 800);
}
async function openDoc(page, n = 0) {
  await page.locator('#doc_tree [data-src]').nth(n).click();
  await idle(page);
}
// screenshot of an element; a panel is shown at its full height first (no
// inner scroll bar), then cut to at most maxH CSS pixels
async function shotOf(page, sel, file, maxH) {
  await page.evaluate((sel) => {
    const el = document.querySelector(sel);
    if (!el || !el.classList.contains('panel')) return;
    document.querySelectorAll('.panel').forEach((p) => { if (p !== el && p.parentElement === el.parentElement) p.style.display = 'none'; });
    el.style.flex = 'none'; el.style.height = 'auto'; el.style.maxHeight = 'none';
    const body = el.querySelector('.panelbody');
    if (body) { body.style.maxHeight = 'none'; body.style.height = 'auto'; body.style.overflow = 'visible'; }
  }, sel);
  await page.waitForTimeout(300);
  const el = page.locator(sel).first();
  let b = await el.boundingBox();
  if (!maxH && b.y + b.height > 900) {      // taller than the window (a dialog): make the window taller
    await page.setViewportSize({ width: 1440, height: Math.ceil(b.y + b.height) + 40 });
    await page.waitForTimeout(400);
    b = await el.boundingBox();
  }
  if (maxH && b.height > maxH) {
    await page.setViewportSize({ width: 1440, height: Math.max(900, Math.ceil(b.y + maxH) + 20) });
    await page.screenshot({ path: file, clip: { x: b.x, y: b.y, width: b.width, height: maxH } });
  } else {
    await el.screenshot({ path: file });
  }
}

// name, what to do, then what to take (null = the whole window)
const SHOTS = [
  ['01-uebersicht', async (p) => { await openDoc(p); await selectCode(p); await openPanel(p, 'panel-summary'); }, null],
  ['02-uebersicht-dark', async (p) => { await openDoc(p); await selectCode(p); await openPanel(p, 'panel-summary'); }, null, { dark: true }],
  // down to the import buttons; the settings are the ones "First steps" recommends (C-16)
  ['03-dokumente-import', async (p) => {
    await openDoc(p);
    await p.selectOption('#import_segrule', 'speaker');
    await idle(p);
  }, ['#panel-docs', 562]],
  ['13-codings-eines-codes', async (p) => { await openDoc(p); await selectCode(p); }, ['#panel-segs', 386]],
  ['15-code-matrix', async (p) => { await openPanel(p, 'panel-matrix'); }, ['#panel-matrix']],
  ['16-summary-grid', async (p) => {
    await openPanel(p, 'panel-summary');
    await p.locator('#sum_matrix td.sumcell.has').first().click();
    await idle(p);
  }, ['#panel-summary']],
  // paraphrase and generalisation are typed in, as a person would
  ['32-mayring', async (p) => {
    await p.locator('#analysis_btn').click();
    await p.locator('.modal-dialog a[data-value="mayring"]').click();
    // not idle(): the tables of the hidden tabs stay "recalculating"
    await p.waitForSelector('.mayring textarea');
    const words = p.jqLang === 'de'
      ? ['Früh Verantwortung im kleinen Betrieb', 'Verantwortung als Vorteil von KMU', 'Wechsel war riskant, erst weniger Gehalt', 'Finanzielles Risiko beim Wechsel']
      : ['Early responsibility in a small company', 'Responsibility as an advantage of SMEs', 'Changing was risky, less pay at first', 'Financial risk of changing jobs'];
    for (let i = 0; i < words.length; i++) await p.locator('.mayring textarea').nth(i).fill(words[i]);
    await p.locator('.modal-title').click();      // leaving the field saves it
    await p.waitForTimeout(1500);
  }, ['.modal-dialog', 756]],
  ['45-fragebogen-import', async (p) => {
    await p.locator('#survey_btn').click();
    await idle(p);
    await p.setInputFiles('#survey_file', path.join(ROOT, 'tests', 'testthat', 'fixtures', 'surveys',
      p.jqLang === 'de' ? 'survey_de.xlsx' : 'qualtrics_en.csv'));
    await idle(p, 800);
  }, ['.modal-dialog']],
];

function waitForApp(port, tries = 120) {
  return new Promise((resolve, reject) => {
    const go = (n) => http.get({ host: '127.0.0.1', port, path: '/' }, (r) => { r.resume(); resolve(); })
      .on('error', () => n > 0 ? setTimeout(() => go(n - 1), 500) : reject(new Error('app did not start')));
    go(tries);
  });
}

// One screenshot: start a fresh app (and project) for it, so no state is
// left from the shot before, run its action, save the picture, stop the app.
// in: browser, lang ('en'/'de'), dir (output folder), name, act (async
// action on the page), take ([selector, padding] or undefined = whole
// page), opt ({dark}); out: the PNG <dir>/<name>.png, exit code 1 on failure
async function shoot(browser, lang, dir, name, act, take, opt) {
  const app = spawn('Rscript', [path.join('dev', 'screenshots', 'app.R'), lang, String(PORT)],
                    { cwd: ROOT, stdio: ['ignore', 'ignore', 'pipe'], detached: true,
                      env: { ...process.env, LC_ALL: 'C.UTF-8' } });
  let log = ''; app.stderr.on('data', (d) => { log += d; });
  try {
    await waitForApp(PORT);
    const ctx = await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2,
                                           reducedMotion: 'reduce', colorScheme: opt.dark ? 'dark' : 'light' });
    await ctx.addInitScript((dark) => {
      localStorage.clear();
      if (dark) localStorage.setItem('jellyqda_dark', '1');
    }, !!opt.dark);
    const page = await ctx.newPage();
    page.jqLang = lang;
    await page.goto(`http://127.0.0.1:${PORT}/?lang=${lang}`);
    await page.waitForSelector('#code_tree [data-selcode]', { timeout: 60000 });
    await idle(page, 800);
    await act(page);
    const file = path.join(dir, name + '.png');
    if (take) await shotOf(page, take[0], file, take[1]); else await page.screenshot({ path: file });
    console.log(lang, name, '->', path.relative(ROOT, file));
    await ctx.close();
  } catch (e) {
    console.error(lang, name, 'FAILED:', e.message, '\n', log.slice(-2000));
    process.exitCode = 1;
  } finally {
    // Rscript starts R as a child process: stop the whole group, so the
    // port is free for the next shot
    try { process.kill(-app.pid); } catch (e) { /* already gone */ }
    await new Promise((r) => setTimeout(r, 1000));
  }
}

(async () => {
  const browser = await chromium.launch();
  for (const lang of LANGS) {
    const dir = lang === 'de' ? path.join(OUT, 'de') : OUT;
    fs.mkdirSync(dir, { recursive: true });
    for (const [name, act, take, opt = {}] of SHOTS) {
      if (ONLY.length && !ONLY.some((o) => name.startsWith(o))) continue;
      await shoot(browser, lang, dir, name, act, take, opt);
    }
  }
  await browser.close();
})();
