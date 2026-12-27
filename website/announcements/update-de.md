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
**Neue Version 0.12.0 (27. Dezember 2026). Bitte aktualisieren.**

- App und Projektdateien sicherer
- Pseudonymisieren zuverlässiger
- Getippter Text und Backups bleiben erhalten
- Fallvergleiche korrigiert
- Passt in schmale Fenster, mit der Tastatur bedienbar
- Rettung für verschwundene Projekte

<details>
<summary>So aktualisierst du</summary>

R neu starten (RStudio: *Session → Restart R*), dann:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda braucht R 4.2 oder neuer. Zeigt `packageVersion("jellyqda")` noch eine ältere
Nummer, versuch es ein paar Stunden später noch einmal.

</details>

Namen beim Import ersetzt, eine Fallvariable namens `id` oder eigene R-Skripte? Dann lies
bitte, [was nach dem Update zu prüfen ist](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
