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
**Neue Entwicklungsversion 0.11.0.9028 (24. Dezember 2026). Bitte aktualisieren,
auch von 0.11.0.** Die wichtigsten Korrekturen seit 0.11.0:

- **Umfragen:** jellyqda sagt vor dem Import, wenn ein neuerer Export Personen
  doppelt anlegen würde, und kann sie überspringen.
- **Backups:** Keins verdrängt oder überschreibt mehr ein gutes, auch wenn die
  Festplatte voll ist oder ein zweites Fenster gerade speichert.
- **Dateien von anderen:** Eine präparierte Projektdatei kann keinen Code mehr
  ausführen und keine Webadresse mehr aufrufen.
- **Pseudonymisieren:** Namen, die über einen Zeilenumbruch laufen oder im
  Dateinamen stehen, bleiben nicht mehr stehen. Wer Namen beim Import ersetzt hat,
  sucht in vorhandenen Projekten bitte nach Namensteilen (nur „Schmidt“).
- **Ohne Maus:** Dokumente, Codes und Treffer lassen sich mit der Tastatur öffnen,
  und Text auf farbigen Codes ist besser lesbar.

Neu: jellyqda braucht jetzt R 4.2 oder neuer.
0.11.0 liegt bei CRAN zur Prüfung. So geht das Update:
R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages("jellyqda",
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Danach zeigt `packageVersion("jellyqda")` 0.11.0.9028 oder höher. Steht dort noch
eine ältere Nummer, versuch es ein paar Stunden später noch einmal.

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
