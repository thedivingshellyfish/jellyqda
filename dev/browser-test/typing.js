// jellyqda :: dev/browser-test/typing.js -- does typed text survive in the app?
//
// Types in a real browser (Playwright, Chromium), saves, goes on typing and then
// reads the project file. testthat has no browser, and several bugs that lost
// text happened between browser and server only (F-20, ST-53 to ST-72).
// The checks called EN-11 look at other things only a browser can show: narrow
// windows, dragging, the report in its own tab. Before, tests searched the source
// for a wording: they failed after a harmless change and passed when it was broken.
//
// Usage, from the root of the source folder (needs R with the package's
// dependencies, python3, Node.js and Playwright with Chromium):
//   node dev/browser-test/typing.js                all checks
//   node dev/browser-test/typing.js ST-60 ST-65    only these (a word of their name)
//   ROOT=/path/to/older/version node dev/browser-test/typing.js
//   JOBS=1 node dev/browser-test/typing.js         one app at a time (default: 3)
// The exit code is 1 if a check fails. GitHub runs it when the app changes
// (.github/workflows/browser-test.yml).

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
  // the server stops answering and goes on: as with a very large report
  const freeze = (on) => process.kill(-app.pid, on ? 'SIGSTOP' : 'SIGCONT');
  return { page, freeze, db: log.match(/^DB (.*?) *$/m)[1], stop: async () => { await page.close(); await stop(); } };
}

async function type(page, text, delay = 10) { await page.keyboard.type(text, { delay }); }
// the red X first writes a backup; with a large project on a busy computer that takes longer
async function untilClosed(page) {
  await page.waitForFunction(() => !Shiny.shinyapp.isConnected(), null, { timeout: 40000 }).catch(() => {});
  await wait(500);
}
// the backup of a large project can take longer than any fixed time on a busy computer (EN-71)
async function untilProject(db, sql, wanted) {
  for (let i = 0; i < 40 && !wanted(read(db, sql)); i++) await wait(500);
}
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
async function openGuide(page) {
  await page.evaluate(() => Shiny.setInputValue('guide_code', 1, { priority: 'event' }));
  await page.waitForSelector('#guide_def'); await wait(600); await page.click('#guide_def');
}
async function openMayring(page) {
  await page.click('#analysis_btn'); await page.waitForSelector('.modal-dialog a[data-value="mayring"]'); await wait(600);
  await page.click('.modal-dialog a[data-value="mayring"]');
  await page.waitForSelector('textarea[data-mayfield="paraphrase"]'); await page.click('textarea[data-mayfield="paraphrase"]');
}
async function applyPseudonyms(page, list) {
  await page.click('#pseudo_btn'); await page.waitForSelector('#pseudo_text'); await wait(600);
  await page.fill('#pseudo_text', list); await wait(600); await page.click('#pseudo_ok'); await page.waitForSelector('.pseudo-on'); await wait(600);
}
// another text file with a name in it; out: its text in the project
async function importName(page, db) {
  const file = path.join(path.dirname(db), 'Zweites.txt');
  fs.writeFileSync(file, 'P: Ich bin Anna.\n');
  await page.setInputFiles('#import_files', file); await wait(1500);
  await page.click('#import_btn'); await wait(2500);
  return (project) => read(project, "SELECT frozen_text FROM sources WHERE id = 2");
}
// is the middle of the element what one sees there? A panel out of view is only covered
const inView = (page, selector) => page.$eval(selector, (el) => {
  const box = el.getBoundingClientRect();
  if (!box.width || !box.height) return false;
  const top = document.elementFromPoint(box.left + box.width / 2, box.top + Math.min(box.height / 2, 200));
  return !!top && (el === top || el.contains(top));
});
const notes = (page) => page.$$eval('.shiny-notification', (n) => n.map((x) => x.innerText).join(' | '));

// the project file disappears while something is typed, "Projekt retten" is clicked
async function rescue({ page, db }, others = []) {
  fs.unlinkSync(db);
  // every window looks every 2 s: rescued sooner, the others would never ask (EN-71)
  for (const window of [page, ...others]) await window.waitForSelector('#rescue_btn', { timeout: 15000 });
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
      await untilProject(db, NEWEST_MEMO, (text) => String(text).startsWith('eins zwei'));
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
    await openGuide(page);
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
    await openGuide(page); await type(page, 'Definition');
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
    await openMayring(page); await type(page, 'Paraphrase');
    equal('project', read(await rescue(app), 'SELECT paraphrase FROM codings WHERE id = 1'), 'Paraphrase');
  }, 1],
  ['ST-69 rescue: the list of pseudonyms stays active', async (app, equal) => {
    const { page, db } = app;
    await applyPseudonyms(page, 'Anna = [A]');
    const rescued = await rescue(app);
    equal('shown', await page.waitForSelector('.pseudo-on', { timeout: 15000 }).then(() => true, () => false), true);
    equal('message', /Pseudonymisierung aktiv: 1 Name/.test(await notes(page)), true);
    equal('project', (await importName(page, db))(rescued), 'P: Ich bin [A].');
    equal('original copied', fs.existsSync(path.join(path.dirname(db), 'originals', 'Zweites.txt')), false);
    equal('left in the browser', await page.evaluate(() => JSON.stringify([{ ...sessionStorage }, { ...localStorage }]).includes('Anna')), false);
    equal('left in the project', fs.readFileSync(rescued).includes('Anna'), false);
  }, 1],
  ['ST-70 the coding guideline does not close by Esc or a click beside it', async ({ page, db }, equal) => {
    await openGuide(page); await type(page, 'Definition');
    await page.keyboard.press('Escape'); await wait(800);
    equal('after Esc', await page.$eval('#guide_def', (f) => f.value).catch(() => null), 'Definition');
    await page.mouse.click(5, 500); await wait(800);
    equal('after a click beside it', await page.$eval('#guide_def', (f) => f.value).catch(() => null), 'Definition');
    await page.click('[data-guidesave]'); await wait(1500);
    equal('project', read(db, 'SELECT description FROM codes WHERE id = 1'), 'Definition');
    equal('closed', await page.$('#guide_def') === null, true);
  }, 1],
  ['ST-71 rescue in two windows makes one project', async (app, equal) => {
    const { page, db } = app;
    const second = await page.context().browser().newPage({ viewport: { width: 1600, height: 1000 } });
    await second.goto(page.url()); await second.waitForSelector('[data-newmemo="project"]'); await wait(1500);
    await newMemo(page); await type(page, 'im ersten'); await newMemo(second); await type(second, 'im zweiten');
    const rescued = await rescue(app, [second]);
    await Promise.all([second.waitForEvent('load'), second.click('#rescue_btn')]); await wait(2500);
    equal('project files', fs.readdirSync(path.dirname(db)).filter((f) => /[.]jellyqda$/.test(f)).join(), path.basename(rescued));
    equal('memos', read(rescued, "SELECT group_concat(text_) FROM (SELECT text_ FROM memos ORDER BY id)"), 'alt,im ersten,im zweiten');
    await second.close();
  }, 1],
  ['ST-72 a space before Ctrl+S or Enter stays', async ({ page, db }, equal) => {
    await openComment(page);
    for (const key of ['Control+s', 'Enter']) {
      await page.fill('#cb_comment', ''); await type(page, 'eins '); await page.keyboard.press(key); await wait(2500);
      await type(page, 'zwei'); await save(page); await wait(2500);
      equal(key, read(db, 'SELECT memo FROM codings WHERE id = 1'), 'eins zwei');
    }
  }, 1],
  ['F-28 comment and paraphrase saved with one click are one undo step', async ({ page, db }, equal) => {
    const row = () => read(db, "SELECT memo || '|' || paraphrase FROM codings WHERE id = 1");
    await openComment(page); await type(page, 'Kommentar'); await page.click('.cbmayring summary');
    await page.click('#cb_para'); await type(page, 'Paraphrase'); await page.click('[data-savecoding]'); await wait(1500);
    equal('saved', row(), 'Kommentar|Paraphrase');
    await page.click('#undo_btn'); await wait(1500);
    equal('undone', row(), '|');
    await page.click('#redo_btn'); await wait(1500);
    equal('done again', row(), 'Kommentar|Paraphrase');
  }, 1],
  ['F-29 the bar of a file field speaks German', async ({ page, db }, equal) => {
    const file = path.join(path.dirname(db), 'Zweites.txt'); fs.writeFileSync(file, 'Text');
    const bar = async () => {   // it names the file until the server has read it
      await page.waitForFunction(() => !['', 'Zweites.txt'].includes(document.querySelector('#import_files_progress .progress-bar').textContent), null, { timeout: 20000 });
      await wait(500);
      return page.$eval('#import_files_progress .progress-bar', (b) => b.textContent);
    };
    await page.setInputFiles('#import_files', file);
    equal('German', await bar(), 'Datei geladen');
    await page.goto(page.url().replace('lang=de', 'lang=en')); await page.waitForSelector('#import_files', { state: 'attached' }); await wait(1500);
    await page.setInputFiles('#import_files', file);
    equal('English', await bar(), 'Upload complete');
  }, 1],
  ['reload: reset layout and the other language: typed text and pseudonyms stay', async ({ page, db }, equal) => {
    const ways = [
      ['layout', async () => { await page.click('#layout_reset', { timeout: 1500 }).catch(() => page.evaluate(() => document.getElementById('layout_reset').click())); }, /ist gespeichert/],
      ['language, mouse', () => page.click('[data-setlang]'), /is saved/],
      ['language, keyboard', async () => { await page.focus('[data-setlang]'); await page.keyboard.press('Enter'); }, /ist gespeichert/]];
    await applyPseudonyms(page, 'Anna = [A]');
    for (const [i, [name, act, note]] of ways.entries()) {
      await openComment(page); await page.fill('#cb_comment', ''); await type(page, 'Kommentar ' + i);
      await newMemo(page); await type(page, 'Memo ' + i);
      await markPassage(page); await type(page, 'Leiste ' + i);
      await Promise.all([page.waitForEvent('load'), act()]); await wait(2500);
      equal(name + ', comment', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar ' + i);
      equal(name + ', new memo', read(db, NEWEST_MEMO), 'Memo ' + i);
      equal(name + ', message', note.test(await notes(page)) && (await notes(page)).includes('Leiste ' + i), true);
      equal(name + ', pseudonyms', await page.waitForSelector('.pseudo-on', { timeout: 15000 }).then(() => true, () => false), true);
    }
    equal('language', new URL(page.url()).search, '?lang=de');
  }, 1],
  ['EN-50 writing goes on after the red X has only shown a text', async ({ page, db }, equal) => {
    page.on('dialog', (d) => d.accept());
    await markPassage(page); await type(page, 'in der Leiste');
    await page.click('#doc mark, #doc .coded'); await page.waitForSelector('#cb_comment'); await page.click('#cb_comment');
    await newMemo(page); await type(page, 'Memo'); await page.click('#cb_comment'); await type(page, 'eins');
    // the memo field of the bar is gone with the click: the name of a new case is a loose text, too
    await page.evaluate(() => { jqCaseTexts.case_new = { owner: '', text: 'Fall Neu' }; });
    await page.evaluate(() => document.querySelector('[data-closeapp]').click());
    await page.click('#cb_comment'); await type(page, ' zwei', 60); await wait(2500);
    equal('shown', (await notes(page)).includes('Fall Neu'), true);
    equal('saved so far', read(db, 'SELECT memo FROM codings WHERE id = 1').startsWith('eins'), true);
    equal('field', await page.$eval('#cb_comment', (f) => f.value), 'eins zwei');
    await save(page); await wait(2500);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'eins zwei');
    equal('false alarm', /anderer Text/.test(await notes(page)), false);
    equal('memos', read(db, "SELECT group_concat(text_) FROM memos"), 'alt,Memo');
  }, 1],
  ['ST-77 two windows change the language at the same time', async ({ page, db }, equal) => {
    const second = await page.context().browser().newPage({ viewport: { width: 1600, height: 1000 } });
    await second.goto(page.url()); await second.waitForSelector('[data-newmemo="project"]'); await wait(1500);
    await applyPseudonyms(page, 'Anna = [A]');
    await newMemo(second); await type(second, 'im zweiten'); await markPassage(second); await type(second, 'Leiste zwei');
    const loads = [page, second].map((p) => p.waitForEvent('load'));
    await Promise.all([page, second].map((p) => p.evaluate(() => { document.querySelector('[data-setlang]').click(); })));
    await Promise.all(loads); await wait(3000);
    equal('list, first window', await page.$('.pseudo-on') !== null, true);
    equal('list, second window', await second.$('.pseudo-on') !== null, false);
    equal('message, first window', (await notes(page)).includes('Leiste zwei'), false);
    equal('message, second window', (await notes(second)).includes('Leiste zwei'), true);
    equal('memos', read(db, "SELECT group_concat(text_) FROM memos"), 'alt,im zweiten');
    equal('project', (await importName(page, db))(db), 'P: Ich bin [A].');
    equal('left in the browser', await page.evaluate(() => sessionStorage.length + JSON.stringify({ ...localStorage }).includes('Anna')), 0);
    await second.close();
  }, 1],
  ['ST-76 Ctrl+S in a new memo, typing on, other language', async ({ page, db }, equal) => {
    await newMemo(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 5);
    await page.click('[data-setlang]'); await wait(6000);
    equal('memos', read(db, "SELECT group_concat(text_) FROM memos"), 'alt,eins zwei');
  }, 60],
  ['ST-76 Ctrl+S in a new memo, typing on, red X', async ({ page, db }, equal) => {
    page.on('dialog', (d) => d.accept());
    await newMemo(page); await type(page, 'eins'); await save(page); await type(page, ' zwei', 5);
    await page.click('[data-closeapp]'); await untilClosed(page);
    equal('closed', await page.evaluate(() => Shiny.shinyapp.isConnected()), false);
    equal('memos', read(db, "SELECT group_concat(text_) FROM memos"), 'alt,eins zwei');
  }, 60],
  ['ST-78 a new memo saved with the button is not reported as not saved', async ({ page, db }, equal) => {
    await newMemo(page); await type(page, 'eins'); await page.click('[data-memonew="save"]');
    await Promise.all([page.waitForEvent('load'), page.click('[data-setlang]')]); await wait(2500);
    equal('message', /Not saved/.test(await notes(page)), false);
    equal('memos', read(db, "SELECT group_concat(text_) FROM memos"), 'alt,eins');
  }, 1],
  ['Mayring: the table shows the saved text again', async ({ page, db }, equal) => {
    await openMayring(page); await type(page, 'Paraphrase');
    await page.keyboard.press('Escape'); await wait(1500);
    equal('saved by Esc', read(db, 'SELECT paraphrase FROM codings WHERE id = 1'), 'Paraphrase');
    await openMayring(page); await wait(800);
    equal('shown', await page.$eval('textarea[data-mayfield="paraphrase"]', (f) => f.value), 'Paraphrase');
  }, 1],
  ['EN-47 the pseudonym dialog opens with the ticks of the active list', async ({ page, db }, equal) => {
    await page.click('#pseudo_btn'); await page.waitForSelector('#pseudo_text'); await wait(600);
    await page.fill('#pseudo_text', 'anna = [A]'); await page.check('#pseudo_case'); await wait(600);
    await page.click('#pseudo_ok'); await page.waitForSelector('.pseudo-on'); await wait(600);
    await applyPseudonyms(page, 'anna = [A]\nHamburg = [Stadt]');
    equal('project', (await importName(page, db))(db), 'P: Ich bin [A].');
  }, 1],
  ['EN-48 a double click on the other language saves a new memo once', async ({ page, db }, equal) => {
    await newMemo(page); await type(page, 'Memo');
    await page.dblclick('[data-setlang]', { delay: 20 }); await wait(4000);
    equal('memos', read(db, "SELECT count(*) FROM memos WHERE text_ = 'Memo'"), 1);
  }, 1],
  ['EN-49 a space at the end is no unsaved text after Ctrl+Z', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'eins '); await save(page); await wait(2500);
    await page.click('#undo_btn'); await wait(1500); await save(page); await wait(2500);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), '');
    equal('message', /Nicht gespeichert/.test(await notes(page)), false);
  }, 1],
  ['EN-50 the red X saves what is being typed', async ({ page, db }, equal) => {
    page.on('dialog', (d) => d.accept());
    await openComment(page); await type(page, 'Kommentar');
    await newMemo(page); await type(page, 'neues Memo');
    await markPassage(page); await type(page, 'in der Leiste');
    await page.click('[data-closeapp]'); await wait(2500);
    equal('shown', (await notes(page)).includes('in der Leiste'), true);
    equal('still open', await page.evaluate(() => Shiny.shinyapp.isConnected()), true);
    await page.click('[data-closeapp]').catch(() => null); await untilClosed(page);
    equal('closed', await page.evaluate(() => Shiny.shinyapp.isConnected()), false);
    equal('comment', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar');
    equal('memos', read(db, "SELECT group_concat(text_) FROM (SELECT text_ FROM memos ORDER BY id)"), 'alt,neues Memo');
  }, 1],
  ['EN-50 the red X quits at once if everything could be saved', async ({ page, db }, equal) => {
    page.on('dialog', (d) => d.accept());
    await openComment(page); await type(page, 'Kommentar');
    await page.click('[data-closeapp]'); await untilClosed(page);
    equal('closed', await page.evaluate(() => Shiny.shinyapp.isConnected()), false);
    equal('comment', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar');
  }, 1],
  ['EN-11 ST-48 writing goes on while the backup of Ctrl+S is still made', async ({ page, db }, equal) => {
    const goOn = async (what) => {
      const first = await page.$eval('#cb_comment', (f) => f.value);
      await save(page);
      await page.waitForFunction(() => !Object.keys(jqDrafts).length);   // the texts are saved, the backup is not
      await type(page, ' zwei', 2); await wait(4000);
      equal(what + ', field', await page.$eval('#cb_comment', (f) => f.value), first + ' zwei');
      await save(page); await wait(4000);
      equal(what + ', project', read(db, 'SELECT memo FROM codings WHERE id = 1'), first + ' zwei');
    };
    await openComment(page); await type(page, 'eins'); await goOn('comment');
    // a text the server offers in the field, not saved yet: the passage had the code
    await page.evaluate(() => Shiny.setInputValue('seg_click', 1, { priority: 'event' }));
    await page.waitForSelector('#memo_field'); await page.click('#memo_field'); await type(page, 'Angebot'); await wait(600);
    await page.click('#actionbar [data-codeid="1"]:visible'); await page.waitForSelector('#cb_comment[data-saved]');
    await page.click('#cb_comment'); await page.keyboard.press('End'); await goOn('offered text');
  }, 60],
  ['EN-11 EN-35 Ctrl+S does not replace a newer text with an old draft', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'alter Entwurf');
    const second = await page.context().browser().newPage({ viewport: { width: 1600, height: 1000 } });
    await second.goto(page.url()); await second.waitForSelector('[data-newmemo="project"]'); await wait(1500);
    await openComment(second); await type(second, 'neuer Text'); await second.keyboard.press('Enter'); await wait(1500);
    await second.close();
    await save(page); await wait(2500);
    equal('project', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'neuer Text');
    equal('draft shown', (await notes(page)).includes('alter Entwurf'), true);
  }, 1],
  ['EN-11 F-26 a field of the cases dialog is emptied only when its button has worked', async ({ page, db }, equal) => {
    await page.click('#cases_btn'); await page.waitForSelector('#case_new'); await wait(600);
    const field = () => page.$eval('#case_new', (f) => f.value);
    await page.click('#case_new'); await type(page, 'Person A'); await wait(500); await page.click('#case_add_btn'); await wait(1500);
    await page.waitForFunction(() => !document.querySelector('#case_new').value, null, { timeout: 20000 }).catch(() => {});   // EN-71
    equal('project', read(db, 'SELECT group_concat(name) FROM cases'), 'Person A');
    equal('emptied', await field(), '');
    await page.click('#case_new'); await type(page, 'Person A'); await wait(500); await page.click('#case_add_btn'); await wait(1500);
    equal('the name exists: stays', await field(), 'Person A');
    equal('cases', read(db, 'SELECT count(*) FROM cases'), 1);
  }, 1],
  ['OT-12 a summary is written without a mouse', async ({ page, db }, equal) => {
    await importName(page, db);   // a second document: a second cell in the row
    await page.evaluate(() => jqSetPanel('panel-summary', false)); await page.waitForSelector('#sum_matrix .sumcell'); await wait(800);
    const inCell = () => page.evaluate(() => document.activeElement.classList.contains('sumcell'));
    await page.focus('#panel-summary .panelhead [tabindex], #panel-summary .panelhead button');
    let tabs = 0;
    while (tabs < 20 && !(await inCell())) { await page.keyboard.press('Tab'); tabs++; }
    equal('Tab reaches a cell', await inCell(), true);
    await page.keyboard.press('ArrowRight');
    equal('arrow key: the second document', await page.evaluate(() => document.activeElement.dataset.sumsrc), '2');
    await page.keyboard.press('Enter'); await page.waitForSelector('#sum_text'); await wait(600);
    for (tabs = 0; tabs < 20 && (await page.evaluate(() => document.activeElement.id)) !== 'sum_text'; tabs++) await page.keyboard.press('Tab');
    await type(page, 'ohne Maus'); await save(page);
    await untilProject(db, 'SELECT count(*) FROM summaries', (n) => n > 0);
    equal('project', read(db, "SELECT source_id || ' ' || text_ FROM summaries"), '2 ohne Maus');
  }, 1],
  ['EN-74 Tab reaches the code matrix after the subcodes with the last cell were folded', async ({ page, db }, equal) => {
    await page.evaluate(() => jqSetPanel('panel-matrix', false));
    await page.$eval('[data-addsub]', (button) => button.click()); await wait(600); await type(page, 'Unter'); await page.keyboard.press('Enter');
    await untilProject(db, 'SELECT count(*) FROM codes', (n) => n > 1);
    const subcode = '#matrix_panel tr[data-anc="1"]';
    await page.waitForSelector(subcode + ' .mxcell'); await wait(800);
    await page.focus(subcode + ' .mxcell'); await page.focus('.ctree .codelabel'); await page.keyboard.press('ArrowLeft'); await wait(500);
    equal('folded', await page.$eval(subcode, (row) => row.hidden), true);
    equal('cells for Tab', await page.$$eval('#matrix_panel tr:not([hidden]) td[tabindex="0"]', (cells) => cells.length), 1);
  }, 1],
  ['A-22 one case per speaker holds all paragraphs of a turn and says what is in no case', async ({ page, db }, equal) => {
    const file = path.join(path.dirname(db), 'Gruppe.txt');
    fs.writeFileSync(file, 'B1: Eins.\n\nZwei.\n\nHerr Schmidt: Drei.\n\nB2: Vier.\n');
    await page.setInputFiles('#import_files', file); await wait(1500); await page.click('#import_btn'); await wait(2500);
    await page.evaluate(() => Shiny.setInputValue('open_source', 2, { priority: 'event' })); await wait(1000);
    await page.click('#cases_btn'); await page.waitForSelector('#case_speakers_btn'); await wait(600);
    await page.focus('#case_speakers_btn'); await page.keyboard.press('Enter');
    await untilProject(db, 'SELECT count(*) FROM cases', (n) => n > 0); await wait(1000);
    const passages = "SELECT group_concat(name || ' ' || n) FROM (SELECT c.name, count(*) AS n FROM cases c JOIN case_members m ON m.case_id = c.id GROUP BY c.id ORDER BY c.name)";
    equal('project', read(db, passages), 'Gruppe - B1 2,Gruppe - B2 1');
    equal('message', (await notes(page)).includes('Herr Schmidt'), true);
    // the message stays: in a narrow window the view bar can be used all the same
    await page.click('.modal-footer button'); await page.setViewportSize({ width: 600, height: 900 }); await wait(1000);
    for (const view of ['panel-codes', 'panel-docs']) {
      await page.click(`.viewbar [data-view="${view}"]`, { timeout: 5000 }); await wait(1000);
      equal('view bar: ' + view, await page.getAttribute(`.viewbar [data-view="${view}"]`, 'aria-current'), 'true');
    }
    await page.click('.shiny-notification-warning .shiny-notification-close'); await wait(500);
    equal('message closed', (await notes(page)).includes('Herr Schmidt'), false);
  }, 1],
  ['EN-73 EN-77 one case per speaker gives nobody the words of somebody else, and undo works', async ({ page, db }, equal) => {
    const file = path.join(path.dirname(db), 'Gruppe.txt');
    fs.writeFileSync(file, 'B1: Eins.\n\nInterviewer*in: Frage?\n\n[B3]: Drei.\n\nB2:\nZwei.\n\nB1: Vier.\nFrau Berg: F\u00fcnf.\n');
    await page.setInputFiles('#import_files', file); await wait(1500); await page.click('#import_btn'); await wait(2500);
    await page.evaluate(() => Shiny.setInputValue('open_source', 2, { priority: 'event' })); await wait(1000);
    await page.click('#cases_btn'); await page.waitForSelector('#case_speakers_btn'); await wait(600);
    await page.click('#case_speakers_btn');
    await untilProject(db, 'SELECT count(*) FROM cases', (n) => n > 0); await wait(1000);
    const starts = "SELECT group_concat(name || ' ' || start) FROM (SELECT c.name, m.start FROM cases c JOIN case_members m ON m.case_id = c.id ORDER BY m.start)";
    equal('project', read(db, starts), 'Gruppe - B1 1,Gruppe - B2 49,Gruppe - B1 60');
    const said = await notes(page);
    for (const part of ['Interviewer*in', '[B3]', 'Seg 5 (B1, Frau Berg)']) equal('message: ' + part, said.includes(part), true);
    await page.click('.modal-footer button'); await wait(800);
    await page.keyboard.press('Control+z'); await untilProject(db, 'SELECT count(*) FROM cases', (n) => n === 0);
    equal('cases after undo', read(db, 'SELECT count(*) FROM cases'), 0);
  }, 1],
  ['EN-11 narrow window: the panel with the result comes into view', async ({ page }, equal) => {
    const layout = () => page.$$eval('.panel', (panels) => panels.map((p) => [p.id, ...['x', 'y', 'width', 'height'].map((k) => Math.round(p.getBoundingClientRect()[k]))].join()).join(' '));
    const look = async (what, selector) => { await wait(1500); equal(what, await inView(page, selector), true); };
    await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' })); await wait(1000);
    await page.evaluate(() => jqSetPanel('panel-segs', false)); await wait(800);   // open already: must come into view all the same
    const wide = await layout();
    await page.setViewportSize({ width: 600, height: 900 });
    await page.click('.viewbar [data-view="panel-docs"]'); await look('bar: documents', '#panel-docs');
    equal('bar: text covered', await inView(page, '#panel-browser'), false);
    await page.click('#panel-docs .panelhead .hlabel'); await wait(500);
    equal('a click on the header folds nothing', await page.$eval('#panel-docs', (p) => p.classList.contains('collapsed')), false);
    await page.click('#panel-docs [data-src="1"]'); await look('document: its text', '#panel-browser');
    await page.focus('.viewbar [data-view="panel-codes"]'); await page.keyboard.press('Enter'); await look('keyboard: codes', '#panel-codes');
    await page.click('[data-selcode="1"]'); await look('code: its codings', '#panel-segs');
    await page.click('#panel-segs [data-goto]'); await look('coding: the text', '#panel-browser');
    equal('menu closed', await page.getAttribute('.topmenu', 'aria-expanded'), 'false');
    await page.click('.topmenu'); await look('menu: save', '#save_btn');
    await page.keyboard.press('Escape'); await wait(400);
    equal('menu closed by Esc', await page.getAttribute('.topmenu', 'aria-expanded'), 'false');
    await page.setViewportSize({ width: 900, height: 900 }); await look('middle: text', '#panel-browser');
    await page.click('.viewbar [data-view="panel-memos"]'); await look('middle: memos', '#panel-memos');
    equal('middle: text beside it', await inView(page, '#panel-browser'), true);
    await page.setViewportSize({ width: 1600, height: 1000 }); await wait(800);
    equal('wide again: all panels', await inView(page, '#panel-docs') && await inView(page, '#panel-codes') && await inView(page, '#panel-memos'), true);
    equal('wide again: layout untouched', await layout(), wide);
  }, 1],
  ['EN-11 ST-13 dragging marked text and dragging a panel', async ({ page }, equal) => {
    await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' })); await wait(1000);
    // the browser starts a drag of marked text at the text itself, not at an element
    const target = await page.evaluate(() => new Promise((done) => {
      document.addEventListener('dragstart', (e) => { window.jqDragged = e.target.nodeType; }, true);
      const text = document.createTreeWalker(document.querySelector('#doc .segtext'), NodeFilter.SHOW_TEXT).nextNode();
      const range = document.createRange(); range.selectNodeContents(text); getSelection().removeAllRanges(); getSelection().addRange(range);
      const box = range.getClientRects()[0]; done({ x: box.left + 15, y: box.top + box.height / 2 });
    }));
    await page.mouse.move(target.x, target.y); await page.mouse.down();
    await page.mouse.move(target.x + 60, target.y + 40, { steps: 5 }); await page.mouse.up(); await wait(500);
    equal('dragged a text', await page.evaluate(() => window.jqDragged), 3);   // a JavaScript error counts as well
    const pane = () => page.$eval('#panel-memos', (p) => p.closest('.pane').className.match(/left|center|right/)[0]);
    const before = await pane();
    await page.dragAndDrop('#panel-memos .panelhead .hlabel', before === 'left' ? '.pane.right' : '.pane.left'); await wait(800);
    equal('panel moved', await pane(), before === 'left' ? 'right' : 'left');
  }, 1],
  ['EN-11 the report opens in its own tab; the dialog says if nothing moves', async ({ page, freeze }, equal) => {
    await page.click('#report_btn'); await page.waitForSelector('#report_make'); await wait(600);
    await page.evaluate(() => { window.jqReportStallMs = 500; });
    const stalled = () => page.isVisible('#jq-report-stall');
    equal('no hint at first', await stalled(), false);
    freeze(true);
    let tab;
    try {
      [tab] = await Promise.all([page.waitForEvent('popup'), page.click('#report_make')]);
      equal('empty tab at once', await tab.title(), 'Bericht wird erstellt');
      await wait(2500); equal('hint', await stalled(), true);
      await page.evaluate(() => { window.jqReportStallMs = 60000; });
      await page.click('[data-reportwait]'); await wait(1500); equal('keep waiting', await stalled(), false);
    } finally { freeze(false); }
    await tab.waitForFunction(() => /Eine erfundene Antwort/.test(document.body.innerText), null, { timeout: 30000 }).catch(() => {});
    equal('report', /Eine erfundene Antwort/.test(await tab.evaluate(() => document.body.innerText)), true);
    await wait(2500); equal('dialog closed', await page.$('#report_make') === null, true);
    // "back" throws the result away
    await page.click('#report_btn'); await page.waitForSelector('#report_make'); await wait(600);
    await page.evaluate(() => { window.jqReportStallMs = 500; });
    freeze(true);
    try {
      [tab] = await Promise.all([page.waitForEvent('popup'), page.click('#report_make')]);
      await wait(2500); await page.click('[data-reportback]'); await wait(500);
    } finally { freeze(false); }
    equal('back: tab closed', tab.isClosed(), true);
    await wait(3000); equal('back: no other tab', page.context().pages().filter((p) => p !== page && !/^http/.test(p.url())).length, 0);
  }, 1],
  ['EN-11 a passage after an emoji is coded where it was marked', async ({ page, db }, equal) => {
    const file = path.join(path.dirname(db), 'Emoji.txt');
    fs.writeFileSync(file, 'Vorher \u{1F600}\u{1F44D} dann Zielwort und mehr.\n');
    await page.setInputFiles('#import_files', file); await wait(1500); await page.click('#import_btn'); await wait(2500);
    await page.evaluate(() => Shiny.setInputValue('open_source', 2, { priority: 'event' })); await wait(1200);
    const word = await page.evaluate(() => {
      const walk = document.createTreeWalker(document.getElementById('doc'), NodeFilter.SHOW_TEXT); let node;
      while ((node = walk.nextNode())) {
        const at = node.nodeValue.indexOf('Zielwort'); if (at < 0) continue;
        const range = document.createRange(); range.setStart(node, at); range.setEnd(node, at + 8);
        const box = range.getBoundingClientRect(); return { x: box.left + box.width / 2, y: box.top + box.height / 2 };
      }
    });
    await page.mouse.dblclick(word.x, word.y); await page.waitForSelector('#memo_field'); await wait(500);
    await page.click('#memo_field'); await type(page, 'Memo'); await page.keyboard.press('Control+m'); await wait(1500);
    equal('passage', read(db, 'SELECT substr(s.frozen_text, m.start, m."end" - m.start + 1) FROM memos m JOIN sources s ON s.id = m.source_id ORDER BY m.id DESC'), 'Zielwort');
  }, 1],
  ['EN-64 EN-65 a jump into another, long document with emoji shows the place', async ({ page, db }, equal) => {
    const lines = (n) => Array.from({ length: n }, () => '\u{1F600}'.repeat(40) + ' Text').join('\n\n');
    const text = lines(500) + '\n\nZielwort\n\n' + lines(500), file = path.join(path.dirname(db), 'Emoji.txt');
    fs.writeFileSync(file, text + '\n');
    await page.setInputFiles('#import_files', file); await wait(1500); await page.click('#import_btn'); await wait(2500);
    const pos = Array.from(text.slice(0, text.indexOf('Zielwort'))).length + 1;   // characters as R counts them
    // as a click on a line of "words in context"; the server needs longer than the browser once waited
    await page.evaluate((p) => Shiny.setInputValue('kwic_goto', { src: 2, pos: p }, { priority: 'event' }), pos); await wait(5000);
    equal('in view', await page.evaluate(() => {
      const walk = document.createTreeWalker(document.getElementById('doc'), NodeFilter.SHOW_TEXT); let node;
      while ((node = walk.nextNode())) {
        const at = node.nodeValue.indexOf('Zielwort'); if (at < 0) continue;
        const range = document.createRange(); range.setStart(node, at); range.setEnd(node, at + 8);
        const box = range.getBoundingClientRect(), top = document.elementFromPoint(box.left + 5, box.top + box.height / 2);
        return !!top && !!top.closest('#doc');
      }
      return null;
    }), true);
  }, 1],
  ['EN-65 a click on a coding or on a memo opens the other document at the place', async ({ page, db }, equal) => {
    // two long documents, the places far apart: a jump that fails is not in view by chance
    const lines = (word) => Array.from({ length: 400 }, (_, i) => `${word} ${i} ` + 'Text '.repeat(30)).join('\n\n');
    for (const name of ['Zwei', 'Drei']) {
      const file = path.join(path.dirname(db), name + '.txt'); fs.writeFileSync(file, lines(name) + '\n');
      await page.setInputFiles('#import_files', file); await wait(1500); await page.click('#import_btn'); await wait(2500);
    }
    const open = async (id) => { await page.evaluate((src) => Shiny.setInputValue('open_source', src, { priority: 'event' }), id); await wait(2000); };
    const segment = async (nr) => { await page.evaluate((n) => Shiny.setInputValue('seg_click', n, { priority: 'event' }), nr); await page.waitForSelector('#memo_field'); await wait(500); };
    await open(2); await segment(301); await page.click('.actionbar .pk-roots .codebtn'); await wait(1500);
    await open(3); await segment(201);
    await page.click('#memo_field'); await type(page, 'Stelle'); await page.keyboard.press('Control+m'); await wait(1500);
    const coding = read(db, 'SELECT max(id) FROM codings'), memo = read(db, 'SELECT max(id) FROM memos');
    // is the mark itself what one sees in the middle of its first line?
    const seen = (selector) => page.evaluate((s) => {
      const mark = document.querySelector('#doc ' + s); if (!mark) return null;
      const box = mark.getClientRects()[0], top = document.elementFromPoint(box.left + 5, box.top + box.height / 2);
      return !!top && mark.contains(top);
    }, selector);
    await page.evaluate(() => jqSetPanel('panel-segs', false)); await wait(800);
    for (const round of [1, 2]) {
      await open(1); await page.click(`#panel-segs [data-goto="${coding}"] .snippet`); await wait(3500);
      equal(`coding, round ${round}`, await seen(`mark[data-cid="${coding}"]`), true);
      await open(1); await page.click(`[data-memojump="memo_${memo}"]`); await wait(3500);
      equal(`memo, round ${round}`, await seen(`mark[data-mid="${memo}"]`), true);
    }
  }, 1],
  ['F-30 two codings at one place: list and window call the text on a coding a comment', async ({ page, db }, equal) => {
    await openComment(page); await type(page, 'Hinweis'); await page.keyboard.press('Enter'); await wait(1500);
    await page.evaluate(() => Shiny.setInputValue('seg_click', 1, { priority: 'event' })); await page.waitForSelector('#code_search'); await wait(500);
    await page.click('#code_search'); await type(page, 'B'); await page.keyboard.press('Enter'); await wait(2000);
    equal('codings at the place', read(db, 'SELECT count(*) FROM codings WHERE source_id = 1'), 2);
    for (const [lang, comment] of [['de', 'Kommentar: Hinweis'], ['en', 'Comment: Hinweis']]) {
      await page.goto(page.url().replace(/lang=\w+/, 'lang=' + lang)); await page.waitForSelector('#panel-segs', { timeout: 30000 }); await wait(1500);
      await page.evaluate(() => jqSetPanel('panel-segs', false)); await page.waitForSelector('#panel-segs .memo'); await wait(500);
      equal(`${lang}: list`, await page.$eval('#panel-segs .memo', (e) => e.innerText), comment);
      await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' })); await wait(1500);
      await page.hover('#doc mark.ovl'); await wait(800);
      equal(`${lang}: window`, await page.$eval('#jq-popover .jqp-memo', (e) => e.innerText), comment);
    }
  }, 1],
  ['OF-15 a code dropped beside the code tree is not moved by dragging something else later', async ({ page, db }, equal) => {
    await page.evaluate(() => Shiny.setInputValue('add_code', { label: 'B', parent: null }, { priority: 'event' }));
    await page.waitForSelector('.coderow[data-codeid="2"]');
    await page.evaluate(() => Shiny.setInputValue('open_source', 1, { priority: 'event' })); await wait(1000);
    const parents = () => read(db, 'SELECT count(parent_id) FROM codes');
    await page.dragAndDrop('.coderow[data-codeid="2"]', '#doc .segtext'); await wait(500);
    equal('dropped beside the tree', parents(), 0);
    await page.dragAndDrop('#panel-memos .panelhead .hlabel', '.coderow[data-codeid="1"]'); await wait(1200);
    equal('a panel dropped on a code', parents(), 0);
    // moving a code still works
    await page.dragAndDrop('.coderow[data-codeid="2"]', '.coderow[data-codeid="1"]'); await wait(1200);
    equal('a code dropped on a code', parents(), 1);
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
  const left = CHECKS.filter(([name]) => !ONLY.length || ONLY.some((o) => name.split(/[ :]+/).includes(o)));
  await Promise.all(Array.from({ length: JOBS }, async (_, i) => {
    while (left.length) await check(browser, PORT + i, left.shift());
  }));
  await browser.close();
})();
