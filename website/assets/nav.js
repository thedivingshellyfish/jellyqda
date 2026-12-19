// jellyqda website :: nav.js -- menu button for narrow screens.
// Below 1080px ($menu-collapse in scss/_responsive.scss) the header menu
// is hidden (no room next to logo and buttons). This adds a menu button
// (.navtoggle) at the end of the header buttons that opens the same menu as
// a panel below the header. Closes on a link, on Escape, on a click outside
// and when the screen gets wide again.
// Used by every page, the code map and the wiki. Without JavaScript the
// footer still has every link.
// The menu icon comes from the sprite icons.svg next to this file.
(function () {
  // In: name of a symbol in icons.svg (next to this script). Out: the HTML of that icon.
  var sprite = new URL("icons.svg", document.currentScript.src).href;
  function icon(name) {
    return '<svg viewBox="0 0 24 24" aria-hidden="true"><use href="' + sprite + "#" + name + '"></use></svg>';
  }
  var bar = document.querySelector("#hdr .nav"), nav = bar && bar.querySelector("nav");
  if (!nav) return;
  var de = (document.documentElement.lang || "").slice(0, 2) === "de";
  if (!nav.id) nav.id = "mainnav";
  var b = document.createElement("button");
  b.type = "button";
  b.className = "pillbtn navtoggle";
  b.setAttribute("aria-controls", nav.id);
  b.setAttribute("aria-expanded", "false");
  b.setAttribute("aria-label", de ? "Menü" : "Menu");
  b.innerHTML = icon("menu");
  (bar.querySelector(".tools") || bar).appendChild(b);

  function set(open) {
    bar.classList.toggle("open", open);
    b.setAttribute("aria-expanded", open ? "true" : "false");
  }
  b.addEventListener("click", function () { set(!bar.classList.contains("open")); });
  nav.addEventListener("click", function (e) { if (e.target.closest("a")) set(false); });
  document.addEventListener("click", function (e) { if (!bar.contains(e.target)) set(false); });
  document.addEventListener("keydown", function (e) {
    if (e.key === "Escape" && bar.classList.contains("open")) { set(false); b.focus(); }
  });
  // wide again (the button is hidden by CSS): close, so the panel does not linger
  addEventListener("resize", function () {
    if (bar.classList.contains("open") && getComputedStyle(b).display === "none") set(false);
  });
})();
