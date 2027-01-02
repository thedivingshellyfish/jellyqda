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
**Neue Entwicklungsversion 0.12.0.9004 (2. Januar 2027). Bitte aktualisieren, wenn du in
Texten aus PDFs oder Webseiten suchst oder Wörter zählst oder Personen aus Gruppeninterviews
vergleichst.**

- **Texte aus PDFs oder von Webseiten?** Suche, „Stichwort im Kontext“ und automatisches Codieren
  haben Wörter und Wortgruppen, die über ein Zeilenende laufen, und Wörter mit unsichtbaren
  Trennzeichen ohne Hinweis übergangen. Die Wortzählung hat aus einem Wort zwei gemacht. Such,
  codier und zähl nach dem Update bitte noch einmal, auch wenn du es mit 0.12.0.9003 schon getan hast.
- **Nach Wörtern mit „ß“ gesucht?** „Maße“ konnte auch „Masse“ finden und codieren. Sieh solche
  Codings bitte durch.
- **Ein Fall je Sprecher\*in, mit 0.12.0 oder älter angelegt?** Absätze ohne Kürzel fehlten.
  Klick nach dem Update noch einmal auf den Knopf und mach die Vergleiche neu.
- **Mit 0.12.0.9000 bis 0.12.0.9003 angelegt?** Absätze nach Kürzeln wie „weibliche Stimme:“,
  „männliche Person 2:“,
  „tn 3:“, „??:“ oder „B2?:ja“ konnten bei der falschen Person landen. Kommt so etwas bei dir
  vor, lösch diese Fälle, leg sie neu an und mach Vergleiche nach Fall neu.
- **Haben die Fälle eigene Variablen oder eine Beschreibung?** Dann lösch sie nicht, sonst
  sind die weg: Nimm die falschen Stellen mit × heraus.
- **Nach dem Anlegen der Fälle Segmente geteilt?** Dann können noch Worte anderer Personen im
  Fall stehen. Klick noch einmal auf den Knopf: jellyqda nennt diese Stellen jetzt, und du nimmst
  sie mit × heraus. Zu Strg+Z rät es nicht mehr, das konnte dein letztes Coding zurücknehmen.
- **Abfrage:** Der Filter klappt jetzt auch mit Variablen wie „Stress (1 = low / 5 = high)“.
- **Codes ziehen:** Ein Code, den du neben dem Code-Baum loslässt, wird nicht mehr durch das
  Nächste verschoben, was du ziehst.
- Deine Texte sind nicht betroffen, und kein Coding geht verloren.

Du kommst von 0.11.0 oder älter? Mit 0.12.0 wurden auch App, Pseudonymisieren und Backups
sicherer.

<details>
<summary>So aktualisierst du</summary>

R neu starten (RStudio: *Session → Restart R*), dann:

```r
install.packages(c("shiny", "jellyqda"),
  repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"))
```

jellyqda braucht R 4.2 oder neuer. Danach zeigt `packageVersion("jellyqda")` 0.12.0.9004.
Ist es noch eine ältere Nummer, versuch es ein paar Stunden später noch einmal.

</details>

Namen beim Import ersetzt, eine Fallvariable namens `id` oder eigene R-Skripte? Dann lies
bitte, [was nach dem Update zu prüfen ist](https://thedivingshellyfish.github.io/jellyqda/dev/news/).
