> 🌐 [English](../Evaluation-and-export.md) · **Deutsch**

# Auswerten & Export

## Alle Stellen eines Codes

Einen Code im **Code-System anklicken**: Das Panel **Codings** zeigt alle
Stellen mit diesem Code (und seinen Subcodes) aus allen Dokumenten, mit
Kommentaren. Ein Klick auf eine Zeile springt zur Stelle im Text.

<img src="../../screenshots/de/13-codings-eines-codes.png" alt="Codings eines Codes" width="802">

Mit **„Nur Dokumente mit Variable“** schränkst du auf Dokumente mit einem
bestimmten Merkmal ein, z. B. `Rolle=Projektleitung`.

## Volltextsuche im ganzen Projekt

Suchbegriff eingeben, **Suchen**. Jeder Treffer zeigt Dokument, Position und
Umgebung; ein Klick springt hin. Alle Treffer lassen sich auf einmal codieren, siehe
[Analysieren](Analysieren.md#alle-suchtreffer-codieren).

<img src="../../screenshots/de/14-suche.png" alt="Suche" width="802">

## Code-Matrix

Wie oft kommt welcher Code in welchem Dokument vor? Je kräftiger das Blau,
desto häufiger. Codes mit Subcodes zeigen die Summe mit Subcodes (Σ); fährst du
über eine Zelle eines solchen Codes, stehen dort beide Zahlen, „eigene 2 · mit
Subcodes 7“, wie im Code-System. Ein **Klick auf eine Zelle** öffnet das
Dokument und zeigt die Codings dieses Codes. Mit **Spalten** wird die Matrix
zum [Fallvergleich](Analysieren.md#fallvergleich). In R liefert
`qda_matrix(subcodes = TRUE)` die Zahlen dieser Matrix, `qda_matrix()` die
Codings jedes Codes für sich.

<img src="../../screenshots/de/15-code-matrix.png" alt="Code-Matrix" width="640">

## Summary-Grid

Eine **thematische Zusammenfassung je Code und Dokument** (Kuckartz): Was sagt
diese Person zu diesem Thema? Ein **Klick auf eine Zelle** (Code × Dokument)
zeigt die codierten Stellen und ein Feld für deine Zusammenfassung;
**Zusammenfassung speichern**. Eine Zelle mit Zusammenfassung ist gelb
hinterlegt und trägt ein ✎; beim Darüberfahren steht der Anfang des Textes da.
Die kleine graue Zahl ist die Zahl der eigenen Codings des Codes im Dokument
(ohne Subcodes); zum Zählen ist die Code-Matrix da.

Das Summary-Grid ist nicht die Zusammenfassung nach Mayring: Die gehört zu
einem einzelnen Coding (Paraphrase und Generalisierung, in den Details des
Codings und unter **Analyse → Zusammenfassung (Mayring)**).

<img src="../../screenshots/de/16-summary-grid.png" alt="Summary-Grid" width="640">

## Export

Menü **Export ▾** oben → **Alles exportieren**: Die App legt alles in den Ordner
`exports/` neben der Projektdatei. In R nennst du den Ordner selbst:
`qda_export("all", "exports")` schreibt nach `exports/` im Arbeitsordner von R (`getwd()`).
Ohne Ordner bricht die Funktion ab und sagt das (*neu in 0.11.0.9035*).

| Was | Datei(en) | Inhalt |
|---|---|---|
| `segments` | CSV + Excel (`.xlsx`) | alle Codings mit Text, Code, Dokument, Kommentar, Paraphrase und Generalisierung; in Excel endet ein Text nach 32.767 Zeichen mit „[...]“, die CSV enthält ihn ganz |
| `codings` | CSV | Codings-Tabelle (Positionen) |
| `codebook` | CSV + Word (`.docx`) | das Code-System in Baum-Reihenfolge, mit Ebene, Definition, Ankerbeispiel, Kodierregel und Code-Memos |
| `audit` | CSV | das vollständige Protokoll aller Aktionen |
| `cases` | CSV | die Fälle mit ihren Dokumenten, Stellen und Variablen; nur, wenn es welche gibt |
| `report` | HTML | Bericht (A4): Häufigkeiten mit Anteil in %, Fallvergleich, Codebuch, Memos, codierte Textstellen, Mayring-Tabelle, Grafiken, alle Dokumente mit Markierungen und Randspalte |

```r
qda_export("all", "exports")
qda_export(c("segments", "codebook"), "exports")
qda_export("audit", "exports")      # für den Methodenteil
```

### Bericht (A4, druckfertig)

Button **Bericht** oben öffnet *(seit 0.9.1)* einen kleinen Dialog mit zwei
Möglichkeiten und der Dauer für dein Projekt:

- **Übersicht**: Code-System, Grafiken, Codebuch, Memos, codierte
  Textstellen, Intercoder-Übereinstimmung – ohne die Dokumente. Auch bei
  großen Projekten in wenigen Sekunden fertig.
- **Vollständig (A4)**: dazu alle Dokumente mit Markierungen und Randspalte.

Ab 50 Dokumenten ist die Übersicht vorausgewählt. **Bericht erstellen** zeigt
einen **Fortschrittsbalken** („Dokument 87 von 150 …“), danach öffnet sich der
Bericht in einem **neuen Browser-Tab**, in der Sprache der Oberfläche. Bewegt
sich eine Minute lang nichts, fragt der Dialog, ob du **weiter warten** oder
**zurück** möchtest (das Ergebnis wird dann verworfen; R erstellt den Bericht im
Hintergrund zu Ende, unterbrechen lässt es sich nicht).

<table>
<tr>
<td width="50%" valign="top"><img src="../../screenshots/de/41-bericht-dialog.png" alt="Bericht-Dialog: Übersicht oder vollständig" width="420"></td>
<td width="50%" valign="top"><img src="../../screenshots/de/42-bericht-fortschritt.png" alt="Bericht-Dialog mit Fortschrittsbalken" width="420"></td>
</tr>
</table>

Als Datei speichern: **Export ▾ → Bericht als HTML-Datei speichern** (ebenfalls
mit Fortschrittsbalken) bzw. `qda_export("report", "exports")`; für die Übersicht
`qda_export("report", "exports", report_documents = FALSE)`. Die Datei lässt sich ohne
jellyqda in jedem Browser öffnen und weitergeben.

Arbeitet die App an etwas, das länger als einen Moment dauert, erscheint
unten im Fenster ein kleines **„Wird verarbeitet …“**.

Der Bericht ist für **A4** gemacht: **Strg+P** druckt ihn oder speichert ihn als
PDF, mit Seitenzahlen. Farben stehen nur in Linien, Rahmen und Unterstreichungen,
nie als Hintergrundfläche, deshalb muss beim Drucken die Option
„Hintergrundgrafiken“ **nicht** eingeschaltet werden.

1. **Code-System und Häufigkeiten:** jeder Code und Subcode je Dokument, Summe
   und **Anteil in Prozent** an allen Codings (mit Balken). Codes zählen ihre
   Subcodes mit; die Codes der obersten Ebene ergeben zusammen 100 %. Bei
   vielen oder langen Dokumentnamen heißen die Spalten D1, D2 … mit Legende.
2. **Fallvergleich** (wenn Dokument-Variablen gesetzt sind) und **Fälle** (wenn
   welche angelegt sind).
3. **Codebuch (Kodierleitfaden):** Definition, Ankerbeispiele, Kodierregel, Code-Memos.
4. **Memos**, nach Art gruppiert.
5. **Codierte Textstellen**, nach Codes geordnet, mit Kommentaren und Paraphrasen.
6. **Zusammenfassende Inhaltsanalyse (Mayring)** (wenn Paraphrasen eingetragen sind).
7. **Grafiken:** Code-Überschneidungen (wenn sich Codings überschneiden) und
   Dokument-Portraits; die Zahlen einer Intercoder-Übereinstimmung, wenn eine
   berechnet wurde.
8. **Dokumente mit Markierungen und Randspalte:** Der Text ist schmaler,
   Codings sind unterstrichen in der Farbe der Code-Familie (Subcodes
   gestrichelt mit Etikett, Überlappungen gepunktet) und tragen am Anfang
   eine **Nummer**. Rechts am Rand steht unter derselben Nummer, an einem
   farbigen Faden: Code-Pfad, Kommentar und Paraphrase; Textstellen-Memos
   als „M1, M2 …“. Zugeordnet wird nach dem Segment, in dem ein Coding
   beginnt, so bleibt der Bezug auch über Seitenumbrüche klar.

<img src="../../screenshots/de/33-bericht-randspalte-a4.png" alt="Bericht mit Randspalte (A4)" width="600">

<img src="../../screenshots/de/19-html-bericht.png" alt="HTML-Bericht" width="1100">

<img src="../../screenshots/de/19b-html-bericht-dokument.png" alt="HTML-Bericht: Dokument" width="1100">

<img src="../../screenshots/de/24-bericht-a4-druck.png" alt="Bericht als A4-PDF" width="455">

## Austausch mit anderer QDA-Software (REFI-QDA, .qdpx)

*Neu in Version 0.9.0.* **Export → REFI-QDA-Projekt (.qdpx)** schreibt das ganze
Projekt in eine `.qdpx`-Datei im offenen Austauschformat der qualitativen
Datenanalyse. **MAXQDA, ATLAS.ti, NVivo, QualCoder** und andere Programme
können sie importieren. So kannst du woanders weiterarbeiten, mit Kolleg*innen
mit anderer Software zusammenarbeiten oder das Projekt in einem offenen
Format archivieren.
*Bisher getestet mit QualCoder* (ein Hin-und-zurück-Test in den Tests von
jellyqda-converter, wenn sich der Converter ändert oder von Hand); den Import in MAXQDA, ATLAS.ti und NVivo haben wir noch nicht
mit echten Dateien getestet – Rückmeldungen sind sehr willkommen.

| Enthalten | Nicht enthalten (im Format nicht vorgesehen) |
|---|---|
| Dokumente (Text), Code-System mit Farben, Kodierleitfaden (in der Code-Beschreibung), Codings mit Kommentar und Mayring-Feldern, alle Memos, Dokument-Variablen, [Fälle](Faelle.md) mit ihren Variablen | Segmente, Summary-Grid, Audit-Trail |

**Memos im Beschreibungsfeld:** Dokument-, Code- und Projekt-Memos werden
doppelt geschrieben – als Notiz, die mit dem Dokument, dem Code oder dem
Projekt verknüpft ist (der Standardweg von REFI-QDA), und als Text am Ende der jeweiligen Beschreibung, weil **QualCoder**
Memos nur dort liest. In QualCoder findest du sie im Memo der Datei, des
Codes oder des Projekts (Code-Memos nach dem Kodierleitfaden). Der
jellyqda-Converter erkennt diese Kopien und übernimmt sie nicht doppelt.

In R: `qda_export_qdpx("projekt.qdpx")` oder `qda_export("qdpx", "exports")`. Die App schreibt
sie nach `exports/` neben der Projektdatei.

**Was jellyqda vom REFI-QDA-Standard unterstützt:**

- **Export: REFI-QDA-Projekt** (`.qdpx`). Jeder Testlauf prüft den Export
  gegen das offizielle Schema des Standards (QDA-XML 1.0, `Project.xsd`
  von [qdasoftware.org](https://www.qdasoftware.org/)).
- **Import: REFI-QDA-Projekt** (`.qdpx`) und **REFI-QDA-Codebuch** (`.qdc`)
  aus anderer Software, mit dem
  [jellyqda-Converter](https://thedivingshellyfish.github.io/jellyqda-converter/de/)
  – in der Werkzeugleiste der App verlinkt, läuft komplett im Browser, schreibt
  eine `.jellyqda`-Datei und nennt alles, was er nicht übernehmen konnte.
- (Noch) nicht unterstützt: ein REFI-QDA-Codebuch (`.qdc`) allein
  exportieren; `.qdpx` direkt in R importieren.

## Kennzahlen und Tabellen in R

```r
qda_stats()          # Quellen, Codes, Codings, Memos, % codiert (gesamt + je Dokument)
qda_matrix()         # Codes × Dokumente als Tabelle
qda_case_matrix("Rolle")  # Codes × Werte einer Dokument-Variable
qda_segments("KMU")  # alle Stellen eines Codes als Tabelle
qda_summaries()      # alle Zusammenfassungen
qda_view(1)          # Dokument mit Markierungen im RStudio-Viewer
```

<img src="../../screenshots/de/20-qda-view.png" alt="qda_view im Viewer" width="1100">

Alle Funktionen geben **Tibbles** zurück, ideal zum Weiterrechnen mit dplyr,
ggplot2 usw.
