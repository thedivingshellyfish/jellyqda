// jellyqda :: dev/browser-test/typing.js -- does typed text survive in the app?
//
// Types in a real browser (Playwright, Chromium), saves, goes on typing and then
// reads the project file. testthat has no browser, and several bugs that lost
// text happened between browser and server only (F-20, ST-53 to ST-65).
//
// Usage, from the root of the source folder (needs R with the package's
// dependencies, python3, Node.js and Playwright with Chromium):
//   node dev/browser-test/typing.js                all checks
//   node dev/browser-test/typing.js ST-60 ST-65    only these
//   ROOT=/path/to/older/version node dev/browser-test/typing.js
//   JOBS=1 node dev/browser-test/typing.js         one app at a time (default: 3)
// The exit code is 1 if a check fails. Not run by GitHub Actions.

const { chromium } = require('playwright');
const { spawn, execFileSync } = require('child_process');
const path = require('path');
const fs = require('fs');

const ROOT = path.resolve(process.env.ROOT || path.join(__dirname, '..', '..'));
const PORT = Number(process.env.PORT || 8795);
const JOBS = Number(process.env.JOBS || 3);   // apps at the same time, ports PORT, PORT + 1 ...
const ONLY = process.argv.slice(2);
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// in: path of a project file, SQL that gives one text; out: this text or null
function read(db, sql) {
  const code = 'import sqlite3,sys,json; r=sqlite3.connect(sys.argv[1]).execute(sys.argv[2]).fetchone(); print(json.dumps(r and r[0]))';
  return JSON.parse(execFileSync('python3', ['-c', code, db, sql]).toString());
}
const NEWEST_MEMO = 'SELECT text_ FROM memos ORDER BY id DESC LIMIT 1';

// start the app on `port` with a fresh project; out: {page, db, stop()}
async function start(browser, port, megabytes) {
  const app = spawn('Rscript', [path.join(__dirname, 'app.R'), String(port), ROOT, String(megabytes)],
                    { detached: true, env: { ...process.env, LC_ALL: 'C.UTF-8' } });
  let log = '';
  app.stdout.on('data', (d) => { log += d; }); app.stderr.on('data', (d) => { log += d; });
  const stop = async () => { try { process.kill(-app.pid); } catch (e) { /* already gone */ } await wait(800); };
  for (let i = 0; i < 240 && !/Listening on/.test(log); i++) await wait(250);
  if (!/Listening on/.test(log)) { await stop(); throw new Error('app did not start: ' + log.slice(-500)); }
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 } });
  page.on('pageerror', (e) => { page.jqError = e.message; });
  await page.goto(`http://127.0.0.1:${port}/?lang=de`);
  await page.waitForSelector('[data-newmemo="project"]', { timeout: 60000 });
  await wait(1200);
  return { page, db: log.match(/^DB (.*?) *$/m)[1], stop: async () => { await page.close(); await stop(); } };
}

async function type(page, text, delay = 10) { await page.keyboard.type(text, { delay }); }
async function save(page) { await page.keyboard.press('Control+s'); }
async function newMemo(page, kind = 'project') {
  await page.click(`[data-newmemo="${kind}"]`);
  await page.waitForFunction((k) => document.querySelector('.memocard.new.kind-' + k), kind);
  await wait(500);
  await page.click('#memo_new_text');
}
async function openComment(page) {   // the coding of the project
  await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' }));
  await wait(1000);
  await page.click('#doc mark, #doc .coded');
  await page.waitForSelector('#cb_comment');
  await page.click('#cb_comment');
}
async function markPassage(page) {
  await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' }));
  await wait(1000);
  await page.evaluate(() => Shiny.setInputValue('seg_click', 2, { priority: 'event' }));
  await page.waitForSelector('#memo_field');
  await page.click('#memo_field');
}
const notes = (page) => page.$$eval('.shiny-notification', (n) => n.map((x) => x.innerText).join(' | '));

// the project file disappears while something is typed, "Projekt retten" is clicked
async function rescue({ page, db }) {
  fs.unlinkSync(db);
  await page.waitForSelector('#rescue_btn', { timeout: 15000 });
  await wait(600);
  await Promise.all([page.waitForEvent('load'), page.click('#rescue_btn')]);
  await wait(2500);
  return db.replace('.jellyqda', ' (gerettet).jellyqda');
}

// name, what to do ({page, db}, equal(what, got, expected)), size of the original
const CHECKS = [
  ['ST-53 a new memo goes on after Ctrl+S', async ({ page, db }, equal) => {
    await newMemo(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 40);
    await wait(2500); await save(page); await wait(2500);
    equal('project', read(db, NEWEST_MEMO), 'eins zwei');
  }, 20],
  ['ST-60 Ctrl+S twice in a new memo, typing all the time', async ({ page, db }, equal) => {
    for (const delay of [2, 15, 35, 60]) {
      await newMemo(page); await type(page, 'eins', delay); await save(page); await type(page, ' zwei', delay);
      await save(page); await type(page, ' drei', delay); await wait(4000);
      equal(`project, ${delay} ms`, read(db, NEWEST_MEMO).slice(0, 9), 'eins zwei');
      const id = read(db, 'SELECT max(id) FROM memos');
      equal(`field, ${delay} ms`, await page.$eval('#memo_edit_memo_' + id, (f) => f.value).catch(() => null), 'eins zwei drei');
      await save(page); await wait(3000);
      equal(`project after the third, ${delay} ms`, read(db, NEWEST_MEMO), 'eins zwei drei');
      await page.click('[data-canceledit]'); await wait(800);
    }
  }, 20],
  ['ST-60 Ctrl+S, then the Save button of the form', async ({ page, db }, equal) => {
    await newMemo(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 2);
    await page.evaluate(() => { const b = document.querySelector('[data-memonew="save"]'); if (b) b.click(); });
    await wait(4000);
    equal('project', read(db, NEWEST_MEMO), 'eins zwei');
    equal('memos', read(db, 'SELECT count(*) FROM memos'), 2);
    equal('form closed', await page.$('.memocard.editing') === null, true);
  }, 20],
  ['ST-61 a filter does not hide the memo being written', async ({ page, db }, equal) => {
    const hide = [() => page.click('[data-memofilter="document"]'), () => page.fill('#memo_search', 'gibtsnicht'),
                  () => page.check('#memo_only_doc')];
    for (const [i, act] of hide.entries()) {
      await act(); await wait(1200);
      await newMemo(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 60);
      await wait(2500); await save(page); await wait(2000);
      equal(`project, filter ${i + 1}`, read(db, NEWEST_MEMO), 'eins zwei');
      await page.click('[data-canceledit]', { timeout: 2000 }).catch(() => {}); await wait(600);
    }
  }, 1],
  ['ST-63 another kind of memo keeps the text', async ({ page, db }, equal) => {
    await page.evaluate(() => Shiny.setInputValue('sel_code', 1, { priority: 'event' })); await wait(1000);
    await newMemo(page); await type(page, 'angefangen'); await newMemo(page, 'code');
    equal('field', await page.$eval('#memo_new_text', (f) => f.value), 'angefangen');
    await page.click('[data-memonew="save"]'); await wait(1200);
    equal('project', read(db, "SELECT m.text_ || ' ' || c.label FROM memos m JOIN codes c ON c.id = m.code_id"), 'angefangen A');
    await newMemo(page);
    equal('empty after saving', await page.$eval('#memo_new_text', (f) => f.value), '');
    await type(page, 'verworfen'); await page.click('[data-memonew="cancel"]'); await wait(600); await newMemo(page);
    equal('empty after cancelling', await page.$eval('#memo_new_text', (f) => f.value), '');
    await type(page, 'mit Strg+S'); await save(page); await wait(2500); await newMemo(page, 'code');
    equal('empty after Ctrl+S', await page.$eval('#memo_new_text', (f) => f.value), '');
  }, 1],
  ['ST-53 the coding guideline goes on after Ctrl+S', async ({ page, db }, equal) => {
    await page.evaluate(() => Shiny.setInputValue('guide_code', 1, { priority: 'event' }));
    await page.waitForSelector('#guide_def'); await wait(600); await page.click('#guide_def');
    await type(page, 'eins'); await save(page); await type(page, ' zwei', 40); await wait(2500); await save(page); await wait(2500);
    equal('project', read(db, 'SELECT description FROM codes WHERE id = 1'), 'eins zwei');
  }, 20],
  ['ST-55 Ctrl+S twice in a comment', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 2); await save(page); await wait(5000);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'eins zwei');
    equal('false alarm', /anderer Text/.test(await notes(page)), false);
  }, 40],
  ['ST-56 ST-64 Enter in a comment, once and twice', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'eins'); await page.keyboard.press('Enter'); await type(page, ' zwei', 2);
    await page.keyboard.press('Enter'); await type(page, ' drei', 2); await wait(2500);
    equal('field', await page.$eval('#cb_comment', (f) => f.value), 'eins zwei drei');
    await save(page); await wait(2500);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'eins zwei drei');
  }, 1],
  ['EN-43 Ctrl+S right after Enter', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'eins'); await page.keyboard.press('Enter'); await type(page, ' zwei', 2); await save(page);
    await wait(3000);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'eins zwei');
    equal('false alarm', /anderer Text/.test(await notes(page)), false);
  }, 1],
  ['ST-59 Ctrl+M takes the last letters', async ({ page, db }, equal) => {
    await markPassage(page); await type(page, 'per Taste', 2); await page.keyboard.press('Control+m'); await wait(1500);
    equal('project', read(db, NEWEST_MEMO), 'per Taste');
  }, 1],
  ['ST-65 rescue: new memo, open memo, comment, coding bar', async (app, equal) => {
    const { page, db } = app;
    await openComment(page); await type(page, 'Kommentar');
    await page.click('[data-editmemo="memo_1"]'); await page.waitForSelector('#memo_edit_memo_1');
    await page.click('#memo_edit_memo_1'); await page.keyboard.press('End'); await type(page, ' und neu');
    await newMemo(page); await type(page, 'neues Memo'); await page.click('#memo_new_title'); await type(page, 'Titel');
    await markPassage(page); await type(page, 'in der Leiste');
    const rescued = await rescue(app);
    equal('comment', read(rescued, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar');
    equal('open memo', read(rescued, 'SELECT text_ FROM memos WHERE id = 1'), 'alt und neu');
    equal('new memo', read(rescued, "SELECT title || ': ' || text_ FROM memos WHERE id = 2"), 'Titel: neues Memo');
    equal('bar shown', /„in der Leiste“/.test(await notes(page)), true);
    equal('left in the browser', await page.evaluate(() => sessionStorage.length + Object.values(localStorage).filter((v) => /neues Memo|Leiste/.test(v)).length), 0);
  }, 1],
  ['ST-65 rescue: coding guideline', async (app, equal) => {
    const { page } = app;
    await page.evaluate(() => Shiny.setInputValue('guide_code', 1, { priority: 'event' }));
    await page.waitForSelector('#guide_def'); await wait(600); await page.click('#guide_def'); await type(page, 'Definition');
    equal('project', read(await rescue(app), 'SELECT description FROM codes WHERE id = 1'), 'Definition');
  }, 1],
  ['ST-65 rescue: name of a new case', async (app, equal) => {
    const { page } = app;
    await page.click('#cases_btn'); await page.waitForSelector('#case_new'); await wait(600); await page.click('#case_new'); await type(page, 'Fall Neu');
    await rescue(app);
    equal('shown', /„Fall Neu“/.test(await notes(page)), true);
  }, 1],
  ['ST-65 rescue: Mayring table', async (app, equal) => {
    const { page } = app;
    await page.click('#analysis_btn'); await page.waitForSelector('.modal-dialog a[data-value="mayring"]'); await wait(600);
    await page.click('.modal-dialog a[data-value="mayring"]');
    await page.waitForSelector('textarea[data-mayfield="paraphrase"]'); await page.click('textarea[data-mayfield="paraphrase"]');
    await type(page, 'Paraphrase');
    equal('project', read(await rescue(app), 'SELECT paraphrase FROM codings WHERE id = 1'), 'Paraphrase');
  }, 1],
];

async function check(browser, port, [name, act, megabytes]) {
  const wrong = [];
  try {
    const app = await start(browser, port, megabytes);
    try {
      await act(app, (what, got, expected) => {
        if (got !== expected) wrong.push(`${what}: ${JSON.stringify(got)}, expected ${JSON.stringify(expected)}`);
      });
      if (app.page.jqError) wrong.push('JavaScript error: ' + app.page.jqError);
    } finally { await app.stop(); }
  } catch (e) { wrong.push(e.message.split('\n')[0]); }
  console.log((wrong.length ? 'FAILED ' : 'ok     ') + [name, ...wrong].join('\n         '));
  if (wrong.length) process.exitCode = 1;
}

(async () => {
  const browser = await chromium.launch();
  const left = CHECKS.filter(([name]) => !ONLY.length || ONLY.some((o) => name.split(' ').includes(o)));
  await Promise.all(Array.from({ length: JOBS }, async (_, i) => {
    while (left.length) await check(browser, PORT + i, left.shift());
  }));
  await browser.close();
})();
