> 🌐 [English](../Importing-documents.md) · **Deutsch**

# Dokumente importieren

<img src="../../screenshots/de/03-dokumente-import.png" alt="Dokumente-Panel" width="298">

## Unterstützte Formate

| Format | Hinweis |
|---|---|
| `.txt`, `.md` | Kodierung (UTF-8, Latin-1, …) wird automatisch erkannt |
| `.docx` | Word-Dokumente; der Text wird übernommen |
| `.pdf` | nur PDFs mit Textebene. Gescannte PDFs ohne Text erzeugen eine Warnung; dann vorher OCR verwenden |

## So geht's

1. **Segmente beim Import** wählen: Leerzeilen (Absätze), Sprecherwechsel
   oder jede Zeile. Mehr dazu unter [Segmente](Segmente.md). Das lässt sich
   später jederzeit ändern.
2. **Dateien…** anklicken oder Dateien **in das Panel ziehen**.
3. **Importieren** klicken.

Per R-Skript:

```r
qda_import(c("interview_01.docx", "interview_02.txt"), segments = "speaker")
```

## Was beim Import passiert

- Der Text wird **eingefroren**: einmal ausgelesen, in UTF-8 umgewandelt und
  in der Projektdatei gespeichert. Danach wird er nie wieder neu gelesen.
  Deshalb verrutschen Codings nie, auch wenn du die Originaldatei später änderst.
- Die **Originaldatei** wird unverändert in den Ordner `originals/` neben der
  Projektdatei kopiert.
- Dieselbe Datei ein zweites Mal zu importieren wird erkannt und übersprungen.
- Ein Import lässt sich **nicht rückgängig machen**, und Dokumente lassen sich nicht löschen.

<a id="fragebogen-offene-antworten-aus-einer-online-umfrage"></a>

## Umfrage: offene Antworten importieren

*Neu in Version 0.9.3.* Offene Antworten aus SoSci Survey, LimeSurvey,
Qualtrics, Google Forms … gespeichert als **CSV** oder **Excel**:
**Dokumente-Panel → Umfrage importieren …** (bis 0.11.0.9035: *Fragebogen importieren …*)

1. Datei wählen. jellyqda schlägt für jede Spalte eine Rolle vor: die **ID der
   Person**, die **offenen Fragen** (werden Text) und **Variablen** (wenige
   verschiedene Werte, z. B. Altersgruppe, Studiengang). Zeitstempel und
   Ähnliches bleiben außen vor. Den Vorschlag bei Bedarf prüfen und ändern.
2. **Antworten nach Frage vorcodieren** (voreingestellt): Jede Antwort bekommt
   einen Code für ihre Frage, alle unter einem Code „Fragen“.
3. Die **Vorschau** zeigt, wie das erste Dokument aussieht; dann **Importieren**.

Jede befragte Person wird **ein Dokument** (z. B. `umfrage_DEMO_07`), jede
offene Antwort **ein Segment** (die Frage als erste Zeile, darunter die
Antwort), die gewählten Spalten werden **Dokument-Variablen**. Leere Antworten
fallen weg, Personen ganz ohne Antwort werden übersprungen, und dieselbe Datei
ein zweites Mal importiert niemanden doppelt, solange die ID-Spalte gleich
bleibt. Kommen doch neue Dokumente dazu, warnt jellyqda. Die Umfrage-Datei bleibt
in `originals/`.

**Nachzügler: Es haben inzwischen mehr Leute geantwortet?** Der neue Export
enthält alle bisherigen Personen noch einmal, und jellyqda erkennt sie nicht von
selbst: Auch zwei verschiedene Umfragen können beide die IDs 1, 2, 3 haben. Gibt es
eine ID schon aus einer anderen Umfrage-Datei, sagt der Dialog das **vor** dem
Import. Ist es dieselbe Umfrage, setz den Haken bei **Diese Personen überspringen
(nur neue importieren)** (in R: `skip_known_ids = TRUE`). Texte und Variablen der
schon vorhandenen Personen bleiben, wie sie sind. Ohne den Haken stehen sie danach
doppelt im Projekt, und ein Import lässt sich nicht rückgängig machen. Wähle dabei
dieselbe ID-Spalte wie beim ersten Mal: Ohne ID-Spalte geht das Überspringen nicht,
und Personen ohne ID werden immer importiert.

<img src="../../screenshots/de/45-fragebogen-import.png" alt="Dialog: Umfrage importieren" width="700">

Danach geht alles wie bei Interviews: Antworten kodieren, Gruppen im
Fallvergleich vergleichen oder per **Abfrage** etwa „Antworten auf Frage 2, die
Belastung ansprechen, nur von Pflege-Studierenden“ finden.

In R: `qda_survey_columns("umfrage.csv")` und
`qda_import_survey("umfrage.csv", code_questions = TRUE)`. CSV- und
Excel-Dateien gehen ohne weitere Pakete. Ein fiktives Beispiel:
`system.file("extdata", "survey_demo.csv", package = "jellyqda")`
(deutsch: `survey_demo_de.csv`; als Excel: `survey_demo.xlsx`).

### Was der Umfrage-Import erkennt

| Export | Was jellyqda macht |
|---|---|
| **SoSci Survey** (CSV, Semikolon, UTF-8 mit BOM) | `CASE` ist die ID; `-9` („nicht beantwortet“) zählt als leer; ein Kommentarfeld, das nur wenige ausgefüllt haben, bleibt eine offene Frage |
| **LimeSurvey** (CSV) | `id` ist die ID; das Freitextfeld einer „Sonstiges“-Option (`G01Q02[other]`) ist eine offene Frage; `N/A` zählt als leer |
| **Qualtrics** (CSV mit drei Kopfzeilen) | die Zeile mit den Fragetexten wird zu den Spaltennamen, die Zeile `{"ImportId": …}` fällt weg; `Response ID` ist die ID |
| **Google Forms** (CSV) | die Fragen sind die Spaltennamen; der Zeitstempel bleibt außen vor |
| **Excel → „CSV (Trennzeichen-getrennt)“** (Windows-„ANSI“, Semikolon, Kommas in den Fragen) | Trennzeichen und Zeichenkodierung werden erkannt; `-99`, `k. A.` zählen als leer |
| **Excel** `.xlsx` / `.xls` | bei mehreren Tabellenblättern fragt der Dialog nach dem **Tabellenblatt** (in R `sheet = `) |
| LibreOffice `.ods`, SPSS `.sav` | nicht direkt lesbar: zuerst als CSV oder `.xlsx` speichern |

Werte, die „keine Antwort“ bedeuten (`-9`, `-66`, `-77`, `-99`, `-999`, `N/A`,
`k. A.`, `keine Angabe`, `no answer`, …), gelten als leere Zellen; in R ändert
das Argument `missing = ` die Liste (`missing = character()` behält jeden Wert).
Gleichnamige Spalten werden nummeriert („Was hilft dir? (2)“); hat die
ID-Spalte Lücken oder Doppelte, nimmt jellyqda stattdessen die Zeilennummer.

## Pseudonymisieren beim Import

*Neu in Version 0.10.0.* Der Text eines Dokuments wird beim Import
eingefroren und lässt sich danach nicht mehr ändern. Namen von Personen,
Orten und Organisationen müssen also **vorher** ersetzt werden – das kann
jellyqda für dich übernehmen.

Unter dem Import-Knopf: **Pseudonymisieren …**. Trag eine Zeile je Name ein,
`Original = Ersatz`, oder lade eine Liste (CSV / Excel mit zwei Spalten:
Original, Ersatz). Wähl vorher unter **Dateien…** die Transkripte – dann zeigt
der Dialog, wie oft jeder Name ersetzt wird. Ein Name mit 0 Treffern ist
vielleicht im Transkript anders geschrieben (oder schon Teil eines längeren
Namens, z. B. „Schmidt“ in „Anna Schmidt“; längere Namen werden zuerst
ersetzt).
jellyqda findet einen Namen auch, wenn er über einen Zeilenumbruch läuft, am
Zeilenende getrennt ist („Schmi-dt“) oder ein geschütztes Leerzeichen enthält,
und in Dateinamen Formen wie `Anna_Schmidt` oder `anna-schmidt`. **Andere Formen
brauchen eine eigene Zeile**, zum Beispiel „Annas“, ein Tippfehler oder
ein angehängter Name („InterviewAnnaSchmidt“). Lies den Text nach dem Import. Ist
ein Name stehen geblieben, importiere die Datei in ein neues Projekt: Dasselbe
Projekt überspringt eine Datei, die es schon kennt, und jellyqda warnt dich. Im alten
Projekt, seinen Backups und Exporten steht der Name weiterhin: Lösch sie, sobald das neue
Projekt vollständig ist.
Speichere die Liste in Excel als `.xlsx` oder „CSV UTF-8“. Andere CSV-Dateien
werden als Windows-1252 gelesen; jellyqda bittet dich dann, die Umlaute zu prüfen.

<img src="../../screenshots/de/50-pseudonymisieren.png" alt="Pseudonymisieren beim Import: Zuordnungsliste und Vorschau" width="720">

Klick **Übernehmen**: Solange der grüne Hinweis *Pseudonymisierung aktiv* zu
sehen ist, ersetzen **Importieren** (und der Umfrage-Import) die Namen im
Text **und im Dokumentnamen**. Optionen: nur ganze Wörter (Standard: „Ina“
trifft nicht „Martina“), Groß-/Kleinschreibung ignorieren. Öffnest du den Dialog noch
einmal, z. B. für einen weiteren Namen, sind Liste und Häkchen so, wie du sie verlassen
hast (*neu in 0.11.0.9034*). **Ausschalten** (im
selben Dialog) beendet sie: Die nächsten Importe behalten die Namen. Schon
importierte Dokumente bleiben pseudonymisiert. Nach **Projekt retten**, **Layout
zurücksetzen** und **DE / EN** bleibt die Liste aktiv (*neu in 0.11.0.9033*). Lädst du die
Seite selbst im Browser neu, ist sie aus: Trag sie dann vor dem nächsten Import wieder ein.

Was jellyqda **nicht** aufbewahrt: die Zuordnungsliste (nur für diese
App-Sitzung), die Originaldateien (sie werden nicht nach `originals/`
kopiert) und die echten Namen (das Protokoll hält nur fest, wie viele
Ersetzungen es gab). Bewahre deine Zuordnungsliste getrennt und sicher auf –
sie ist die einzige Verbindung zu den echten Namen.

```r
key <- qda_pseudonyms("zuordnung.csv")               # oder c("Anna Schmidt" = "[Person A]", ...)
qda_pseudonymise_preview(c("int_01.docx", "int_02.docx"), key)   # erst prüfen
qda_import(c("int_01.docx", "int_02.docx"), pseudonyms = key)
```

<a id="variablen-fallmerkmale"></a>

## Dokument-Variablen

Jedem Dokument kannst du Merkmale wie *Alter*, *Rolle* oder *Dauer* geben.
Unten im Dokumente-Panel: Dokument wählen, Variable und Wert eintragen,
**Variable setzen**.

<img src="../../screenshots/de/04b-variablen-chips.png" alt="Variablen eines Dokuments als Chips über dem Text: Alter = 34, Rolle = Projektleitung" width="315">

Die Variablen erscheinen als Chips über dem Text. In der Codings-Liste kannst
du mit **„Nur Dokumente mit Variable“** auf z. B. `Rolle=Projektleitung` filtern.
Sie sind auch die Grundlage des [Fallvergleichs](Analysieren.md#fallvergleich).
Ist ein Fall nicht ein Dokument – eine Person, zweimal interviewt, die
Teilnehmenden eines Gruppeninterviews –, nimm [Fälle](Faelle.md) mit eigenen
Fallvariablen.

```r
qda_source_set_var("interview_01.docx", "Alter", "34")
qda_source_vars(1)
qda_source_del_var(1, "Alter")
```
