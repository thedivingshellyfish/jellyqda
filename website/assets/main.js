// jellyqda landing page: theme toggle (the diving jellyfish), sticky header,
// copy buttons of single command lines (hero, demo card).
// Shared by /index.html and /de/index.html. Install guide: install.js,
// feature gallery: gallery.js.
(function () {
  var root = document.documentElement, KEY = "jellyqda_landing_theme";
  var de = (root.lang || "").indexOf("de") === 0;
  function stored() { try { return localStorage.getItem(KEY); } catch (e) { return null; } }
  function current() {
    return root.getAttribute("data-theme") ||
      (window.matchMedia && matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");
  }
  var s = stored(); if (s) root.setAttribute("data-theme", s);

  // Theme button = jellyfish (as in jellyqda drift & play and in the app):
  // class "down" lets it dive (dark), without it the jellyfish surfaces
  // (light); the animation itself is CSS (.divebtn in style.css). Every
  // .divebtn on the page follows.
  var toggle = document.getElementById("themeToggle");
  function showTheme() {
    var dark = current() === "dark";
    [].forEach.call(document.querySelectorAll(".divebtn"), function (b) { b.classList.toggle("down", dark); });
    var t = dark ? (de ? "Auftauchen: helles Design" : "Surface: light theme")
                 : (de ? "Abtauchen: dunkles Design" : "Dive: dark theme");
    toggle.title = t; toggle.setAttribute("aria-label", t);
    toggle.setAttribute("aria-pressed", dark ? "true" : "false");
    // browser bar follows the chosen theme (index.html sets it by system setting)
    [].forEach.call(document.querySelectorAll('meta[name="theme-color"]'), function (m) { m.setAttribute("content", dark ? "#0f141c" : "#f6f8fb"); });
  }
  toggle.addEventListener("click", function () {
    var next = current() === "dark" ? "light" : "dark";
    root.setAttribute("data-theme", next);
    try { localStorage.setItem(KEY, next); } catch (e) {}
    showTheme();
  });
  // follow the system setting while the visitor has not chosen one here
  try { matchMedia("(prefers-color-scheme: dark)").addEventListener("change", showTheme); } catch (e) {}
  showTheme();

  var hdr = document.getElementById("hdr");
  addEventListener("scroll", function () { hdr.classList.toggle("scrolled", scrollY > 8); }, { passive: true });

  // copy buttons next to a single command line: the hero install line and
  // the r-universe line on the demo card (data-target = id of the <pre>)
  [].forEach.call(document.querySelectorAll("button.copy[data-target]"), function (btn) {
    var label = btn.querySelector("span"), pre = document.getElementById(btn.dataset.target);
    if (!pre) return;
    btn.addEventListener("click", function () {
      var text = pre.textContent.replace(/^>\s*/, "");
      function ok() { btn.classList.add("ok"); label.textContent = btn.dataset.copied; setTimeout(function () { btn.classList.remove("ok"); label.textContent = btn.dataset.copy; }, 1800); }
      function fallback() { var r = document.createRange(); r.selectNodeContents(pre); var sel = getSelection(); sel.removeAllRanges(); sel.addRange(r); }
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text).then(ok, fallback); else fallback();
    });
  });

  // e-mail addresses written as data-mail-user / data-mail-domain (impressum):
  // the page source only holds "name {@} domain", the real address is put
  // together here, so simple address harvesters miss it
  [].forEach.call(document.querySelectorAll("[data-mail-user]"), function (el) {
    var addr = el.getAttribute("data-mail-user") + "@" + el.getAttribute("data-mail-domain");
    el.textContent = addr;
    if (el.tagName === "A") el.href = "mailto:" + addr;
  });

})();
