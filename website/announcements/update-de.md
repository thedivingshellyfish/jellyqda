<!--
Ankündigung über dem Hero der deutschen Startseite (/jellyqda/de/).

Den Text unter diesen Kommentar in Markdown schreiben. Beim Bauen der
Website (bei jedem Push auf main) prüft Hugo diese Datei
(website/layouts/_partials/home/announcement.html): Steht außerhalb dieses Kommentars Text, erscheint er als Kasten
über dem Hero; steht nichts da, erscheint nichts. Immer zusammen mit
website/announcements/update-en.md (englische Seite) ändern.

Beispiel zum Kopieren unter diesen Kommentar (nur der Text zwischen den Linien):

-----
**Neue Version 0.11.1 (5. Dezember 2026).** Bitte jellyqda aktualisieren:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
-----
-->
**Neue Entwicklungsversion 0.11.0.9013 (19. Dezember 2026)** mit den Korrekturen
aus Stresstest und Audit (u. a. klare Meldungen bei falschen Eingaben, keine leeren
Rückgängig-Schritte mehr, beim Zusammenführen von Codes gehen in älteren Projekten
keine Memos verloren, ein Memo zu einer schon codierten Stelle geht nicht mehr verloren); 0.11.0 liegt bei CRAN zur Prüfung. Bitte jellyqda aktualisieren:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
