<!--
Ankündigung über dem Hero der deutschen Startseite (/jellyqda/de/).

Den Text unter diesen Kommentar in Markdown schreiben. Beim Bauen der
Website (bei jedem Push auf main) prüft Hugo diese Datei
(website/layouts/_partials/home/announcement.html): Steht außerhalb dieses Kommentars Text, erscheint er als Kasten
über dem Hero; steht nichts da, erscheint nichts. Immer zusammen mit
website/announcements/update-en.md (englische Seite) ändern.

Beispiel zum Kopieren unter diesen Kommentar (nur der Text zwischen den Linien):

-----
**Neue Version 0.12.0 (DATUM).** Bitte jellyqda aktualisieren:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
-----
-->
**Neue Entwicklungsversion 0.11.0.9019 (23. Dezember 2026)** mit einer
wichtigen Korrektur: Beim Pseudonymisieren konnten Namen stehen bleiben, die über
einen Zeilenumbruch laufen (oft in PDFs) oder im Dateinamen stehen. **Wer Namen
beim Import ersetzt, bitte aktualisieren** und in vorhandenen Projekten nach
Namensteilen suchen (nur „Schmidt“) und die Dokumentnamen ansehen. 0.11.0 liegt bei CRAN zur Prüfung. So geht das Update:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
