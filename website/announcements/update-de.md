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
**Neue Entwicklungsversion 0.12.0.9002 (30. Dezember 2026). Bitte aktualisieren, wenn du
Personen aus Gruppeninterviews vergleichst.**

- **Ein Fall je Sprecher\*in, mit 0.12.0.9000 oder 0.12.0.9001 angelegt?** Absätze nach
  „??:“, „int.:“ oder „Stimme aus dem Off:“ konnten bei der falschen Person landen, mit
  0.12.0.9000 auch nach „Interviewer\*in:“ oder „[Person B]:“. Kommt so etwas bei dir vor,
  lösch diese Fälle nach dem Update, leg sie neu an und mach Vergleiche nach Fall neu.
- **Haben die Fälle eigene Variablen oder eine Beschreibung?** Dann lösch sie nicht, sonst
  sind die weg: Nimm die falschen Stellen mit × heraus. Das fehlte hier bisher.
- **Mit 0.12.0 oder älter angelegt?** Absätze ohne Kürzel fehlten. Klick nach dem Update noch
  einmal auf den Knopf und mach die Vergleiche neu.
- Deine Codings und Texte sind nicht betroffen. jellyqda sagt jetzt, welche Absätze in keinem
  Fall sind und in welchen Segmenten mehrere Personen sprechen.
- Summary-Grid, Code-Matrix und „Wörter im Kontext“ gehen mit der Tastatur
- Eine neue Blind-Kopie ist nach einem Absturz nicht mehr beschädigt

Du kommst von 0.11.0 oder älter? Mit 0.12.0 wurden auch App, Pseudonymisieren und Backups
sicherer.

<details>
<summary>So aktualisierst du</summary>

R neu starten (RStudio: *Session → Restart R*), dann:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda braucht R 4.2 oder neuer. Danach zeigt `packageVersion("jellyqda")` 0.12.0.9002.
Ist es noch eine ältere Nummer, versuch es ein paar Stunden später noch einmal.

</details>

Namen beim Import ersetzt, eine Fallvariable namens `id` oder eigene R-Skripte? Dann lies
bitte, [was nach dem Update zu prüfen ist](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
