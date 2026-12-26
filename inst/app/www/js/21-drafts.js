/* jellyqda app -- browser logic, part 21 of 21: keep typed text when a panel is drawn again
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   21. Drafts: the server draws these panels again after every action (also
   after Ctrl+S). Text that was typed but not saved yet is put back (F-20).
   A draft ends when its text is saved or its form is cancelled. Save (the
   button or Ctrl+S) saves all drafts: -> input$typed_texts, and the server
   answers with jellyqdaDraftsSaved.
   -------------------------------------------------------------------------- */

var jqDrafts = {};
var jqDraftPanels = '#sum_detail, #memos_list, #clicked_bar';

// the field together with what it belongs to (grid cell, coding)
function jqDraftKey(field) {
  var owner = $(field).closest('[data-cbid], [data-sumkey]');
  return field.id + '|' + (owner.attr('data-cbid') || owner.attr('data-sumkey') || '');
}
// the text in the project. data-saved: the server offers another text in the
// field that is not saved yet (comment for a passage that already had the code)
function jqSavedText(field) {
  return field.hasAttribute('data-saved') ? field.getAttribute('data-saved') : field.defaultValue;
}
$(document).on('input', jqDraftPanels, function(e) {
  var f = e.target;
  if (!f.id || f.defaultValue === undefined) return;
  var key = jqDraftKey(f), before = jqDrafts[key];
  jqDrafts[key] = {base: jqSavedText(f), text: f.value, sent: before && before.sent};
});
// The button of a field (or Enter) sends the text and the field stays: what is
// typed before it is drawn again goes on from the text just sent (ST-56).
function jqMarkSent(panel) {
  $(panel).find('input[type=text], textarea').each(function() {
    var draft = jqDrafts[jqDraftKey(this)];
    if (draft) draft.sent = (draft.sent || []).concat(this.value);   // several can be on their way (ST-64)
  });
}
$(document).on('click', '#sum_save_btn', function() { jqMarkSent('#sum_detail'); });
// Saving or cancelling a memo closes its form. Forget the drafts of this form
// only: a summary that is being written elsewhere must stay. Without this, a
// saved memo came back as a draft after Ctrl+Z.
$(document).on('click', '[data-canceledit], [data-savememo]', function() {
  $(this).closest('.memocard').find('input, textarea').each(function() { delete jqDrafts[jqDraftKey(this)]; });
});

function jqRestoreDrafts(panel) {
  $(panel).find('input[type=text], textarea').each(function() {
    var key = jqDraftKey(this), draft = jqDrafts[key];
    if (!draft && this.hasAttribute('data-saved')) {
      jqDrafts[key] = {base: jqSavedText(this), text: this.value};
      return;
    }
    if (!draft) return;
    // the saved text is another one now (saved, Ctrl+Z): the draft is done
    if (draft.base !== jqSavedText(this)) {
      var saved = jqSavedText(this), sent = draft.sent || [];
      var at = sent.map(function(text) { return text.trim(); }).indexOf(saved.trim());
      // only a space at the end is left: it stays while the cursor is in the field,
      // or two words grow together when the writing goes on after Enter (ST-72)
      var space = draft.text !== saved && jqTypingIn && jqTypingIn.id === this.id;
      if (at < 0 || (draft.text.trim() === saved.trim() && !space)) { delete jqDrafts[key]; return; }
      draft.base = saved; draft.sent = sent.slice(at + 1);
      draft.onlySpace = draft.text.trim() === saved.trim();
    }
    if (this.value !== draft.text) $(this).val(draft.text).trigger('change');
  });
}
// The cursor goes back into the field that was drawn again, so that writing can
// go on after Ctrl+S. Not if the field was left on purpose before.
var jqTypingIn = null;
$(document).on('focusin', function(e) { jqTypingIn = $(e.target).closest(jqDraftPanels + ', #memo_field, #cases_body').length ? e.target : null; });
$(document).on('focusout', function(e) {
  var left = e.target;
  setTimeout(function() {
    if (jqTypingIn === left && left.isConnected && document.activeElement !== left) jqTypingIn = null;
  }, 0);
});
function jqRestoreCursor(panel) {
  var old = jqTypingIn, active = document.activeElement;
  if (!old || !old.id || old.isConnected || (active && active !== document.body)) return;
  var field = document.getElementById(old.id);
  if (!field || !panel.contains(field) || field.selectionStart === undefined) return;
  var start = old.selectionStart, end = old.selectionEnd;
  field.focus({preventScroll: true});
  field.setSelectionRange(start, end);
}
// A new memo saved with Ctrl+S goes on as this memo being edited. What was typed
// in its form until then is a draft of it (ST-53).
// {text, title: the fields, sent: {text, title}, saved: message of the server,
//  again: 'save' (Ctrl+S) or 'close' (the button) was used once more meanwhile}
var jqNewMemo = null;
Shiny.addCustomMessageHandler('jellyqdaNewMemoSaved', function(msg) {
  jqNewMemoTexts = {};
  if (jqNewMemo) jqNewMemo.saved = msg;
});
function jqTakeOverNewMemo() {
  if (!jqNewMemo || !jqNewMemo.saved || !document.getElementById('memo_edit_' + jqNewMemo.saved.key)) return;
  var memo = jqNewMemo; jqNewMemo = null;
  ['text', 'title'].forEach(function(part) {
    var field = memo[part], id = (part === 'text' ? 'memo_edit_' : 'memo_title_') + memo.saved.key;
    if (!field) return;
    if (field.value !== memo.sent[part]) jqDrafts[id + '|'] = {base: memo.saved[part], text: field.value};
    // the cursor moves on with the text
    if (memo.active === field) { field.id = id; jqTypingIn = field; $(field).closest('.memocard').remove(); }
  });
  // saved again meanwhile: save what was typed since then, too (ST-60)
  if (memo.again) setTimeout(function() {
    $(memo.again === 'save' ? '#save_btn' : '[data-savememo="' + memo.saved.key + '"]').first().each(function() { this.click(); });
  }, 0);
}
// The form of a new memo is drawn again when another kind is chosen ("+ Code"):
// the typed text moves on into it. It ends when it is saved or cancelled (ST-63).
var jqNewMemoTexts = {};
$(document).on('input', '#memo_new_text, #memo_new_title', function() { jqNewMemoTexts[this.id] = this.value; });
$(function() {
  var form = document.getElementById('memo_new_form');
  if (!form) return;
  new MutationObserver(function() {
    if (!document.getElementById('memo_new_text')) { jqNewMemoTexts = {}; return; }
    Object.keys(jqNewMemoTexts).forEach(function(id) {
      var field = document.getElementById(id);
      if (field && field.value !== jqNewMemoTexts[id]) $(field).val(jqNewMemoTexts[id]).trigger('change');
    });
  }).observe(form, {childList: true, subtree: true});
});
$(function() {
  $(jqDraftPanels).each(function() {
    var panel = this;
    new MutationObserver(function() { jqTakeOverNewMemo(); jqRestoreDrafts(panel); jqRestoreCursor(panel); }).observe(panel, {childList: true, subtree: true});
  });
});

// The memo field of the coding bar belongs to the marked passage, not to a memo
// or coding yet: Save does not save it, but it must stay when the bar is drawn
// again (ST-49). It ends when the bar closes or another passage is marked.
var jqBarMemo = null;
function jqBarPassage() { return $('#actionbar .selinfo').text(); }
$(document).on('input', '#memo_field', function() { jqBarMemo = {passage: jqBarPassage(), text: this.value}; });
$(document).on('click', '#memo_only_btn', function() { jqBarMemo = null; });
$(function() {
  var bar = document.getElementById('actionbar');
  if (!bar) return;
  new MutationObserver(function() {
    var field = document.getElementById('memo_field');
    if (!field || !jqBarMemo || jqBarMemo.passage !== jqBarPassage()) { jqBarMemo = null; return; }
    if (field.value !== jqBarMemo.text) $(field).val(jqBarMemo.text).trigger('change');
    jqRestoreCursor(bar);
  }).observe(bar, {childList: true, subtree: true});
});

// The text fields of the cases dialog have buttons of their own: Save does not
// save them, but they stay when the dialog is drawn again (F-26). The name of a
// new case belongs to no case, the other fields to the chosen one. A text ends
// when its button has worked (-> jellyqdaCaseSaved) or the dialog is opened anew.
var jqCaseTexts = {};
function jqCaseOwner(field) { return field.id === 'case_new' ? '' : String($('#case_sel').val()); }
$(document).on('input', '#cases_body input[type=text]', function() {
  jqCaseTexts[this.id] = {owner: jqCaseOwner(this), text: this.value};
});
$(document).on('click', '#cases_btn', function() { jqCaseTexts = {}; });
Shiny.addCustomMessageHandler('jellyqdaCaseSaved', function(ids) {
  [].concat(ids).forEach(function(id) { delete jqCaseTexts[id]; });
});
$(document).on('shiny:bound', function(e) {
  if (e.target.id !== 'cases_body') return;
  var body = e.target;
  new MutationObserver(function() {
    $(body).find('input[type=text]').each(function() {
      var typed = jqCaseTexts[this.id];
      if (!typed) return;
      if (typed.owner !== jqCaseOwner(this)) delete jqCaseTexts[this.id];
      else if (this.value !== typed.text) $(this).val(typed.text).trigger('change');
    });
    jqRestoreCursor(body);
  }).observe(body, {childList: true, subtree: true});
});

// The message that the project file is gone takes the place of an open dialog.
// What was typed in the coding guideline or the Mayring table is kept here for
// jqSendTypedTexts() below. It ends when the dialog is closed.
var jqGuideTexts = null;   // {id, def, anchor, rule}
var jqMayringTexts = {};   // key -> a draft as .save_typed_texts() takes it
$(document).on('input', '#guide_def, #guide_anchor, #guide_rule', function() {
  jqGuideTexts = {id: parseInt($('[data-guidesave]').attr('data-guidesave'), 10),
                  def: $('#guide_def').val(), anchor: $('#guide_anchor').val(), rule: $('#guide_rule').val()};
});
$(document).on('input change', 'textarea[data-mayid]', function(e) {
  var id = this.getAttribute('data-mayid');
  var field = this.getAttribute('data-mayfield') === 'paraphrase' ? 'cb_para' : 'cb_gen';
  var key = field + '|' + id, before = jqMayringTexts[key];
  var sent = before ? before.sent : [];
  jqMayringTexts[key] = {key: key, field: field, owner: id, text: this.value, base: this.defaultValue,
                         sent: e.type === 'change' ? sent.concat(this.value) : sent};
});
$(document).on('hidden.bs.modal', '#shiny-modal', function() {
  jqGuideTexts = null; jqMayringTexts = {}; jqCaseTexts = {};
});

// drafts that differ from the project, as .save_typed_texts() takes them
function jqUnsavedDrafts() {
  return Object.keys(jqDrafts).filter(function(key) {
    // a space left at the end is no unsaved text: after Ctrl+Z it was reported as
    // a draft that could not be saved (EN-49)
    return jqDrafts[key].text !== jqDrafts[key].base && !jqDrafts[key].onlySpace;
  }).map(function(key) {
    var cut = key.indexOf('|');
    return {key: key, field: key.slice(0, cut), owner: key.slice(cut + 1),
            text: jqDrafts[key].text, base: jqDrafts[key].base,
            sent: jqDrafts[key].sent || []};   // the button or Enter has just sent these (EN-43)
  });
}

// "Rescue project", "Reset layout" and the other language (section 17) load the page
// again: everything typed goes to the server first and is saved (ST-65,
// .keep_for_reload() in R/app_server_project.R). The red X (section 8), too (EN-50).
function jqSendTypedTexts() {
  function text(id) { var field = document.getElementById(id); return field ? field.value : ''; }
  // these belong to nothing in the project yet: they are shown after the rescue
  var loose = Object.keys(jqCaseTexts).map(function(id) { return jqCaseTexts[id].text; });
  Shiny.setInputValue('rescue_texts', {
    items: jqUnsavedDrafts(), guide: jqGuideTexts,
    mayring: Object.keys(jqMayringTexts).map(function(key) { return jqMayringTexts[key]; }),
    memo: {text: text('memo_new_text'), title: text('memo_new_title')},
    loose: [text('memo_field')].concat(loose), ticket: jqTicket()
  }, {priority: 'event'});
  // the red X can leave the app open: what is typed after this goes on from the
  // text just sent (EN-50, as after Enter: ST-56)
  $(jqDraftPanels).each(function() { jqMarkSent(this); });
}
// The page is loaded again: the server keeps the message and the list of pseudonyms
// for the next page of this window. The page only takes a random ticket along to ask
// for them, no text and no name. Two windows have two tickets (ST-77).
// Out: the ticket of this page, '' if the browser keeps nothing.
var jqOwnTicket = '';
function jqTicket() {
  try {
    if (!jqOwnTicket) jqOwnTicket = Array.from(crypto.getRandomValues(new Uint32Array(4))).join('-');
    sessionStorage.setItem('jellyqda_ticket', jqOwnTicket);
    return jqOwnTicket;
  } catch (e) { return ''; }
}
// The next page hands it over with its first message to the server, once.
$(function() {
  try { document.getElementById('page_ticket').value = sessionStorage.getItem('jellyqda_ticket') || ''; } catch (e) {}
});
$(document).on('shiny:sessioninitialized', function() {
  try { if (!jqOwnTicket) sessionStorage.removeItem('jellyqda_ticket'); } catch (e) {}
});
// Capture phase: before Shiny sends the click.
document.addEventListener('click', function(e) {
  if (e.target.closest && e.target.closest('#rescue_btn, #layout_reset')) jqSendTypedTexts();
}, true);

// Save. Capture phase: this runs before Shiny sends the click on the button,
// so the texts are saved first and the backup holds them.
document.addEventListener('click', function(e) {
  if (!e.target.closest || !e.target.closest('#save_btn')) return;
  // forms with a button of their own: a new memo, the coding guideline
  function filled(ids, changed) {
    return ids.some(function(id) {
      var f = document.getElementById(id);
      return f && (changed ? f.value !== f.defaultValue : f.value.trim() !== '');
    });
  }
  // keep: writing goes on after Ctrl+S (ST-53)
  if (filled(['memo_new_text', 'memo_new_title'], false)) $('[data-memonew="save"]').trigger('click', [{keep: true}]);
  if (filled(['guide_def', 'guide_anchor', 'guide_rule'], true)) $('[data-guidesave]').trigger('click', [{keep: true}]);
  // memo field of the coding bar: Shiny sends typed text with a delay, the server
  // needs it now to put it back when it draws the bar again
  var memoField = document.getElementById('memo_field');
  if (memoField) Shiny.setInputValue('memo_field', memoField.value);
  // Mayring table: a field is saved when it is left
  var active = document.activeElement;
  if (active && active.matches('textarea[data-mayid]')) { active.blur(); active.focus(); }

  var typed = jqUnsavedDrafts();
  // {items: ...}: Shiny flattens a bare array into one vector of texts
  if (typed.length) Shiny.setInputValue('typed_texts', {items: typed}, {priority: 'event'});
}, true);

Shiny.addCustomMessageHandler('jellyqdaDraftsSaved', function(msg) {
  msg.saved.forEach(function(item) {
    // the field stays on the page until the backup is written: its saved text
    // is the new one from now on, or what is typed meanwhile is lost (ST-48)
    $(jqDraftPanels).find('input, textarea').each(function() {
      if (jqDraftKey(this) !== item.key) return;
      if (this.hasAttribute('data-saved')) this.setAttribute('data-saved', item.text);
      else this.defaultValue = item.text;
    });
    var draft = jqDrafts[item.key];
    if (!draft) return;
    // written further in the meantime: the rest is still a draft
    // saved without the space or line break at its end: the field keeps it, or two
    // words grow together when the writing goes on (ST-72)
    if (draft.text === item.sent && item.text === item.sent) delete jqDrafts[item.key];
    else { draft.base = item.text; draft.onlySpace = draft.text === item.sent; }
  });
  // the field is gone (e.g. its code was deleted): the message has shown the
  // text, do not try again with every Ctrl+S
  var shown = $(jqDraftPanels).find('input, textarea').get().map(jqDraftKey);
  msg.failed.forEach(function(key) { if (shown.indexOf(key) < 0) delete jqDrafts[key]; });
});
