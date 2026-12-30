/* jellyqda app -- browser logic, part 9 of 21: Tables: click a cell -> show segments for (code x document)
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   9. Tables: click a cell -> show segments for (code x document)
   -------------------------------------------------------------------------- */

// Code-Matrix
$(document).on('click', '.mxcell', function() {
  Shiny.setInputValue('mx_cell', {
    code: parseInt($(this).attr('data-mxcode')),
    source: parseInt($(this).attr('data-mxsrc'))
  }, {priority: 'event'});
});

// Summary Grid
$(document).on('click', '.sumcell', function() {
  Shiny.setInputValue('sum_cell', {
    code: parseInt($(this).attr('data-sumcode')),
    source: parseInt($(this).attr('data-sumsrc'))
  }, {priority: 'event'});
});

// ---- The same with the keyboard (OT-12) -------------------------------------
// Tab reaches one cell of a table, the arrow keys go to the next one, Enter and
// space are a click.
var JQ_CELLS = '.sumcell, .mxcell:not(.nolink)';
$(document).on('keydown', JQ_CELLS, function(e) {
  if (e.ctrlKey || e.altKey || e.metaKey || e.shiftKey) return;
  if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); this.click(); return; }
  var step = {ArrowLeft: [0, -1], ArrowRight: [0, 1], ArrowUp: [-1, 0], ArrowDown: [1, 0]}[e.key];
  if (!step) return;
  e.preventDefault();
  var next = jqNextCell(this, step);
  if (next) next.focus();
});
// In: a cell, [rows, columns] to go. Out: the next cell that is shown, or null.
function jqNextCell(cell, step) {
  var row = cell.parentElement, column = cell.cellIndex + step[1];
  do {
    if (step[0]) row = step[0] > 0 ? row.nextElementSibling : row.previousElementSibling;
    if (!row) return null;
  } while (!row.offsetParent);   // rows of folded subcodes
  var next = row.cells[column];
  return next && next.matches(JQ_CELLS) ? next : null;
}
// the cell with the focus is the one that Tab comes back to
$(document).on('focusin', JQ_CELLS, function() {
  this.closest('table').querySelectorAll('td[tabindex="0"]').forEach(function(cell) { cell.tabIndex = -1; });
  this.tabIndex = 0;
});
