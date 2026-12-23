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
**Neue Entwicklungsversion 0.11.0.9025 (23. Dezember 2026)** mit wichtigen
Korrekturen: Backups bleiben auch dann heil, wenn ein zweites Fenster gerade
speichert, und keins überschreibt mehr ein anderes. Seit 0.11.0.9024: Ein gescheitertes Backup verdrängt kein gutes mehr, und eine Umfrage,
die du nochmal mit Zuordnungsliste importierst, legt niemanden doppelt an. Seit
0.11.0.9022 wird jede Änderung zusammen mit ihrem Protokolleintrag gespeichert,
Rückgängig kennt sie also immer. Seit 0.11.0.9021: Sehr lange Codings brechen Export und Beenden nicht mehr ab, beim
Zusammenführen siehst du abweichende Kodierleitfäden, und das Backup davor bleibt
erhalten. Seit 0.11.0.9020: Eine präparierte Projektdatei kann in App und Bericht keinen Code
mehr ausführen, und Projekte mit gleichem Dateinamen löschen sich nicht mehr
gegenseitig die Backups. Seit 0.11.0.9019 bleiben beim Pseudonymisieren keine
Namen mehr stehen, die über einen Zeilenumbruch laufen oder im Dateinamen stehen.
**Bitte aktualisieren, auch von 0.11.0.** Wer Namen beim Import ersetzt hat, sucht
in vorhandenen Projekten bitte nach Namensteilen (nur „Schmidt“).
0.11.0 liegt bei CRAN zur Prüfung. So geht das Update:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Danach zeigt `packageVersion("jellyqda")` 0.11.0.9025 oder höher. Steht dort noch
eine ältere Nummer, versuch es ein paar Stunden später noch einmal.

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
