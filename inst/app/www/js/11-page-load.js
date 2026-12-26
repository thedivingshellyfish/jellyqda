/* jellyqda app -- browser logic, part 11 of 21: On page load (as soon as the HTML is complete)
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   11. On page load (as soon as the HTML is complete)
   One function per topic (11a to 11g); they are called in this order at the
   end of the file.
   -------------------------------------------------------------------------- */

// ---- 11a. Save / restore the layout ---------------------------------------
// Remembered: column widths, which panel is in which column, which panels
// are collapsed and (since 0.11.0) the height share of each panel.
// Without a saved layout the page shows the default from R/app_ui.R.

// Column widths: only the two side columns have a width of their own (px,
// null = default from css/01-layout.css); the middle column always takes the
// rest (minmax(0,1fr)). BUGFIX: the whole computed template used to be saved
// ("300px 6px 1064px 6px 300px") -- also when a panel was only collapsed --,
// so the middle column kept the width of the window at that moment: in a
// narrower window the page was cut off on the right, in a wider one a gap
// stayed.
var jqSideWidths = null;   // {left, right} or null
function jqLayoutGrid() { return document.querySelector('.appgrid'); }

// out: the widths of the two side columns as they are on the page now
function jqSideWidthsNow() {
  var columns = getComputedStyle(jqLayoutGrid()).gridTemplateColumns.split(' ');
  return { left: parseFloat(columns[0]), right: parseFloat(columns[columns.length - 1]) };
}

// put the widths of the side columns on the page
function jqApplySideWidths() {
  var grid = jqLayoutGrid();
  if (!jqSideWidths) { grid.style.gridTemplateColumns = ''; return; }
  var left = jqSideWidths.left, right = jqSideWidths.right;
  // window narrower than when the widths were set: shrink both side
  // columns for now (not saved), so that the middle keeps 320px
  var room = grid.clientWidth - 12 - 320;
  if (left + right > room) {
    var factor = Math.max(room, 400) / (left + right);
    left = Math.max(200, Math.round(left * factor)); right = Math.max(200, Math.round(right * factor));
  }
  grid.style.gridTemplateColumns = left + 'px 6px minmax(0,1fr) 6px ' + right + 'px';
}

// remember the layout in the browser. Saved as {side: {l, r}, panes, collapsed, grow}
function jqSaveLayout() {
  jqRefreshRowHandles();   // panels moved / collapsed -> handles anew (11g)
  try {
    var panes = {}, grow = {};
    document.querySelectorAll('.pane').forEach(function(pane) {
      panes[pane.dataset.pane] = Array.from(pane.querySelectorAll('.panel')).map(function(el) { return el.id; });
    });
    document.querySelectorAll('.panel').forEach(function(el) {
      var share = el.style.getPropertyValue('--jqgrow');
      if (share) grow[el.id] = parseFloat(share);
    });
    localStorage.setItem('jellyqda_layout', JSON.stringify({
      side: jqSideWidths && { l: jqSideWidths.left, r: jqSideWidths.right },
      panes: panes,
      collapsed: Array.from(document.querySelectorAll('.panel.collapsed')).map(function(el) { return el.id; }),
      grow: grow
    }));
  } catch (e) {}
}

// in: a saved layout; out: the widths of its side columns, null for the default
function jqSavedSideWidths(layout) {
  if (layout.side && layout.side.l > 0 && layout.side.r > 0) return { left: layout.side.l, right: layout.side.r };
  if (!layout.cols) return null;
  // saved by an older version: keep only the two side widths
  var columns = String(layout.cols).split(' '), first = columns[0], last = columns[columns.length - 1];
  var left = parseFloat(first), right = parseFloat(last);
  if (!/px$/.test(first) || !/px$/.test(last) || (left === 300 && right === 300)) return null;
  return { left: left, right: right };
}

// put the layout back that the browser remembers
function jqRestoreLayout() {
  try {
    var layout = JSON.parse(localStorage.getItem('jellyqda_layout') || 'null');
    if (!layout) return;
    jqSideWidths = jqSavedSideWidths(layout);
    jqApplySideWidths();
    ['left', 'center', 'right'].forEach(function(name) {
      var pane = document.querySelector('.pane[data-pane=' + name + ']');
      if (!pane) return;
      (layout.panes[name] || []).forEach(function(panelId) {
        var el = document.getElementById(panelId);
        if (el) pane.appendChild(el);
      });
    });
    // the saved state replaces the default one: panels that start
    // collapsed (R/app_ui.R) open again if the user had them open
    if (layout.collapsed) {
      document.querySelectorAll('.panel').forEach(function(el) {
        el.classList.toggle('collapsed', layout.collapsed.indexOf(el.id) >= 0);
      });
    }
    Object.keys(layout.grow || {}).forEach(function(panelId) {
      var el = document.getElementById(panelId);
      if (el && layout.grow[panelId] > 0) el.style.setProperty('--jqgrow', layout.grow[panelId]);
    });
  } catch (e) {}
}

// the layout as it was, handles, arrows and tooltips that belong to it
function jqStartLayout() {
  window.jellyqdaSaveLayout = jqSaveLayout;   // for js/08-display.js, from now on
  window.addEventListener('resize', jqApplySideWidths);
  jqRestoreLayout();
  jqRefreshRowHandles();
  jqSyncTogglers();      // aria-expanded of the chevrons (js/08-display.js)
  // tooltip of every panel header: what a click and a drag do
  document.querySelectorAll('.panelhead').forEach(function(head) {
    head.title = jqT('Klicken: ein-/ausklappen \u00b7 Ziehen: in eine andere Spalte verschieben');
  });
}

// ---- 11b. Restore zoom, dark mode and the last opened document ------------
function jqRestoreDisplay() {
  try {
    var zoom = parseFloat(localStorage.getItem('jellyqda_zoom'));
    if (zoom) document.documentElement.style.setProperty('--jqzoom', zoom);
    if (localStorage.getItem('jellyqda_dark') === '1') {
      document.documentElement.setAttribute('data-bs-theme', 'dark');
    }
    jqDiveLabel();   // jellyfish button: title for the restored theme (js/08-display.js)
    var last = parseInt(localStorage.getItem('jellyqda_last_src'), 10);
    if (last) Shiny.setInputValue('open_source', last);
  } catch (e) {}
}

// ---- 11c. Drag panels by their header into another column -----------------
// The panel is inserted at the mouse position (before the panel over whose
// upper half it is dropped).
function jqStartPanelDrag() {
  var dragEl = null;
  // When a text selection is dragged, e.target is a text node, which has no
  // .closest() (stress test ST-13): look from its parent element instead.
  var elOf = function(t) { return t && t.nodeType === 1 ? t : (t && t.parentElement) || document.body; };
  document.addEventListener('dragstart', function(e) {
    var head = elOf(e.target).closest('.panelhead');
    if (head) { dragEl = head.closest('.panel'); dragEl.classList.add('dragging'); }
  });
  document.addEventListener('dragend', function() {
    if (dragEl) dragEl.classList.remove('dragging');
    dragEl = null; jqSaveLayout();
  });
  document.addEventListener('dragover', function(e) {
    var pane = elOf(e.target).closest('.pane');
    if (pane && dragEl) { e.preventDefault(); pane.classList.add('droptarget'); }
  });
  document.addEventListener('dragleave', function(e) {
    var pane = elOf(e.target).closest('.pane');
    if (pane && !pane.contains(e.relatedTarget)) pane.classList.remove('droptarget');
  });
  document.addEventListener('drop', function(e) {
    var pane = elOf(e.target).closest('.pane');
    if (!pane || !dragEl) return;
    // The document browser and segments always stay in the middle column, so
    // they cannot be hidden by accident with a side column.
    if ((dragEl.id === 'panel-browser' || dragEl.id === 'panel-segs') &&
        pane.dataset.pane !== 'center') return;
    e.preventDefault();
    var before = Array.from(pane.querySelectorAll('.panel:not(.dragging)')).find(function(panel) {
      var box = panel.getBoundingClientRect();
      return e.clientY < box.top + box.height / 2;
    });
    if (before) pane.insertBefore(dragEl, before); else pane.appendChild(dragEl);
    pane.classList.remove('droptarget');
    jqSaveLayout();
  });
}

// ---- 11d. Change column widths with the handles between the columns --------
// data-a = 0: the handle right of the left column, else the one left of
// the right column. Only that side column changes; the middle takes the
// rest. Minimum widths: 200px left, 300px right, 320px for the middle.
function jqStartColumnHandles() {
  document.querySelectorAll('.colhandle').forEach(function(handle) {
    handle.addEventListener('mousedown', function(e) {
      e.preventDefault();
      var isLeft = parseInt(handle.dataset.a, 10) === 0;
      var start = jqSideWidthsNow(), startX = e.clientX;
      function move(ev) {
        var dx = ev.clientX - startX, max = jqLayoutGrid().clientWidth - 12 - 320;
        jqSideWidths = isLeft
          ? { left: Math.max(200, Math.min(max - start.right, start.left + dx)), right: start.right }
          : { left: start.left, right: Math.max(300, Math.min(max - start.left, start.right - dx)) };
        jqApplySideWidths();
      }
      function up() {
        document.removeEventListener('mousemove', move);
        document.removeEventListener('mouseup', up);
        jqSaveLayout();
      }
      document.addEventListener('mousemove', move);
      document.addEventListener('mouseup', up);
    });
  });
}

// ---- 11e. Drop files on the documents panel -> import field ----------------
// BUGFIX: this block used to run immediately in the <head>, when
// #panel-docs did not exist yet, and therefore always stopped (drag & drop
// of files never worked). Now it runs once the page is loaded.
function jqStartFileDrop() {
  var panel = document.getElementById('panel-docs');
  var fileField = document.getElementById('import_files');
  if (!panel || !fileField) return;
  panel.addEventListener('dragover', function(e) {
    var types = e.dataTransfer ? e.dataTransfer.types : [];
    if (types && Array.prototype.indexOf.call(types, 'Files') >= 0) {
      e.preventDefault(); panel.classList.add('dropfiles');
    }
  });
  panel.addEventListener('dragleave', function() { panel.classList.remove('dropfiles'); });
  panel.addEventListener('drop', function(e) {
    panel.classList.remove('dropfiles');
    if (!e.dataTransfer || !e.dataTransfer.files || e.dataTransfer.files.length === 0) return;
    e.preventDefault();
    // put the files into the (hidden) Shiny fileInput and fire its
    // 'change' event -> Shiny uploads them as with "Files..."
    var files = new DataTransfer();
    for (var i = 0; i < e.dataTransfer.files.length; i++) files.items.add(e.dataTransfer.files[i]);
    fileField.files = files.files;
    fileField.dispatchEvent(new Event('change', {bubbles: true}));
  });
}

// ---- 11f. "Reset layout" (the server sends jellyqdaReset) ------------------
// BUGFIX: Shiny requires a handler with exactly one argument. There used to
// be function() without an argument -> Shiny threw an error, the handler
// was never registered and "Reset layout" did nothing.
function jqStartLayoutReset() {
  Shiny.addCustomMessageHandler('jellyqdaReset', function(msg) {
    try { localStorage.removeItem('jellyqda_layout'); } catch (e) {}
    location.reload();
  });
}

// ---- 11g. Change the height of panels in a column (since 0.11.0) -----------
// Like the column handles (11d), only vertical: between two OPEN panels of
// a column sits a handle (.rowhandle). Dragging it moves height from one
// panel to the other; arrow keys do the same in steps of 24 px, a double
// click makes both equally high. Heights are flex-grow shares in the CSS
// variable --jqgrow (css/01-layout.css), so they adapt to the window size
// and a collapsed panel ignores them. Saved with the layout (11a).
// Each handle knows its panels: jqAbove and jqBelow.

// make all handles anew; after every layout change (jqSaveLayout())
function jqRefreshRowHandles() {
  document.querySelectorAll('.rowhandle').forEach(function(handle) { handle.remove(); });
  document.querySelectorAll('.pane').forEach(function(pane) {
    var open = Array.from(pane.querySelectorAll(':scope > .panel:not(.collapsed)'));
    open.slice(1).forEach(function(below, i) { jqAddRowHandle(open[i], below); });
  });
}
function jqAddRowHandle(above, below) {
  var handle = document.createElement('div');
  handle.className = 'rowhandle';
  handle.tabIndex = 0;
  handle.setAttribute('role', 'separator');
  handle.setAttribute('aria-orientation', 'horizontal');
  handle.title = jqT('Ziehen oder Pfeiltasten: H\u00f6he \u00e4ndern \u00b7 Doppelklick: gleich hoch');
  handle.setAttribute('aria-label', handle.title);
  handle.jqAbove = above; handle.jqBelow = below;
  above.after(handle);
  jqAnnounceHeight(handle);
}

// out: height of the upper panel, of both together (px) and the sum of their shares
function jqPairHeights(handle) {
  var upper = handle.jqAbove.getBoundingClientRect().height, lower = handle.jqBelow.getBoundingClientRect().height;
  return { upper: upper, both: upper + lower, shares: jqHeightShare(handle.jqAbove) + jqHeightShare(handle.jqBelow) };
}
// least height of a panel: header + a little content
function jqLeastHeight(pair) { return Math.min(80, pair.both / 2); }
// share of a panel: set by a handle, else its CSS default (1; code system 1.7, browser 2)
function jqHeightShare(el) {
  return parseFloat(el.style.getPropertyValue('--jqgrow')) || parseFloat(getComputedStyle(el).flexGrow) || 1;
}
function jqSetHeightShare(el, share) { el.style.setProperty('--jqgrow', share.toFixed(3)); }

// for screen readers: the height of the upper panel, in percent of both
function jqAnnounceHeight(handle) {
  var pair = jqPairHeights(handle), min = pair.both ? Math.round(100 * jqLeastHeight(pair) / pair.both) : 0;
  handle.setAttribute('aria-valuemin', min);
  handle.setAttribute('aria-valuemax', 100 - min);
  handle.setAttribute('aria-valuenow', pair.both ? Math.round(100 * pair.upper / pair.both) : 50);
}

// give the upper panel the height `upper` (px), the lower one the rest; the sum of
// both shares stays the same, so the other panels of the column keep their size.
// in: `pair`, jqPairHeights() from the start of the movement
function jqResizePair(handle, upper, pair) {
  var least = jqLeastHeight(pair);
  upper = Math.max(least, Math.min(pair.both - least, upper));
  jqSetHeightShare(handle.jqAbove, pair.shares * upper / pair.both);
  jqSetHeightShare(handle.jqBelow, pair.shares * (pair.both - upper) / pair.both);
  jqAnnounceHeight(handle);
}

// drag a handle with the mouse, a pen or a finger
function jqDragRowHandle(e) {
  var handle = e.target.closest('.rowhandle');
  if (!handle || e.button !== 0) return;
  e.preventDefault();
  var pair = jqPairHeights(handle), startY = e.clientY;
  handle.setPointerCapture(e.pointerId);
  handle.classList.add('active');
  function move(ev) { jqResizePair(handle, pair.upper + ev.clientY - startY, pair); }
  function up() {
    handle.removeEventListener('pointermove', move);
    handle.removeEventListener('pointerup', up);
    handle.removeEventListener('pointercancel', up);
    handle.classList.remove('active');
    jqSaveLayout();
  }
  handle.addEventListener('pointermove', move);
  handle.addEventListener('pointerup', up);
  handle.addEventListener('pointercancel', up);
}

function jqStartRowHandles() {
  // the window may have changed since the handle was made
  document.addEventListener('focusin', function(e) {
    if (e.target.classList && e.target.classList.contains('rowhandle')) jqAnnounceHeight(e.target);
  });
  document.addEventListener('pointerdown', jqDragRowHandle);
  document.addEventListener('keydown', function(e) {
    var handle = e.target.closest && e.target.closest('.rowhandle');
    if (!handle || (e.key !== 'ArrowUp' && e.key !== 'ArrowDown')) return;
    e.preventDefault();
    var pair = jqPairHeights(handle), above = handle.jqAbove;
    jqResizePair(handle, pair.upper + (e.key === 'ArrowDown' ? 24 : -24), pair);
    jqSaveLayout();          // makes the handles anew: keep the focus on the new one
    var next = above.nextElementSibling;
    if (next && next.classList.contains('rowhandle')) next.focus();
  });
  document.addEventListener('dblclick', function(e) {
    var handle = e.target.closest('.rowhandle');
    if (!handle) return;
    var half = (jqHeightShare(handle.jqAbove) + jqHeightShare(handle.jqBelow)) / 2;
    jqSetHeightShare(handle.jqAbove, half); jqSetHeightShare(handle.jqBelow, half);
    jqSaveLayout();
  });
}

$(function() {
  jqStartLayout();
  jqRestoreDisplay();
  jqStartPanelDrag();
  jqStartColumnHandles();
  jqStartFileDrop();
  jqStartLayoutReset();
  jqStartRowHandles();
});
