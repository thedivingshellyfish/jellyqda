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
**Neue Entwicklungsversion 0.11.0.9037 (27. Dezember 2026). Bitte aktualisieren,
auch von 0.11.0 und 0.10.0.** Die wichtigsten Korrekturen seit 0.11.0:

- **Andere Webseiten:** Mit einem Shiny vor 1.16.0 konnte eine Webseite in einem
  anderen Tab die laufende App mitlesen. jellyqda weist das jetzt selbst ab. Mit
  RStudio Server hilft nur Shiny ab 1.16.1.
- **Dateien von anderen:** Eine präparierte Projektdatei kann keinen Code mehr
  ausführen und keine Webadresse mehr aufrufen.
- **Fälle:** Hieß eine Fallvariable `id`, zählte jellyqda Codings beim falschen Fall.
  Hast du so eine (auch `name`, `description`, `documents`, `passages` oder
  `sources`), erstelle Fallvergleiche, Berichte und QDPX-Exporte bitte neu.
- **Pseudonymisieren:** Namen, die über einen Zeilenumbruch laufen oder im
  Dateinamen stehen, bleiben nicht mehr stehen. Die Liste schaltet sich bei EN/DE und
  „Layout zurücksetzen“ nicht mehr aus, und der Dialog behält beim nächsten Öffnen
  seine Häkchen. Wer Namen beim Import ersetzt hat, sucht in vorhandenen Projekten
  und im Ordner `originals/` bitte nach Namen und Namensteilen (nur „Schmidt“).
- **Speichern:** Angefangener Text in Zusammenfassungen, Memos, Kommentaren und im
  Kodierleitfaden geht nicht mehr verloren. Strg+S speichert ihn mit, das rote X
  jetzt auch.
- **Backups:** Projekte mit gleichem Dateinamen in Nachbarordnern löschen sich nicht
  mehr gegenseitig die Backups, und kein unfertiges ersetzt ein gutes.
- **R-Skripte, bitte anpassen:** `qda_export()`, `qda_export_qdpx()`, `qda_backup()` und
  `qda_rescue()` wollen jetzt wissen, wohin sie schreiben sollen, z. B.
  `qda_export("all", "exports")`. Automatische Backups in Skripten und die vor
  `qda_merge()` brauchen einen Ordner: `qda_open("studie.jellyqda", backup_dir = "../backups")`.
  Das verlangt CRAN. Neu: Lässt sich dieser Ordner nicht beschreiben, bricht jellyqda ab,
  statt still einen anderen zu nehmen. Die App sichert wie bisher.
- **Gleiche Wörter:** Was an einem Coding steht, heißt überall Kommentar, und der Knopf
  „Fragebogen importieren“ heißt jetzt „Umfrage importieren“.
- **Stellen finden:** Ein Klick auf ein Coding oder Memo zeigt die Stelle sofort, auch
  in einem anderen Dokument.
- **Umlaute:** Gleich aussehende Codes, Fälle und Variablen zählen als eins. Steht
  bei dir ein Name doppelt, rechne Kappa und Fallvergleiche bitte neu.

jellyqda braucht jetzt R 4.2 oder neuer. CRAN hat Änderungen an 0.11.0
verlangt; sie stecken in dieser Version und gehen mit 0.12.0 an CRAN.
So geht das Update: R neu starten (RStudio: *Session → Restart R*) und dann

    install.packages(c("shiny", "jellyqda"),
      repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))

Danach zeigt `packageVersion("jellyqda")` 0.11.0.9037 oder höher. Steht dort noch
eine ältere Nummer, versuch es ein paar Stunden später noch einmal.

Was neu ist: [NEWS](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
