// jellyqda start page :: install.js -- the install guide per operating
// system (section #install). Shared by / and /de/ (layouts/_partials/home/
// install.html, commands in data/install.yaml); styles: scss/install.scss.
//   * tabs for the system (Linux, macOS, Windows, FreeBSD) and, for Linux,
//     the distribution; arrow keys move between tabs (WAI-ARIA tabs pattern)
//   * preselects the visitor's system from the browser (best guess; Linux
//     distributions only where the browser names them, else Debian)
//   * deep links: #install-fedora, #install-windows ... open that tab
//   * a copy button on every command block
//   * video guides (macOS, Windows): the link .vidbtn opens the video in a
//     pop-up (<dialog>). Video and poster are only set on click, so nothing
//     is downloaded before that; closing stops the download. Without
//     JavaScript the link simply opens the MP4 file.
// Without JavaScript nothing breaks: all systems are listed one below the
// other (the tabs are only shown once the class "js" is set here).
(function () {
  var sec = document.getElementById("install");
  if (!sec) return;
  sec.classList.add("js");

  // generic tab group: buttons [attr] select the panels with the same [attr] value
  function tabs(list, panels, attr) {
    var btns = [].slice.call(list.querySelectorAll("button[" + attr + "]"));
    function select(key, focus) {
      btns.forEach(function (b) {
        var on = b.getAttribute(attr) === key;
        b.setAttribute("aria-selected", on ? "true" : "false");
        b.tabIndex = on ? 0 : -1;
        if (on && focus) b.focus();
      });
      panels.forEach(function (p) { p.hidden = p.getAttribute(attr) !== key; });
    }
    btns.forEach(function (b, i) {
      b.addEventListener("click", function () { select(b.getAttribute(attr)); });
      b.addEventListener("keydown", function (e) {
        var d = e.key === "ArrowRight" ? 1 : e.key === "ArrowLeft" ? -1 : 0;
        if (e.key === "Home") d = -i; else if (e.key === "End") d = btns.length - 1 - i;
        if (!d) return;
        e.preventDefault();
        select(btns[(i + d + btns.length) % btns.length].getAttribute(attr), true);
      });
    });
    return select;
  }

  var selectOs = tabs(sec.querySelector(".ostabs"), [].slice.call(sec.querySelectorAll(".ospanel")), "data-os");
  var selectDistro = tabs(sec.querySelector(".distrotabs"), [].slice.call(sec.querySelectorAll(".distro")), "data-distro");

  // best guess of the visitor's system (only a preselection, every tab stays one click away)
  var ua = (navigator.userAgent || "") + " " + ((navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || "");
  var os = /Win/i.test(ua) ? "windows" : /FreeBSD/i.test(ua) ? "freebsd" :
           /Mac|iPhone|iPad/i.test(ua) ? "macos" : /Linux|X11|CrOS/i.test(ua) ? "linux" : "windows";
  var distro = /Ubuntu/i.test(ua) ? "ubuntu" : /Fedora/i.test(ua) ? "fedora" : /SUSE/i.test(ua) ? "opensuse" : "debian";

  // deep link #install-<system or distribution> wins over the guess
  var m = location.hash.match(/^#install-([a-z]+)$/);
  if (m) {
    if (sec.querySelector('.distrotabs [data-distro="' + m[1] + '"]')) { os = "linux"; distro = m[1]; }
    else if (sec.querySelector('.ostabs [data-os="' + m[1] + '"]')) os = m[1];
    sec.scrollIntoView();
  }
  selectOs(os); selectDistro(distro);

  // copy buttons on all command blocks
  var label = sec.getAttribute("data-copy") || "Copy", done = sec.getAttribute("data-copied") || "Copied";
  var icon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/></svg>';
  var tick = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>';
  [].forEach.call(sec.querySelectorAll("pre.cmd"), function (pre) {
    var box = document.createElement("div"); box.className = "cmdbox";
    pre.parentNode.insertBefore(box, pre); box.appendChild(pre);
    var b = document.createElement("button");
    b.type = "button"; b.className = "cmdcopy"; b.title = label; b.setAttribute("aria-label", label); b.innerHTML = icon;
    box.appendChild(b);
    b.addEventListener("click", function () {
      function ok() {
        b.classList.add("ok"); b.innerHTML = tick; b.title = done;
        setTimeout(function () { b.classList.remove("ok"); b.innerHTML = icon; b.title = label; }, 1600);
      }
      function fallback() { var r = document.createRange(); r.selectNodeContents(pre); var s = getSelection(); s.removeAllRanges(); s.addRange(r); }
      if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(pre.textContent).then(ok, fallback); else fallback();
    });
  });

  // video guides in a pop-up
  var vids = sec.querySelectorAll("a.vidbtn");
  if (vids.length && window.HTMLDialogElement) {
    var dlg = document.createElement("dialog");
    dlg.className = "viddlg";
    var close = document.createElement("button");
    close.type = "button"; close.className = "vidclose";
    close.setAttribute("aria-label", sec.getAttribute("data-close") || "Close");
    close.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>';
    var video = document.createElement("video");
    video.controls = true; video.preload = "none"; video.playsInline = true;
    dlg.appendChild(close); dlg.appendChild(video);
    document.body.appendChild(dlg);
    close.addEventListener("click", function () { dlg.close(); });
    // a click on the dark backdrop (outside the box) closes too
    dlg.addEventListener("click", function (e) { if (e.target === dlg) dlg.close(); });
    dlg.addEventListener("close", function () {
      video.pause(); video.removeAttribute("src"); video.load();
    });
    [].forEach.call(vids, function (a) {
      a.addEventListener("click", function (e) {
        e.preventDefault();
        dlg.setAttribute("aria-label", a.textContent);
        video.poster = a.getAttribute("data-poster") || "";
        video.src = a.getAttribute("href");
        dlg.showModal();
        var p = video.play();
        if (p && p.catch) p.catch(function () {});
      });
    });
  }
})();
