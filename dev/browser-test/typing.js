// jellyqda :: dev/browser-test/typing.js -- does typed text survive in the app?
//
// Types in a real browser (Playwright, Chromium), saves, goes on typing and then
// reads the project file. testthat has no browser, and several bugs that lost
// text happened between browser and server only (F-20, ST-53 to ST-72).
//
// Usage, from the root of the source folder (needs R with the package's
// dependencies, python3, Node.js and Playwright with Chromium):
//   node dev/browser-test/typing.js                all checks
//   node dev/browser-test/typing.js ST-60 ST-65    only these (a word of their name)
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
    const rescued = await rescue(app);
    await second.waitForSelector('#rescue_btn');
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
    await page.click('[data-closeapp]'); await wait(8000);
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
    await page.click('[data-closeapp]').catch(() => null); await wait(5000);
    equal('closed', await page.evaluate(() => Shiny.shinyapp.isConnected()), false);
    equal('comment', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar');
    equal('memos', read(db, "SELECT group_concat(text_) FROM (SELECT text_ FROM memos ORDER BY id)"), 'alt,neues Memo');
  }, 1],
  ['EN-50 the red X quits at once if everything could be saved', async ({ page, db }, equal) => {
    page.on('dialog', (d) => d.accept());
    await openComment(page); await type(page, 'Kommentar');
    await page.click('[data-closeapp]'); await wait(5000);
    equal('closed', await page.evaluate(() => Shiny.shinyapp.isConnected()), false);
    equal('comment', read(db, 'SELECT memo FROM codings WHERE id = 1'), 'Kommentar');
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
