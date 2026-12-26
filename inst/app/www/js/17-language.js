/* jellyqda app -- browser logic, part 17 of 21: Language (EN/DE)
   All js/*.js files are joined in name order into one
   <script> tag by .jellyqda_assets() (R/app.R). Overview: ../README.md */

/* --------------------------------------------------------------------------
   17. Language (EN/DE)
   The EN/DE button links to "?lang=xx"; the choice is remembered in the
   browser and applied again when the app is opened without "?lang=".
   The page is loaded again: the server first saves what is being typed
   (-> input$switch_lang) and answers with jellyqdaLanguage.
   -------------------------------------------------------------------------- */
$(document).on('click', '[data-setlang]', function(e) {
  var lang = this.getAttribute('data-setlang');
  try { localStorage.setItem('jellyqda_lang', lang); } catch (e) {}
  // a new tab, or the app has stopped: the plain link
  if (e.ctrlKey || e.metaKey || e.shiftKey || e.altKey || !Shiny.shinyapp || !Shiny.shinyapp.isConnected()) return;
  e.preventDefault();
  jqSendTypedTexts();   // section 21
  Shiny.setInputValue('switch_lang', lang, {priority: 'event'});
});
Shiny.addCustomMessageHandler('jellyqdaLanguage', function(lang) { window.location.href = '?lang=' + lang; });
(function() {
  try {
    var want = localStorage.getItem('jellyqda_lang');
    var has = /[?&]lang=/.test(window.location.search);
    if (want && !has && want !== window.jqLang) {
      window.location.replace(window.location.pathname + '?lang=' + want);
    }
  } catch (e) {}
})();

// The progress bar of a file field: shiny writes these two texts in English only (F-29)
var jqUploadTexts = {'Finishing upload': 'Hochladen wird abgeschlossen', 'Upload complete': 'Datei geladen'};
$(document).on('change', 'input[type=file]', function() {
  var bar = document.querySelector('#' + CSS.escape(this.id) + '_progress .progress-bar');
  if (!bar || bar.jqWatched) return;
  bar.jqWatched = true;
  new MutationObserver(function() {
    var german = jqUploadTexts[bar.textContent];
    if (german && jqT(german) !== bar.textContent) bar.textContent = jqT(german);
  }).observe(bar, {childList: true});
});
