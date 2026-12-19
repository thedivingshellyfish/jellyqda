/* jellyqda app -- browser logic, part 1 of 19: Helper functions
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   1. Helper functions
   -------------------------------------------------------------------------- */

// Translation of UI texts: the server puts the English catalogue into
// window.jqI18n when the UI language is English (R/i18n.R). German is the
// source language, so without a catalogue the German text is shown.
function jqT(s) {
  var d = window.jqI18n;
  return (d && Object.prototype.hasOwnProperty.call(d, s)) ? d[s] : s;
}
// jqT + placeholders {0}, {1}, ... (word order may differ between languages)
function jqF(s, args) {
  return jqT(s).replace(/\{(\d+)\}/g, function(m, i) { return args[+i]; });
}

// Character counting in Unicode code points, as R does (nchar(type =
// "chars")). JavaScript's .length counts UTF-16 code units, so an emoji or
// another character outside the Basic Multilingual Plane counts as 2 there
// but as 1 in R -- every such character before a selection would shift the
// stored coding by one. All offsets sent to / received from the server go
// through these two helpers.
function jqCpLen(s) {
  var m = s.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]/g);
  return s.length - (m ? m.length : 0);
}
// UTF-16 index in `s` of code point position `cp` (clamped to s.length).
function jqCpToUnit(s, cp) {
  var i = 0;
  while (cp > 0 && i < s.length) {
    var c = s.charCodeAt(i);
    i += (c >= 0xD800 && c <= 0xDBFF && i + 1 < s.length) ? 2 : 1;
    cp--;
  }
  return i;
}

// Absolute 0-based character offset of the position (node, offset) within
// #doc. Trick: build a range from the start of #doc to the position and
// measure its text length. Works because #doc contains exactly the frozen
// text (segment badges are CSS pseudo-elements, no DOM text).
function absOffset(doc, node, offset) {
  try {
    var r = document.createRange();
    r.selectNodeContents(doc);
    r.setEnd(node, offset);
    return jqCpLen(r.toString());
  } catch (e) { return null; }
}

// true while text is selected (e.g. right after a mouse selection). A
// following 'click' event must then do nothing, otherwise the selection would
// be overwritten (see section 3).
function hasTextSelection() {
  var s = window.getSelection();
  return !!(s && !s.isCollapsed && s.toString().length > 0);
}

// Scroll to a character position in #doc: walk the text nodes in order
// until the position is reached.
// in: doc (the #doc element), pos (character position, code points);
// out: true if the position was found and scrolled to, else false
function scrollToChar(doc, pos) {
  var walker = document.createTreeWalker(doc, NodeFilter.SHOW_TEXT, null);
  var node, charsBefore = 0;
  while ((node = walker.nextNode())) {
    var nodeLength = jqCpLen(node.nodeValue);   // code points, like R (see jqCpLen)
    if (charsBefore + nodeLength >= pos) {
      scrollToCharInNode(doc, node, Math.max(0, pos - charsBefore));
      return true;
    }
    charsBefore += nodeLength;
  }
  return false;
}

// Scroll so that one character of a text node is in the middle of the
// scrollable ancestor of #doc. A Range has no scrollIntoView (that was a bug:
// "r.scrollIntoView is not a function", jumping to search hits did not
// scroll), so the place is measured and the ancestor scrolled.
// in: doc (#doc), node (text node), offset (code points into the node)
function scrollToCharInNode(doc, node, offset) {
  var range = document.createRange();
  range.setStart(node, jqCpToUnit(node.nodeValue, offset));
  range.setEnd(node, jqCpToUnit(node.nodeValue, offset + 1));
  var rect = range.getBoundingClientRect();
  var scroller = scrollableAncestor(doc);
  if (scroller) {
    var scrollerRect = scroller.getBoundingClientRect();
    scroller.scrollTo({top: scroller.scrollTop + rect.top - scrollerRect.top - scroller.clientHeight / 2,
                       behavior: 'smooth'});
  } else {
    node.parentElement.scrollIntoView({behavior: 'smooth', block: 'center'});
  }
}

// First ancestor of an element that scrolls vertically (overflow-y auto or
// scroll, with more content than room). in: element; out: that ancestor, or
// null when there is none below <body>
function scrollableAncestor(element) {
  var candidate = element.parentElement;
  while (candidate && candidate !== document.body) {
    var overflowY = getComputedStyle(candidate).overflowY;
    if ((overflowY === 'auto' || overflowY === 'scroll') && candidate.scrollHeight > candidate.clientHeight) {
      return candidate;
    }
    candidate = candidate.parentElement;
  }
  return null;
}
