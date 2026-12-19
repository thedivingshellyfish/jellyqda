// jellyqda 404 page :: theme-early.js -- built into the head of layouts/404.html (not loaded as a file:
// the page must work at any wrong address). Sets the colour scheme chosen on the website (main.js, key
// "jellyqda_landing_theme") before the page is drawn, so it does not flash light while loading.
(function () { try { var s = localStorage.getItem("jellyqda_landing_theme"); if (s) document.documentElement.setAttribute("data-theme", s); } catch (e) {} })();
