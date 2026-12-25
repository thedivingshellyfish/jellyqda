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
    if (draft) draft.sent = this.value;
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
      var wasSent = draft.sent !== undefined && draft.sent.trim() === jqSavedText(this).trim();
      if (!wasSent || draft.text === draft.sent) { delete jqDrafts[key]; return; }
      draft.base = jqSavedText(this); draft.sent = undefined;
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
var jqNewMemo = null;   // {text, title: the fields, sent: {text, title}, saved: message of the server}
Shiny.addCustomMessageHandler('jellyqdaNewMemoSaved', function(msg) { if (jqNewMemo) jqNewMemo.saved = msg; });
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
}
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

  var typed = Object.keys(jqDrafts).filter(function(key) {
    return jqDrafts[key].text !== jqDrafts[key].base;
  }).map(function(key) {
    var cut = key.indexOf('|');
    return {key: key, field: key.slice(0, cut), owner: key.slice(cut + 1),
            text: jqDrafts[key].text, base: jqDrafts[key].base};
  });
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
    if (draft.text === item.sent) delete jqDrafts[item.key]; else draft.base = item.text;
  });
  // the field is gone (e.g. its code was deleted): the message has shown the
  // text, do not try again with every Ctrl+S
  var shown = $(jqDraftPanels).find('input, textarea').get().map(jqDraftKey);
  msg.failed.forEach(function(key) { if (shown.indexOf(key) < 0) delete jqDrafts[key]; });
});
