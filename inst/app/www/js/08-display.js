/* jellyqda app -- browser logic, part 8 of 21: Display: show/hide panels, dark mode, zoom, help, quit
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   8. Display: show/hide panels, dark mode, zoom, help, quit
   Settings are remembered in the browser's localStorage.
   -------------------------------------------------------------------------- */

// ---- Collapse / expand panels ----------------------------------------------
// Three ways (since 0.11.0): the toolbar buttons, the chevron in the panel
// header (also with Enter / Space) and a click anywhere on the header itself.
// Buttons inside a header ("+ Code", A- / A+) keep their own function, and
// dragging the header still moves the panel (a drag fires no click).

// keep aria-expanded of the chevrons in line with the panels (screen readers)
function jqSyncTogglers() {
  document.querySelectorAll('.toggler[data-toggle]').forEach(function(t) {
    var p = document.getElementById(t.getAttribute('data-toggle'));
    if (p) t.setAttribute('aria-expanded', p.classList.contains('collapsed') ? 'false' : 'true');
  });
}
// collapsed = true / false, or undefined to toggle
function jqSetPanel(id, collapsed) {
  var p = document.getElementById(id);
  if (!p) return;
  if (jqShowView(id)) return;   // narrow window: a view, not a fold (js/20-narrow-view.js)
  p.classList.toggle('collapsed', collapsed);
  // Shiny does not render an output while it is hidden (a panel collapsed at
  // the start: code matrix, summary grid, all codings) and only learns of a
  // change in visibility from a "shown" / "hidden" event -- without it the
  // opened panel stayed empty.
  $(p).trigger(p.classList.contains('collapsed') ? 'hidden' : 'shown');
  jqSyncTogglers();
  if (window.jellyqdaSaveLayout) window.jellyqdaSaveLayout();   // also redraws the height handles
}
// open a panel if it is collapsed (e.g. "All Codings" after a click on a code)
function jqOpenPanel(id) {
  if (jqShowView(id)) return;   // narrow window (js/20-narrow-view.js)
  var p = document.getElementById(id);
  if (p && p.classList.contains('collapsed')) jqSetPanel(id, false);
}

// toolbar button or chevron
$(document).on('click', '[data-toggle]', function(e) {
  e.stopPropagation();
  jqSetPanel($(this).attr('data-toggle'));
});
$(document).on('keydown', '.toggler[data-toggle]', function(e) {
  if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); jqSetPanel($(this).attr('data-toggle')); }
});
// click on the header itself
$(document).on('click', '.panelhead', function(e) {
  if (e.target.closest('[data-toggle], button, a, input, select, textarea, label, .zoombtns')) return;
  var p = this.closest('.panel');
  if (p && p.id) jqSetPanel(p.id);
});
// the server opens a panel (R/app_server_codes.R: click on a code)
Shiny.addCustomMessageHandler('jellyqdaOpenPanel', function(id) { jqOpenPanel(id); });

// Toggle dark mode (Bootstrap 5.3 color mode + overrides in css/07-dark-mode.css)
$(document).on('click', '[data-dark]', function(e) {
  e.preventDefault();
  var dark = document.documentElement.getAttribute('data-bs-theme') === 'dark';
  document.documentElement.setAttribute('data-bs-theme', dark ? 'light' : 'dark');
  try { localStorage.setItem('jellyqda_dark', dark ? '0' : '1'); } catch (err) {}
  jqDiveLabel();
});

// The dark mode button is a little jellyfish (since 0.11.0, same as in
// jellyqda drift & play): it dives in dark mode and surfaces in light mode.
// The animation is pure CSS (css/05-toolbar.css, css/07-dark-mode.css);
// here only the tooltip, the screen reader label and aria-pressed follow
// the current theme. Also called on page load (js/11-page-load.js).
function jqDiveLabel() {
  var dark = document.documentElement.getAttribute('data-bs-theme') === 'dark';
  var t = dark ? jqT('Auftauchen: Dark Mode ausschalten') : jqT('Abtauchen: Dark Mode einschalten');
  $('[data-dark]').attr({ title: t, 'aria-label': t, 'aria-pressed': dark ? 'true' : 'false' });
}

// Font size in the document browser (A-/A+): via the CSS variable --jqzoom,
// so it survives every re-rendering of the document.
function applyZoom(z) {
  z = Math.min(1.6, Math.max(0.7, z));   // limits: 70 % to 160 %
  document.documentElement.style.setProperty('--jqzoom', z);
  try { localStorage.setItem('jellyqda_zoom', String(z)); } catch (err) {}
}
$(document).on('click', '[data-zoom]', function(e) {
  e.preventDefault();
  var cur = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--jqzoom')) || 1;
  applyZoom(cur + parseFloat($(this).attr('data-zoom')));
});

// help dialog (shown by the server as modalDialog)
$(document).on('click', '[data-help]', function(e) {
  e.preventDefault();
  Shiny.setInputValue('help_btn', Date.now(), {priority: 'event'});
});

// quit the app (the server exports, makes a backup and stops)
$(document).on('click', '[data-closeapp]', function(e) {
  if (confirm(jqT('jellyqda beenden? Arbeit wird gespeichert (Export + Backup).'))) {
    jqSendTypedTexts();   // section 21: the server saves what is being typed first (EN-50)
    Shiny.setInputValue('close_app', Date.now(), {priority: 'event'});
  }
});
