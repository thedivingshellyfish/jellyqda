// jellyqda 404 page :: lost.js -- built into layouts/404.html (not loaded
// as a file: the page must work at any wrong address).
//   * the big jellyfish says things from data/lost.yaml (German for German
//     visitors), a new one every few seconds or on "Another one"
//   * five jellyfish of the family swim around the mouse pointer (or the
//     finger); without a pointer they drift through the page. They swim
//     like jellyfish: a push with the bell, then they glide and slow down.
//     A click on one opens its tool.
//   * reduced motion: nothing moves, the jellyfish rest below the card.
(function () {
  var de = /\/de\//.test(location.pathname) || /\/de\//.test(document.referrer) ||
    ((navigator.languages && navigator.languages[0]) || navigator.language || "").slice(0, 2) === "de";
  var still = window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches;

  // ---- sayings ------------------------------------------------------------
  var all = {};
  try { all = JSON.parse(document.getElementById("quips").textContent); } catch (e) {}
  var quips = (de ? all.de : all.en) || [];
  var quip = document.querySelector(".quip"), more = document.querySelector(".more");
  var order = quips.map(function (_, i) { return i; }).sort(function () { return Math.random() - .5; });
  var k = 0, timer = null;
  function say() {
    if (!quips.length) return;
    quip.classList.add("fade");
    setTimeout(function () { quip.innerHTML = quips[order[k++ % order.length]]; quip.classList.remove("fade"); }, still ? 0 : 250);
    clearTimeout(timer); timer = setTimeout(say, 7000);
  }
  if (de) {
    document.documentElement.lang = "de";
    more.textContent = "Noch einer →";
    document.querySelector(".hint").textContent = "Psst: Die Quallen folgen deinem Zeiger – ein Klick bringt dich zu ihrem Tool.";
    // the buttons: German start page first, English as the second choice
    var home = document.getElementById("home"), other = document.getElementById("other");
    var root = home.getAttribute("href");
    home.href = other.getAttribute("href"); home.textContent = "Zurück zu jellyqda";
    other.href = root; other.textContent = "English start page"; other.lang = "en";
    document.getElementById("fam").textContent = "Die Familie:";
  }
  more.hidden = false;
  more.addEventListener("click", say);
  say();
  if (still) return;

  // ---- swarm --------------------------------------------------------------
  var swarm = document.querySelector(".swarm");
  var els = [].slice.call(swarm.querySelectorAll(".jelly"));
  swarm.classList.remove("still");
  document.querySelector(".hint").hidden = false;
  var W = innerWidth, H = innerHeight;
  var cardEl = document.querySelector(".card"), card = cardEl.getBoundingClientRect();
  addEventListener("resize", function () { W = innerWidth; H = innerHeight; card = cardEl.getBoundingClientRect(); });
  addEventListener("scroll", function () { card = cardEl.getBoundingClientRect(); }, { passive: true });
  function onCard() { return ptr.x > card.left && ptr.x < card.right && ptr.y > card.top && ptr.y < card.bottom; }

  var ptr = { x: W / 2, y: H / 2, seen: -1e9 };
  function move(e) { ptr.x = e.clientX; ptr.y = e.clientY; ptr.seen = performance.now(); }
  addEventListener("pointermove", move, { passive: true });
  addEventListener("pointerdown", move, { passive: true });

  var jellies = els.map(function (el, i) {
    var big = el.classList.contains("big");
    return {
      el: el, body: el.querySelector(".body"), i: i,
      w: big ? 58 : 46, h: big ? 72 : 58,
      x: Math.random() * W, y: H + 40 + Math.random() * 120,   // they rise from below
      vx: 0, vy: -60, angle: 0,
      phase: Math.random(), rate: 0.75 + Math.random() * 0.35 + (big ? -0.1 : 0),
      radius: big ? 70 : 95 + i * 22, spin: (i % 2 ? 1 : -1) * (0.35 + i * 0.05)
    };
  });

  var last = performance.now(), t = 0;
  function frame(now) {
    var dt = Math.min(0.05, (now - last) / 1000); last = now; t += dt;
    var follow = now - ptr.seen < 4000;
    jellies.forEach(function (j, n) {
      // where it wants to be: a circle around the pointer, or a slow drift
      var a = t * j.spin + n * 1.2566, tx, ty;
      if (follow && onCard()) {
        // pointer on the card: gather on its rim, next to the pointer, so they stay visible
        var cx = card.left + card.width / 2, cy = card.top + card.height / 2;
        var rx = card.width / 2 + 34, ry = card.height / 2 + 30;
        var pa = Math.atan2((ptr.y - cy) / ry, (ptr.x - cx) / rx) + (n - 2) * 0.32 + Math.sin(t * 0.8 + n) * 0.08;
        tx = cx + Math.cos(pa) * rx; ty = cy + Math.sin(pa) * ry;
      } else if (follow) { tx = ptr.x + Math.cos(a) * j.radius; ty = ptr.y + Math.sin(a) * j.radius * 0.8; }
      else { tx = W / 2 + Math.sin(t * 0.11 + n * 1.7) * W * 0.4; ty = H / 2 + Math.sin(t * 0.15 + n * 2.3) * H * 0.36; }
      // keep a little distance from each other
      jellies.forEach(function (o) {
        if (o === j) return;
        var dx = j.x - o.x, dy = j.y - o.y, d2 = dx * dx + dy * dy;
        if (d2 < 3600 && d2 > 0.01) { var f = (3600 - d2) / 3600 * 220 * dt / Math.sqrt(d2); j.vx += dx * f; j.vy += dy * f; }
      });
      // a push with the bell once per cycle, then gliding
      j.phase += dt * j.rate;
      if (j.phase >= 1) {
        j.phase -= 1;
        var dx = tx - j.x, dy = ty - j.y, d = Math.sqrt(dx * dx + dy * dy) || 1;
        var push = Math.min(320, 40 + d * 1.1);
        j.vx += dx / d * push; j.vy += dy / d * push;
      }
      var drag = Math.exp(-1.7 * dt);
      j.vx *= drag; j.vy *= drag;
      j.vy += 6 * dt;                                   // they sink a little while gliding
      j.x += j.vx * dt; j.y += j.vy * dt;
      // bell first: turn towards the direction of travel, gently
      var sp = Math.sqrt(j.vx * j.vx + j.vy * j.vy);
      if (sp > 25) {
        var want = Math.atan2(j.vy, j.vx) * 180 / Math.PI + 90, diff = ((want - j.angle + 540) % 360) - 180;
        j.angle += diff * Math.min(1, dt * 3);
      }
      // the bell contracts at the push and relaxes while gliding
      var p = j.phase, squeeze = p < 0.18 ? Math.sin(p / 0.18 * Math.PI) : 0;
      var sy = 1 - 0.16 * squeeze, sx = 1 + 0.1 * squeeze;
      j.el.style.transform = "translate(" + (j.x - j.w / 2).toFixed(1) + "px," + (j.y - j.h / 2).toFixed(1) + "px)";
      j.body.style.transform = "rotate(" + j.angle.toFixed(1) + "deg) scale(" + sx.toFixed(3) + "," + sy.toFixed(3) + ")";
    });
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
})();
