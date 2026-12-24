/* jellyqda app -- browser logic, part 20 of 21: Narrow windows (one or two columns)
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   20. Narrow windows (since 0.12.0)
   The width of the window decides, nothing is stored:
     'wide'    from 1100px: three columns, as arranged by the user (section 11)
     'middle'  760 to 1099px: text on the left, ONE side panel on the right
     'narrow'  below 760px: one panel at a time, view bar at the bottom
   The panels stay where they are in the page; only classes on <body> and
   .inview on the visible panel change (css/13-narrow-view.css). The saved
   layout of the wide window is therefore never touched.
   A panel out of view is covered, not removed (visibility, not display):
   Shiny keeps it up to date, so jumping to a passage works at once, and the
   text keeps its scroll position.
   -------------------------------------------------------------------------- */

var JQ_NARROW = window.matchMedia('(max-width: 759.98px)');
var JQ_COMPACT = window.matchMedia('(max-width: 1099.98px)');
// the panel in view: in a narrow window / in the side column
var jqView = { narrow: 'panel-browser', middle: 'panel-codes' };

function jqViewMode() {
  if (JQ_NARROW.matches) return 'narrow';
  return JQ_COMPACT.matches ? 'middle' : 'wide';
}

// In: a panel id. Out: true if the panel is shown by the view bar in this
// window (then it is in view now), false if it folds as usual (section 8).
function jqShowView(id) {
  var mode = jqViewMode(), panel = document.getElementById(id);
  if (mode === 'wide' || !panel) return false;
  if (mode === 'middle' && panel.closest('.pane.center')) return false;
  jqView[mode] = id;
  jqApplyView();
  return true;
}

// Put the page into the state for the current width. Safe to call any time.
function jqApplyView() {
  var mode = jqViewMode();
  var ids = Array.from(document.querySelectorAll(
    mode === 'middle' ? '.pane.left > .panel, .pane.right > .panel' : '.panel'
  )).map(function(p) { return p.id; });
  // the side column may hold other panels than usual (moved by the user)
  if (mode === 'middle' && ids.indexOf(jqView.middle) < 0) jqView.middle = ids[0];
  var current = mode === 'wide' ? null : jqView[mode];
  var body = document.body.classList;
  body.toggle('jq-compact', mode !== 'wide');
  body.toggle('jq-middle', mode === 'middle');
  body.toggle('jq-narrow', mode === 'narrow');
  body.toggle('jq-noside', mode === 'middle' && !ids.length);
  jqToggleViewMore(false);
  if (mode !== 'narrow') jqToggleTopMenu(false);
  document.querySelectorAll('.panel').forEach(function(p) {
    p.classList.toggle('inview', p.id === current);
  });
  document.querySelectorAll('.viewbar [data-view]').forEach(function(b) {
    var id = b.getAttribute('data-view');
    b.hidden = ids.indexOf(id) < 0;
    if (id === current) b.setAttribute('aria-current', 'true');
    else b.removeAttribute('aria-current');
  });
  var extra = document.querySelector('.viewextra [aria-current]');
  document.querySelector('.viewmore').classList.toggle('current', !!extra);
  // panels are moved by their header in the wide window only
  document.querySelectorAll('.panelhead').forEach(function(h) {
    if (h.title) h.setAttribute('data-widetitle', h.title);
    h.title = mode === 'wide' ? (h.getAttribute('data-widetitle') || '') : '';
    h.draggable = mode === 'wide';
  });
  // a panel that was folded so far: Shiny draws it now (see jqSetPanel())
  $('.appgrid').trigger('shown');
}

// Second row of the view bar ("More"): the panels needed less often
function jqToggleViewMore(open) {
  document.querySelector('.viewbar').classList.toggle('open', open);
  document.querySelector('.viewmore').setAttribute('aria-expanded', String(open));
}
// Menu at the top: save, report, analysis, export, help ...
function jqToggleTopMenu(open) {
  document.body.classList.toggle('jq-menuopen', open);
  document.querySelector('.topmenu').setAttribute('aria-expanded', String(open));
  // statistics and report button: Shiny draws them once they are visible
  if (open) $('.topbar').trigger('shown');
}

$(function() {
  // without a document opened before, start with the list of documents
  try {
    if (!localStorage.getItem('jellyqda_last_src')) jqView.narrow = 'panel-docs';
  } catch (e) {}
  jqApplyView();
  JQ_NARROW.addEventListener('change', jqApplyView);
  JQ_COMPACT.addEventListener('change', jqApplyView);
});

$(document).on('click', '.viewbar [data-view]', function() {
  jqShowView(this.getAttribute('data-view'));
});
$(document).on('click', '.viewmore', function() {
  jqToggleViewMore(this.getAttribute('aria-expanded') !== 'true');
});
$(document).on('click', '.topmenu', function() {
  jqToggleTopMenu(this.getAttribute('aria-expanded') !== 'true');
});
// an entry was chosen, or Esc: the menus close
$(document).on('click', '.topbar .jq-menuitem, .topbar .btnsection .btn:not(summary), .topbar [data-help]', function() {
  if (this.id !== 'undo_btn' && this.id !== 'redo_btn') jqToggleTopMenu(false);
});
$(document).on('keydown', function(e) {
  if (e.key !== 'Escape' || jqViewMode() !== 'narrow') return;
  var open = document.querySelector('.topmenu[aria-expanded="true"], .viewmore[aria-expanded="true"]');
  if (!open) return;
  jqToggleTopMenu(false); jqToggleViewMore(false);
  open.focus();
});

// ---- One panel at a time: go where the result of a click shows -------------
function jqNarrowGo(id) { if (jqViewMode() === 'narrow') jqShowView(id); }
// a document, a search hit
$(document).on('click', '[data-src]', function() {
  if (this.closest('.panel')) jqNarrowGo('panel-browser');
});
// a code while text is marked codes the text (R/app_server_codes.R)
$(document).on('click', '[data-selcode]', function(e) {
  if (e.target.closest('input, .cacts, .cchev, .colordot')) return;
  if (document.querySelector('.actionbar')) jqNarrowGo('panel-browser');
});
// a cell of the code matrix lists its codings
$(document).on('click', '.mxcell', function() { jqNarrowGo('panel-segs'); });
// the reference of a memo about a document (passages: jellyqdaScroll, section 10)
$(document).on('click', '.memocard.kind-document [data-memojump]', function() { jqNarrowGo('panel-browser'); });

// ---- Coding bar: below the text in a narrow window ---------------------------
// "More actions" (memo, in vivo, segment); the bar is drawn anew by the
// server, so the state is kept on <body>
function jqSyncCodingMore() {
  var open = document.body.classList.contains('jq-pkopen');
  $('.pk-more').attr('aria-expanded', String(open));
}
$(document).on('click', '.pk-more', function() {
  document.body.classList.toggle('jq-pkopen');
  jqSyncCodingMore();
  jqKeepSelectionVisible();
});
// the bar takes room from the text: scroll the marked passage back into view
function jqKeepSelectionVisible() {
  var area = document.querySelector('.docarea'), sel = window.getSelection();
  if (jqViewMode() !== 'narrow' || !area || !sel.rangeCount || sel.isCollapsed) return;
  if (!area.contains(sel.anchorNode)) return;
  var below = sel.getRangeAt(0).getBoundingClientRect().bottom - area.getBoundingClientRect().bottom;
  if (below > 0) area.scrollTop += below + 8;
}
$(document).on('shiny:value', function(e) {
  if (e.name !== 'actionbar') return;
  setTimeout(function() { jqSyncCodingMore(); jqKeepSelectionVisible(); }, 0);
});
$(document).on('click', '[data-openroot]', function() { setTimeout(jqKeepSelectionVisible, 0); });
