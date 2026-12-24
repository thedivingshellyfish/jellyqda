/* jellyqda app -- browser logic, part 11 of 21: On page load (as soon as the HTML is complete)
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   11. On page load (as soon as the HTML is complete)
   -------------------------------------------------------------------------- */

$(function() {
  var grid = document.querySelector('.appgrid');

  // ---- 11a. Save / restore the layout -------------------------------------
  // Remembered: column widths, which panel is in which column, which panels
  // are collapsed and (since 0.11.0) the height share of each panel.
  // Without a saved layout the page shows the default from R/app_ui.R.
  window.jellyqdaSaveLayout = function() { saveLayout(); };

  // Column widths: only the two side columns have a width of their own (px,
  // `side`, null = default from css/01-layout.css); the middle column always
  // takes the rest (minmax(0,1fr)). BUGFIX: the whole computed template used
  // to be saved ("300px 6px 1064px 6px 300px") -- also when a panel was only
  // collapsed --, so the middle column kept the width of the window at that
  // moment: in a narrower window the page was cut off on the right, in a
  // wider one a gap stayed.
  var side = null;
  function sideNow() {
    var c = getComputedStyle(grid).gridTemplateColumns.split(' ');
    return { l: parseFloat(c[0]), r: parseFloat(c[c.length - 1]) };
  }
  function applyCols() {
    if (!side) { grid.style.gridTemplateColumns = ''; return; }
    var l = side.l, r = side.r;
    // window narrower than when the widths were set: shrink both side
    // columns for now (not saved), so that the middle keeps 320px
    var room = grid.clientWidth - 12 - 320;
    if (l + r > room) {
      var f = Math.max(room, 400) / (l + r);
      l = Math.max(200, Math.round(l * f)); r = Math.max(200, Math.round(r * f));
    }
    grid.style.gridTemplateColumns = l + 'px 6px minmax(0,1fr) 6px ' + r + 'px';
  }
  window.addEventListener('resize', applyCols);

  function saveLayout() {
    refreshRowHandles();   // panels moved / collapsed -> handles anew (11g)
    try {
      var panes = {}, grow = {};
      document.querySelectorAll('.pane').forEach(function(p) {
        panes[p.dataset.pane] = Array.from(p.querySelectorAll('.panel')).map(function(el) { return el.id; });
      });
      document.querySelectorAll('.panel').forEach(function(el) {
        var g = el.style.getPropertyValue('--jqgrow');
        if (g) grow[el.id] = parseFloat(g);
      });
      localStorage.setItem('jellyqda_layout', JSON.stringify({
        side: side,
        panes: panes,
        collapsed: Array.from(document.querySelectorAll('.panel.collapsed')).map(function(el) { return el.id; }),
        grow: grow
      }));
    } catch (e) {}
  }

  function restoreLayout() {
    try {
      var L = JSON.parse(localStorage.getItem('jellyqda_layout') || 'null');
      if (!L) return;
      if (L.side && L.side.l > 0 && L.side.r > 0) side = { l: L.side.l, r: L.side.r };
      else if (L.cols) {
        // saved by an older version: keep only the two side widths
        var c = String(L.cols).split(' '), l = parseFloat(c[0]), r = parseFloat(c[c.length - 1]);
        if (/px$/.test(c[0]) && /px$/.test(c[c.length - 1]) && !(l === 300 && r === 300)) side = { l: l, r: r };
      }
      applyCols();
      ['left', 'center', 'right'].forEach(function(name) {
        var pane = document.querySelector('.pane[data-pane=' + name + ']');
        if (!pane) return;
        (L.panes[name] || []).forEach(function(pid) {
          var el = document.getElementById(pid);
          if (el) pane.appendChild(el);
        });
      });
      // the saved state replaces the default one: panels that start
      // collapsed (R/app_ui.R) open again if the user had them open
      if (L.collapsed) {
        document.querySelectorAll('.panel').forEach(function(el) {
          el.classList.toggle('collapsed', L.collapsed.indexOf(el.id) >= 0);
        });
      }
      Object.keys(L.grow || {}).forEach(function(pid) {
        var el = document.getElementById(pid);
        if (el && L.grow[pid] > 0) el.style.setProperty('--jqgrow', L.grow[pid]);
      });
    } catch (e) {}
  }
  restoreLayout();
  refreshRowHandles();
  jqSyncTogglers();      // aria-expanded of the chevrons (js/08-display.js)
  // tooltip of every panel header: what a click and a drag do
  document.querySelectorAll('.panelhead').forEach(function(h) {
    h.title = jqT('Klicken: ein-/ausklappen \u00b7 Ziehen: in eine andere Spalte verschieben');
  });

  // ---- 11b. Restore zoom, dark mode and the last opened document
  try {
    var z = parseFloat(localStorage.getItem('jellyqda_zoom'));
    if (z) document.documentElement.style.setProperty('--jqzoom', z);
    if (localStorage.getItem('jellyqda_dark') === '1') {
      document.documentElement.setAttribute('data-bs-theme', 'dark');
    }
    jqDiveLabel();   // jellyfish button: title for the restored theme (js/08-display.js)
    var last = parseInt(localStorage.getItem('jellyqda_last_src'), 10);
    if (last) Shiny.setInputValue('open_source', last);
  } catch (e2) {}

  // ---- 11c. Drag panels by their header into another column -------------
  // The panel is inserted at the mouse position (before the panel over whose
  // upper half it is dropped).
  var dragEl = null;
  // When a text selection is dragged, e.target is a text node, which has no
  // .closest() (stress test ST-13): look from its parent element instead.
  var elOf = function(t) { return t && t.nodeType === 1 ? t : (t && t.parentElement) || document.body; };
  document.addEventListener('dragstart', function(e) {
    var h = elOf(e.target).closest('.panelhead');
    if (h) { dragEl = h.closest('.panel'); dragEl.classList.add('dragging'); }
  });
  document.addEventListener('dragend', function() {
    if (dragEl) dragEl.classList.remove('dragging');
    dragEl = null; saveLayout();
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
    var others = Array.from(pane.querySelectorAll('.panel:not(.dragging)'));
    var before = null;
    for (var i = 0; i < others.length; i++) {
      var r = others[i].getBoundingClientRect();
      if (e.clientY < r.top + r.height / 2) { before = others[i]; break; }
    }
    if (before) pane.insertBefore(dragEl, before); else pane.appendChild(dragEl);
    pane.classList.remove('droptarget');
    saveLayout();
  });

  // ---- 11d. Change column widths with the handles between the columns ----
  // data-a = 0: the handle right of the left column, else the one left of
  // the right column. Only that side column changes; the middle takes the
  // rest. Minimum widths: 200px left, 300px right, 320px for the middle.
  document.querySelectorAll('.colhandle').forEach(function(h) {
    h.addEventListener('mousedown', function(e) {
      e.preventDefault();
      var leftSide = parseInt(h.dataset.a, 10) === 0;
      var start = sideNow(), startX = e.clientX;
      function move(ev) {
        var dx = ev.clientX - startX, max = grid.clientWidth - 12 - 320;
        side = leftSide ? { l: Math.max(200, Math.min(max - start.r, start.l + dx)), r: start.r }
                        : { l: start.l, r: Math.max(300, Math.min(max - start.l, start.r - dx)) };
        applyCols();
      }
      function up() {
        document.removeEventListener('mousemove', move);
        document.removeEventListener('mouseup', up);
        saveLayout();
      }
      document.addEventListener('mousemove', move);
      document.addEventListener('mouseup', up);
    });
  });

  // ---- 11e. Drop files on the documents panel -> import field -------------
  // BUGFIX: this block used to run immediately in the <head>, when
  // #panel-docs did not exist yet, and therefore always stopped (drag & drop
  // of files never worked). Now it runs once the page is loaded.
  (function() {
    var panel = document.getElementById('panel-docs');
    var inp = document.getElementById('import_files');
    if (!panel || !inp) return;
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
      var dt = new DataTransfer();
      for (var i = 0; i < e.dataTransfer.files.length; i++) dt.items.add(e.dataTransfer.files[i]);
      inp.files = dt.files;
      inp.dispatchEvent(new Event('change', {bubbles: true}));
    });
  })();

  // ---- 11g. Change the height of panels in a column (since 0.11.0) -------
  // Like the column handles (11d), only vertical: between two OPEN panels of
  // a column sits a handle (.rowhandle). Dragging it moves height from one
  // panel to the other; arrow keys do the same in steps of 24 px, a double
  // click makes both equally high. Heights are flex-grow shares in the CSS
  // variable --jqgrow (css/01-layout.css), so they adapt to the window size
  // and a collapsed panel ignores them. Saved with the layout (11a).
  // The handles are rebuilt after every layout change (saveLayout()).
  function refreshRowHandles() {
    document.querySelectorAll('.rowhandle').forEach(function(h) { h.remove(); });
    document.querySelectorAll('.pane').forEach(function(pane) {
      var open = Array.from(pane.querySelectorAll(':scope > .panel:not(.collapsed)'));
      for (var i = 0; i < open.length - 1; i++) {
        var h = document.createElement('div');
        h.className = 'rowhandle';
        h.tabIndex = 0;
        h.setAttribute('role', 'separator');
        h.setAttribute('aria-orientation', 'horizontal');
        h.title = jqT('Ziehen oder Pfeiltasten: H\u00f6he \u00e4ndern \u00b7 Doppelklick: gleich hoch');
        h.setAttribute('aria-label', h.title);
        h.jqA = open[i]; h.jqB = open[i + 1];     // the panels above / below
        open[i].after(h);
        announceHeight(h);
      }
    });
  }
  // for screen readers: the height of the upper panel, in percent of both
  function announceHeight(h) {
    var s = pairStart(h), min = s.tot ? Math.round(100 * lowest(s) / s.tot) : 0;
    h.setAttribute('aria-valuemin', min);
    h.setAttribute('aria-valuemax', 100 - min);
    h.setAttribute('aria-valuenow', s.tot ? Math.round(100 * s.hA / s.tot) : 50);
  }
  // the window may have changed since the handle was made
  document.addEventListener('focusin', function(e) {
    if (e.target.classList && e.target.classList.contains('rowhandle')) announceHeight(e.target);
  });
  // least height of a panel: header + a little content
  function lowest(start) { return Math.min(80, start.tot / 2); }
  // share of a panel: set by a handle, else its CSS default (1; code system 1.7, browser 2)
  function getGrow(el) {
    return parseFloat(el.style.getPropertyValue('--jqgrow')) || parseFloat(getComputedStyle(el).flexGrow) || 1;
  }
  function setGrow(el, g) { el.style.setProperty('--jqgrow', g.toFixed(3)); }
  // give panel A the height hA (px), panel B the rest; the sum of both
  // shares stays the same, so the other panels of the column keep their size
  function resizePair(h, hA, start) {
    var MIN = lowest(start);
    hA = Math.max(MIN, Math.min(start.tot - MIN, hA));
    setGrow(h.jqA, start.sum * hA / start.tot);
    setGrow(h.jqB, start.sum * (start.tot - hA) / start.tot);
    announceHeight(h);
  }
  function pairStart(h) {
    var hA = h.jqA.getBoundingClientRect().height, hB = h.jqB.getBoundingClientRect().height;
    return { hA: hA, tot: hA + hB, sum: getGrow(h.jqA) + getGrow(h.jqB) };
  }
  document.addEventListener('pointerdown', function(e) {
    var h = e.target.closest('.rowhandle');
    if (!h || e.button !== 0) return;
    e.preventDefault();
    var start = pairStart(h), y0 = e.clientY;
    h.setPointerCapture(e.pointerId);
    h.classList.add('active');
    function move(ev) { resizePair(h, start.hA + ev.clientY - y0, start); }
    function up() {
      h.removeEventListener('pointermove', move);
      h.removeEventListener('pointerup', up);
      h.removeEventListener('pointercancel', up);
      h.classList.remove('active');
      saveLayout();
    }
    h.addEventListener('pointermove', move);
    h.addEventListener('pointerup', up);
    h.addEventListener('pointercancel', up);
  });
  document.addEventListener('keydown', function(e) {
    var h = e.target.closest && e.target.closest('.rowhandle');
    if (!h || (e.key !== 'ArrowUp' && e.key !== 'ArrowDown')) return;
    e.preventDefault();
    var start = pairStart(h);
    resizePair(h, start.hA + (e.key === 'ArrowDown' ? 24 : -24), start);
    var a = h.jqA;
    saveLayout();          // rebuilds the handles: keep the focus on the new one
    var nh = a.nextElementSibling;
    if (nh && nh.classList.contains('rowhandle')) nh.focus();
  });
  document.addEventListener('dblclick', function(e) {
    var h = e.target.closest('.rowhandle');
    if (!h) return;
    var g = (getGrow(h.jqA) + getGrow(h.jqB)) / 2;
    setGrow(h.jqA, g); setGrow(h.jqB, g);
    saveLayout();
  });

  // ---- 11f. "Reset layout" (the server sends jellyqdaReset) --------------
  // BUGFIX: Shiny requires a handler with exactly one argument. There used to
  // be function() without an argument -> Shiny threw an error, the handler
  // was never registered and "Reset layout" did nothing.
  Shiny.addCustomMessageHandler('jellyqdaReset', function(msg) {
    try { localStorage.removeItem('jellyqda_layout'); } catch (e) {}
    location.reload();
  });
});
