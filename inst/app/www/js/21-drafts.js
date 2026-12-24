/* jellyqda app -- browser logic, part 21 of 21: keep typed text when a panel is drawn again
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   21. Drafts: the server draws these panels again after every action (also
   after Ctrl+S). Text that was typed but not saved yet is put back (F-20).
   A draft ends when its text is saved or its form is cancelled.
   -------------------------------------------------------------------------- */

var jqDrafts = {};
var jqDraftPanels = '#sum_detail, #memos_list, #clicked_bar';

// the field together with what it belongs to (grid cell, coding)
function jqDraftKey(field) {
  var owner = $(field).closest('[data-cbid], [data-sumkey]');
  return field.id + '|' + (owner.attr('data-cbid') || owner.attr('data-sumkey') || '');
}
$(document).on('input', jqDraftPanels, function(e) {
  var f = e.target;
  if (f.id && f.defaultValue !== undefined) jqDrafts[jqDraftKey(f)] = {base: f.defaultValue, text: f.value};
});
// Saving or cancelling a memo closes its form. Forget the drafts of this form
// only: a summary that is being written elsewhere must stay. Without this, a
// saved memo came back as a draft after Ctrl+Z.
$(document).on('click', '[data-canceledit], [data-savememo]', function() {
  $(this).closest('.memocard').find('input, textarea').each(function() { delete jqDrafts[jqDraftKey(this)]; });
});

function jqRestoreDrafts(panel) {
  $(panel).find('input[type=text], textarea').each(function() {
    var key = jqDraftKey(this), draft = jqDrafts[key];
    if (!draft) return;
    // the saved text is another one now (saved, Ctrl+Z): the draft is done
    if (draft.base !== this.defaultValue) { delete jqDrafts[key]; return; }
    if (this.value !== draft.text) $(this).val(draft.text).trigger('change');
  });
}
$(function() {
  $(jqDraftPanels).each(function() {
    var panel = this;
    new MutationObserver(function() { jqRestoreDrafts(panel); }).observe(panel, {childList: true, subtree: true});
  });
});
