> 🌐 [English](../Analysis.md) · **Deutsch**

# Analysieren: deduktiv und induktiv

Werkzeuge für die qualitative Inhaltsanalyse, z. B. nach **Mayring** oder
**Kuckartz**. Alles ist rückgängig zu machen (**Strg+Z**) und steht auch als
R-Funktion zur Verfügung (siehe [R-Funktionen](R-Funktionen.md)).

| Werkzeug | eher für | Wo in der App |
|---|---|---|
| [Kodierleitfaden](#kodierleitfaden) | deduktiv | Buch-Symbol am Code |
| [In-vivo-Codes](#in-vivo-codes) | induktiv | Kodier-Leiste: **In vivo** |
| [Codes zusammenführen](#codes-zusammenführen) | induktiv | Pfeil-Symbol am Code |
| [Alle Suchtreffer codieren](#alle-suchtreffer-codieren) | deduktiv | Suche unten in der Mitte |
| [Fallvergleich](#fallvergleich) | beide | Code-Matrix: **Spalten** |
| [Worthäufigkeiten](#worthäufigkeiten) | induktiv | **Analyse** oben |
| [Stichwort im Kontext](#stichwort-im-kontext) | beide | **Analyse** oben |
| [Zusammenfassung nach Mayring](#zusammenfassung-nach-mayring) | beide | **Analyse** oben und Coding-Leiste |

## Kodierleitfaden

Mit der Maus über einen Code fahren und auf das **Buch-Symbol** klicken. Der
Dialog hat die drei Spalten eines Kodierleitfadens:

- **Definition:** Was gehört in diese Kategorie?
- **Ankerbeispiele:** typische Textstellen, eine pro Zeile.
- **Kodierregel:** Wie werden Grenzfälle entschieden?

<img src="../../screenshots/de/26-kodierleitfaden.png" alt="Kodierleitfaden" width="570">

**Ankerbeispiel aus dem Text übernehmen:** eine kodierte Stelle anklicken und
in der Coding-Leiste **„Als Ankerbeispiel für …“** wählen. Die Stelle wird mit
Dokument und Segment an die Ankerbeispiele angehängt.

Das Fenster schließt sich nur über **Speichern** oder **Abbrechen**, nicht mit Esc oder
einem Klick daneben. So geht kein angefangener Text verloren (*neu in 0.11.0.9033*).

Definition und Kodierregel erscheinen beim Kodieren, wenn die Maus über einem
Code in der Kodier-Leiste steht. Im [Bericht](Auswerten-und-Export.md) und im
Word-Codebuch steht der vollständige Leitfaden.

## In-vivo-Codes

Text markieren und in der Kodier-Leiste **In vivo** klicken: Der markierte
Text selbst wird (gekürzt auf etwa 60 Zeichen) zum neuen Code und sofort
vergeben. Gibt es den Code schon, wird er vergeben statt neu angelegt.
Später lassen sich In-vivo-Codes umbenennen, umhängen oder zusammenführen.

## Codes zusammenführen

Wenn zwei Kategorien sich als dasselbe herausstellen: mit der Maus über den
Code fahren, der verschwinden soll, auf das **Pfeil-Symbol** klicken und den
Ziel-Code wählen.

<img src="../../screenshots/de/27-codes-zusammenfuehren.png" alt="Codes zusammenführen" width="290">

Alle Codings, Subcodes, Code-Memos, Texte im Summary-Grid und der Kodierleitfaden wandern
zum Ziel-Code. Ein Subcode mit gleichem Namen wird ebenfalls zusammengeführt.
**Strg+Z** stellt alles wieder her.

## Alle Suchtreffer codieren

Unten in der Mitte im Feld **„Im ganzen Projekt suchen …“** suchen. Über den
Treffern steht dann: *„Alle N Treffer von … codieren mit [Code] [nur Treffer /
ganzes Segment]“*.

<img src="../../screenshots/de/28-auto-codieren.png" alt="Alle Suchtreffer codieren" width="798">

- **nur Treffer:** codiert genau das gefundene Wort.
- **ganzes Segment:** codiert den ganzen Redebeitrag bzw. Absatz um jeden Treffer. Läuft ein
  Treffer über zwei Segmente, codiert es das erste (*neu in 0.12.0.9004*).

Stellen, die diesen Code schon haben, werden übersprungen. Alle neuen Codings
bilden **einen** Schritt: ein Strg+Z nimmt sie alle zurück. Tipp: danach die
Stellen über den Code durchsehen und unpassende einzeln löschen.

## Fallvergleich

Wie oft kommen die Codes bei verschiedenen Gruppen vor, z. B. Projektleitung
gegenüber Entwicklung? Voraussetzung sind **Variablen** an den Dokumenten
(Dokumente-Panel, siehe [Dokumente importieren](Dokumente-importieren.md)).

In der **Code-Matrix** oben bei **Spalten** statt „Dokumente“ z. B.
„Fallvergleich: Rolle“ wählen. Die Spalten sind dann die Werte der Variable,
mit der Zahl der Dokumente je Gruppe. Codes zählen ihre Subcodes mit.

<img src="../../screenshots/de/29-fallvergleich.png" alt="Fallvergleich" width="290">

Im Bericht steht für jede Variable eine eigene Tabelle.

## Worthäufigkeiten

Oben auf **Analyse**, Reiter **Worthäufigkeiten**: die häufigsten Wörter, ohne
Zahlen, Zeitmarken, Stopp- und Füllwörter (äh, also, ja …). Einschränken lässt
sich auf ein Dokument oder auf den Text in den Codings eines Codes, z. B.
„Welche Wörter benutzen die Befragten, wenn es um Motivation geht?“
Subcodes zählen mit; eine mehrfach codierte Stelle (z. B. von zwei Subcodes)
zählt einmal. „don't“ mit geradem oder geschwungenem Apostroph (wie Word ihn schreibt)
ist dasselbe Wort (*neu in 0.11.0.9034*), ebenso ein Wort mit unsichtbarem Trennzeichen, wie
es in PDFs und auf Webseiten oft vorkommt (*neu in 0.12.0.9003*), oder eines, das am Zeilenende
getrennt ist: „Arbeits-“ / „belastung“ ist ein Wort (*neu in 0.12.0.9004*).

<img src="../../screenshots/de/30-worthaeufigkeiten.png" alt="Worthäufigkeiten" width="900">

Ein Klick auf ein Wort öffnet es im **Stichwort im Kontext**.

## Stichwort im Kontext

Reiter **Stichwort im Kontext** (auch „KWIC“): jedes Vorkommen eines Wortes
oder einer Phrase mit dem Text links und rechts davon, über alle Interviews.
So sieht man schnell, in welchen Zusammenhängen ein Begriff verwendet wird.
**Nur ganze Wörter** findet „Projekt“ nicht in „Projektleitung“. Auch Wörter mit unsichtbarem
Trennzeichen werden gefunden, hier und in der [Suche](#alle-suchtreffer-codieren)
(*neu in 0.12.0.9003*).
„ß“ und „ss“ sind verschieden: „Maße“ findet nicht „Masse“. Kommt ein Wort in beiden
Schreibweisen vor („Straße“, „Strasse“), such nach beiden. Ein Begriff wird auch gefunden, wenn er
über das Zeilenende läuft, wie in PDFs, selbst mit einer Leerzeile dazwischen (*neu in 0.12.0.9004*).
Eine Überschrift und der Absatz darunter können deshalb zusammen einen Treffer ergeben: Sieh die
Treffer durch, bevor du sie codierst.

<img src="../../screenshots/de/31-stichwort-im-kontext.png" alt="Stichwort im Kontext" width="900">

Ein Klick auf eine Zeile springt zur Stelle im Dokument.

## Zusammenfassung nach Mayring

Die zusammenfassende Inhaltsanalyse nach Mayring (2014) arbeitet in Schritten:
**Paraphrase** (Inhalt kurz in eigenen Worten) → **Generalisierung** (auf das
Abstraktionsniveau der Analyse gehoben) → **Reduktion** (Kategorie, hier: der
Code).
Sie arbeitet **je Coding**. Eine thematische Zusammenfassung **je Code und
Dokument** (Kuckartz) schreibst du im
[Summary-Grid](Auswerten-und-Export.md#summary-grid).

- **Einzeln:** eine kodierte Stelle anklicken, in der Coding-Leiste
  „Mayring: Paraphrase und Generalisierung je Coding“ aufklappen, ausfüllen, **Enter**.
- **Als Tabelle:** **Analyse** → Reiter **Zusammenfassung (Mayring)**. Alle
  Codings (filterbar nach Code und Dokument) mit Textstelle und je einem Feld
  für Paraphrase und Generalisierung. Gespeichert wird beim Verlassen eines
  Feldes. **Tabelle für Excel (CSV)** lädt die Tabelle herunter.

<img src="../../screenshots/de/32-mayring.png" alt="Mayring-Tabelle" width="900">

Im Bericht erscheint die Tabelle als eigener Abschnitt; Paraphrasen stehen
auch in der Randspalte neben dem Interview.

## Abfrage: Codes kombiniert (UND / ODER / NICHT)

*Neu in Version 0.9.3.* **Analyse → Reiter Abfrage** findet Textstellen über
eine Kombination von Codes, zum Beispiel *„Belastung UND Führung im selben
Sprecherwechsel, aber NICHT Familie“*:

| Feld | Bedeutung |
|---|---|
| **Alle diese Codes (UND)** | jeder davon muss in der Stelle vorkommen |
| **Mindestens einer (ODER)** | einer davon genügt |
| **Keiner dieser Codes (NICHT)** | Stellen mit einem davon fallen heraus |
| **Nur Dokumente mit** | z. B. `Rolle = Pflege`; mehrere Werte einer Variable = ODER, verschiedene Variablen = UND |
| **Gemeinsam heißt** | im selben **Segment** (Standard) oder im selben **Dokument** |
| **Subcodes zählen mit** | „Motivation“ findet auch Stellen mit „Motivation › Sinn“ |

Die Treffer stehen mit den gefundenen Codes in einer Liste; **Zeigen** springt
zur Stelle. **Treffer als Code speichern** codiert alle Treffer mit einem neuen
oder vorhandenen Code (ein Strg+Z macht es rückgängig) – praktisch, um Material
für eine neue Kategorie zu sammeln. **Tabelle für Excel (CSV)** lädt alle
Treffer herunter.

<img src="../../screenshots/de/44-abfrage.png" alt="Reiter Abfrage: UND / ODER / NICHT mit Treffern" width="900">

In R: `qda_query(all = c("Belastung", "Führung"), none = "Familie", vars = list(Rolle = "Pflege"))`
und `qda_query_to_code(treffer, "Neuer Code")`.

## Intercoder-Übereinstimmung

Zwei Personen kodieren unabhängig, jellyqda berechnet Cohens Kappa und
Krippendorffs Alpha: Reiter **Intercoder** im Analyse-Fenster, siehe
[Intercoder-Übereinstimmung](Intercoder-Uebereinstimmung.md).

## Per R-Skript

```r
qda_code_guide("KMU", definition = "Arbeit im kleinen oder mittleren Unternehmen",
               rule = "Nur explizite Aussagen")
qda_code_merge("Interesse", into = "intrinsisch")
qda_autocode("Kollegen", code = "Teamklima", scope = "segment")
qda_coding_set_summary(12, paraphrase = "...", generalization = "...")
qda_words(n = 30, code = "Motivation")
qda_kwic("Familie")
qda_case_matrix("Rolle")
```

## Literatur

- Mayring, P. (2014). *Qualitative content analysis: Theoretical foundation, basic procedures and software solution*. Klagenfurt. Open Access (SSOAR, englische Fassung): <https://nbn-resolving.org/urn:nbn:de:0168-ssoar-395173>
