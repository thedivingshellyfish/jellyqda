// Join the bloom / Tauch mit ein: thank-you lines, share buttons, hashtags.
// Nothing is stored and nothing is loaded from other servers: the share
// buttons are plain links that open in a new tab. Texts come from data-*
// attributes in the page, so English and German share this file.
(function () {
  // 1. thank-you: any action in a badge card shows its thank-you line and
  //    highlights the badge downloads (on a new tab the page stays open)
  [].forEach.call(document.querySelectorAll("[data-thanks]"), function (el) {
    el.addEventListener("click", function () {
      var card = el.closest(".bcard");
      if (!card) return;
      card.classList.add("thanked");
      var t = card.querySelector(".thanks");
      if (t) t.hidden = false;
    });
  });
  // e-mail box in the feedback card: real address only in the browser
  var mb = document.querySelector(".mailbox");
  if (mb) {
    var addr = mb.dataset.user + "@" + mb.dataset.domain;
    document.getElementById("mailaddr").textContent = addr;
    var ml = mb.querySelector("[data-mailto]");
    ml.href = "mailto:" + addr + "?subject=" + encodeURIComponent(mb.dataset.subject);
    ml.hidden = false;
  }
  // the "Promotion" role links to the share card in the same page
  var shareCard = document.getElementById("share");

  // 2. share card
  var box = document.querySelector(".sharebox");
  if (!box) return;
  var area = document.getElementById("sharetext");
  var hint = box.querySelector(".sharehint");
  var inst = document.getElementById("mastoinst");
  function text() { return area.value.trim(); }
  function say(msg, err) { hint.textContent = msg; hint.classList.toggle("err", !!err); }
  function copy(then) {
    function done() { if (then) then(); }
    if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text()).then(done, function () { area.select(); done(); });
    else { area.select(); try { document.execCommand("copy"); } catch (e) {} done(); }
  }
  function host(v) {
    // accepts "mastodon.social", "https://chaos.social/@me" or "@me@chaos.social"
    v = (v || "").trim().replace(/^https?:\/\//i, "").split("/")[0];
    if (v.indexOf("@") >= 0) v = v.split("@").pop();
    return /^[a-z0-9.-]+\.[a-z]{2,}$/i.test(v) ? v.toLowerCase() : "";
  }
  // keep the plain-link hrefs in step with the edited text (Bluesky)
  function refresh() {
    var enc = encodeURIComponent(text());
    box.querySelector('[data-share="bluesky"]').href = "https://bsky.app/intent/compose?text=" + enc;
    var h = host(inst.value) || "mastodon.social";
    box.querySelector('[data-share="mastodon"]').href = "https://" + h + "/share?text=" + enc;
  }
  area.addEventListener("input", refresh);
  inst.addEventListener("input", refresh);

  box.querySelector('[data-share="mastodon"]').addEventListener("click", function (e) {
    if (!host(inst.value)) {
      e.preventDefault(); e.stopImmediatePropagation();
      say(box.dataset.mastoErr, true); inst.focus();
    } else say("");
  }, true);
  box.querySelector('[data-share="linkedin"]').addEventListener("click", function () {
    copy(); say(box.dataset.liHint);   // LinkedIn takes only the link; the text goes via the clipboard
  });
  box.querySelector('[data-share="bluesky"]').addEventListener("click", function () { say(""); });
  var copyBtn = box.querySelector('[data-share="copy"]'), copyLabel = copyBtn.querySelector("span"), copyText = copyLabel.textContent;
  copyBtn.addEventListener("click", function () {
    copy(function () {
      copyLabel.textContent = box.dataset.copied; say(box.dataset.copyHint);
      setTimeout(function () { copyLabel.textContent = copyText; }, 1800);
    });
  });
  // "More …": the system share sheet (phones, some desktop browsers)
  var more = box.querySelector('[data-share="more"]');
  if (navigator.share) {
    more.hidden = false;
    more.addEventListener("click", function () {
      navigator.share({ text: text() }).catch(function () {});
    });
  }

  // 3. hashtag chips: toggle a tag at the end of the text
  [].forEach.call(document.querySelectorAll(".tag"), function (b) {
    b.addEventListener("click", function () {
      var tag = b.textContent, v = area.value;
      var re = new RegExp("[ \\t]?" + tag.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "(?![\\w])", "i");
      if (re.test(v)) { area.value = v.replace(re, "").replace(/[ \t]+$/gm, "").replace(/^[ \t]+/gm, ""); b.setAttribute("aria-pressed", "false"); }
      else { area.value = v.replace(/\s*$/, "") + " " + tag; b.setAttribute("aria-pressed", "true"); }
      refresh();
    });
  });
  if (shareCard) refresh();
})();
