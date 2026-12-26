> 🌐 [English](../User-interface.md) · **Deutsch**

# Die Oberfläche

<img src="../../screenshots/de/01-uebersicht.png" alt="Überblick" width="1440">

## Aufbau

| Bereich | Inhalt |
|---|---|
| **Oben** | Statistik (Quellen, Codes, Codings, % codiert), „Alles gespeichert · …“, **Speichern**, Rückgängig, Wiederholen, **Bericht** (neuer Tab), **Analyse**, **Export**-Menü und die Symbolleiste |
| **Links** | **Dokumente** (Liste, Import, Variablen, Segmente) und **Code-System** |
| **Mitte oben** | **Dokument-Browser**: der Text mit Segmenten, Codings und Memos |
| **Mitte unten** | zunächst eingeklappt: **Alle Codings** (alle Stellen des gewählten Codes, Projektsuche, Variablen-Filter; klappt beim Klick auf einen Code von selbst auf), **Summary-Grid**, **Code-Matrix** |
| **Rechts** | **Memos** |

## Symbolleiste (oben rechts)

| Symbol | Wirkung |
|---|---|
| Ordner, Etiketten, Raster | Dokumente, Code-System, Code-Matrix ein-/ausklappen |
| Dokument, Textmarker | Dokument-Browser, Codings ein-/ausklappen |
| Notizzettel, Liste | Memos, Summary-Grid ein-/ausklappen |
| Kompass, Pfeile | öffnen die **Assistenz** (Auswertung planen) und den **Converter** (Projekt aus anderer QDA-Software mitnehmen) auf der jellyqda-Webseite, in einem neuen Browser-Tab; die App selbst bleibt offline |
| 🪼 Qualle | Dark Mode an/aus: Die Qualle taucht ab (dunkel) und wieder auf (hell) |
| ? | Hilfe: alle Symbole und Tastenkürzel |
| **DE / EN** | Sprache umschalten (Deutsch/Englisch); der Browser merkt sie sich |
| ✕ (rot) | App beenden; vorher wird gespeichert, was du gerade schreibst, und Export und Backup werden erstellt |

<img src="../../screenshots/de/18-hilfe.png" alt="Hilfe-Fenster" width="504">

## Speichern, Bericht, Export

<img src="../../screenshots/de/23-symbolleiste-export.png" alt="Symbolleiste mit Export-Menü" width="920">

- **Speichern** (Strg+S): jede Aktion ist ohnehin sofort gespeichert; der
  Button schreibt die Datei zusätzlich fest und legt ein Backup an.
- **Bericht**: öffnet den Bericht in einem neuen Browser-Tab, druckbar auf A4.
- **Analyse**: Worthäufigkeiten, Stichwort im Kontext, Mayring-Tabelle, siehe
  [Analysieren](Analysieren.md).
- **Export ▾**: alles exportieren, Codebuch (Word + CSV), Bericht als
  HTML-Datei, Backup anlegen, Layout zurücksetzen.

## Layout anpassen

- **Panels verschieben:** an der Kopfzeile in eine andere Spalte ziehen.
  (Dokument-Browser und Codings bleiben immer in der Mitte.)
- **Spaltenbreite:** die grauen Griffe zwischen den Spalten ziehen. Die mittlere
  Spalte nimmt den Rest und passt sich der Fenstergröße an.
- **Höhe:** den kleinen Balken zwischen zwei offenen Panels einer Spalte
  ziehen (oder mit Tab anwählen und die Pfeiltasten nutzen); Doppelklick
  macht beide gleich hoch.
- **Ein-/ausklappen:** auf die Kopfzeile eines Panels klicken (überall außer
  auf ihre Knöpfe), auf den Pfeil rechts darin oder in der Symbolleiste.
- **Schriftgröße im Text:** **A-** / **A+** in der Kopfzeile des Dokument-Browsers.
- **Export ▾ → Layout zurücksetzen** stellt die Standardanordnung wieder her.

Layout (samt Höhen), Schriftgröße, Dark Mode, Sprache und das zuletzt geöffnete Dokument
merkt sich der Browser für den nächsten Start.

## Schmale Fenster

Unter 1100 Pixeln Breite (RStudio-Viewer, halber Bildschirm, starker Zoom)
ordnet sich die App von selbst neu:

- **760 bis 1099 Pixel:** Der Text steht links, rechts daneben *ein* Bereich.
  Die Knöpfe darüber wechseln zwischen **Dokumente**, **Codes** und **Memos**.
- **Unter 760 Pixel:** Ein Bereich füllt das Fenster, die Leiste unten
  wechselt ihn. **Mehr** zeigt Codings, Summary-Grid und Code-Matrix. Das Menü
  oben rechts enthält Speichern, Bericht, Analyse, Export und die Symbolleiste.
- Ein Klick auf ein Dokument, ein Coding oder einen Suchtreffer führt zum Text.
  Bei markiertem Text erscheinen die Codes unter dem Text; Memo, In vivo und
  „Als Segment“ stehen hinter **Weitere Aktionen**.

Im breiten Fenster ist die eigene Anordnung unverändert wieder da. jellyqda
läuft nur auf dem eigenen Rechner: Ein Smartphone kann die App nicht öffnen,
und die Bedienung mit dem Finger ist nicht geprüft.

## Dark Mode

<img src="../../screenshots/de/02-uebersicht-dark.png" alt="Dark Mode" width="1440">

Alle Beschriftungen und Buttons sind in beiden Modi gut lesbar; die Kontraste
erfüllen die WCAG-Empfehlung (AA).

## Sprache

Die Oberfläche gibt es auf **Deutsch** und **Englisch**. Standard ist die
Sprache deines Systems; umschalten mit **DE / EN** in der Symbolleiste, mit
`qda_app(lang = "de")` / `qda_app(lang = "en")` oder für die ganze R-Sitzung
mit `qda_language("de")`. Der Bericht verwendet dieselbe Sprache. Deine
Codes, Memos und Texte werden natürlich nie übersetzt.

## Fortschritt

Unter jedem Dokument zeigt ein Balken, wie viel Prozent des Textes schon
kodiert sind. Oben steht der Wert für das ganze Projekt. Das kleine
Notizzettel-Symbol neben einem Dokument bedeutet: Es gibt ein
[Dokument-Memo](Memos.md) dazu (Klick zeigt es an).
