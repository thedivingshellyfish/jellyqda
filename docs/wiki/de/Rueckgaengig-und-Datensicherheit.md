> 🌐 [English](../Undo-and-data-safety.md) · **Deutsch**

# Rückgängig & Datensicherheit

## Rückgängig und Wiederholen

**Strg+Z** macht die letzte Aktion rückgängig, **Strg+Y** (oder Strg+Umschalt+Z)
wiederholt sie. Dasselbe geht mit den Buttons oben.

<img src="../../screenshots/de/17-rueckgaengig.png" alt="Rückgängig und Wiederholen" width="222">

Der **Tooltip** der Buttons zeigt, was passieren würde, z. B. *„Rückgängig:
Code gelöscht: 'Ambivalenz' (mit 0 Subcodes und 4 Codings)“*. Nach jedem
Schritt bestätigt eine Meldung, was rückgängig gemacht wurde:

<img src="../../screenshots/de/17b-rueckgaengig-meldung.png" alt="Meldung nach Rückgängig" width="426">

Rückgängig machen lässt sich **alles, was Inhalte ändert:** Codings, Kommentare,
Memos, Codes (anlegen, umbenennen, verschieben, zusammenführen, **löschen** samt
Subcodes, Codings und Memos), Variablen, Summary-Grid, Segmente, Kodierleitfaden,
Mayring-Felder und automatisches Kodieren (ein Schritt). Der Verlauf bleibt auch
nach einem Neustart erhalten. Wie in jedem Editor: Nach einer neuen Aktion
ist „Wiederholen“ leer.

**Nicht** rückgängig machen lässt sich ein **Import**: Das Dokument bleibt im
Projekt, und Strg+Z nimmt die Aktion davor zurück. Prüfe die Datei also vor dem
Import, vor allem auf echte Namen. Auch das [Zusammenführen](Teamarbeit.md) geht
nur über das Backup zurück.

In Textfeldern gilt Strg+Z wie gewohnt nur für den Text im Feld.

```r
qda_undo(); qda_redo()
qda_history()      # was würde als Nächstes rückgängig gemacht / wiederholt?
```

## Speichern

**Jede Aktion wird sofort** in die Projektdatei geschrieben; oben steht
„Alles gespeichert · Uhrzeit“. Der Button **Speichern** (Strg+S) schreibt die
Datei zusätzlich fest und legt ein Backup an, zum
Beispiel vor dem Zuklappen des Laptops.

Text, den du gerade im Summary-Grid, in einem Memo, den Feldern eines Codings,
dem Kodierleitfaden oder der Mayring-Tabelle schreibst, wird mit dem Button am Feld
oder mit **Speichern** (Strg+S) gespeichert. Steht im Projekt inzwischen ein neuerer
Text, bleibt der stehen, und eine Meldung zeigt dir deinen Entwurf. Nach Strg+S kannst du sofort weiterschreiben: Ein
neues Memo und der Kodierleitfaden bleiben offen. Kann jellyqda gerade nicht in die
Projektdatei schreiben (z. B. weil ein anderes Programm sie benutzt), kommt eine Meldung,
und dein Text bleibt im Feld stehen. **Layout zurücksetzen** und **DE / EN** laden die
Seite neu: Was du gerade schreibst, wird vorher gespeichert, und was sich nicht zuordnen
lässt, steht danach in einer Meldung (*neu in 0.11.0.9033*).

Das Memo-Feld der Kodier-Leiste behält bei Strg+S seinen Text; gespeichert wird er erst
mit dem Code oder mit **Memo speichern**. Auch getippte Namen im Fenster **Fälle**
bleiben stehen, bis du den Button daneben anklickst.

Nach dem Kodieren, Umbenennen, Umkodieren oder Löschen erscheint ein Hinweis mit
dem Link **Rückgängig**.

## Backups

- Button **Speichern**, **Export ▾ → Backup anlegen** oder `qda_backup("../backups")`: ZIP mit der Projektdatei und den Originalen ihrer Dokumente (nicht denen anderer Projekte im selben Ordner).
- **Automatisch** in der App nach je 25 Aktionen (einstellbar: `qda_open(..., auto_snapshot = 50)`).
- **In R-Skripten** schreibt jellyqda nur dann ein Backup, wenn du einen Ordner nennst:
  `qda_open("meine-arbeit.jellyqda", backup_dir = "../backups")` schaltet die automatischen
  Backups ein, `qda_backup("../backups")` legt sofort eins an (*neu in 0.11.0.9035*).
  Vorher wählte jellyqda selbst einen Ordner. Lässt sich dein Ordner nicht beschreiben,
  brechen `qda_backup()` und `qda_merge()` ab, und ein gescheitertes automatisches Backup
  gibt eine Warnung (*neu in 0.11.0.9036*).
- Beim Beenden über das rote **X** wird ebenfalls ein Backup angelegt. Was du gerade
  schreibst, wird vorher gespeichert; gehört etwas noch zu nichts, zeigt es eine Meldung,
  und erst der nächste Klick beendet die App (*neu in 0.11.0.9034*).
- Ablage in der App: `jellyqda-backups/` **außerhalb** des Projektordners (falls dort
  nicht beschreibbar: im Projektordner). Die letzten 10 je Projekt
  bleiben erhalten. Der Dateiname enthält das Projekt, ein kurzes Kennzeichen
  seines Ordners und die Zeit. Backups von vor dem Zusammenführen
  (`_before-merge.zip`) bleiben, bis du sie löschst. Hat das Zusammenführen
  nichts geändert oder wurde es durch einen Fehler abgebrochen, bleibt keins liegen.
- Scheitert ein automatisches Backup, etwa weil die Festplatte voll ist, sagt
  jellyqda das. Ältere Backups bleiben dann erhalten.

Wiederherstellen: ZIP entpacken und die `.jellyqda`-Datei mit `qda_open()` öffnen.

## Protokoll (Audit-Trail)

Jede Aktion steht mit Zeitstempel in der Projektdatei: Import, neue Codes,
Codings, Memos, Rückgängig … Eine Aktion und ihr Eintrag werden zusammen
gespeichert oder gar nicht. Für den Methodenteil deiner Arbeit:

```r
qda_events()             # in R ansehen
qda_export("audit", "exports")      # als CSV exportieren
```

Die Beschreibungen stehen in der Sprache, in der die Oberfläche bei der Aktion war.

## Datenschutz

- jellyqda baut **keine Internetverbindung** auf. Die App läuft nur auf deinem
  eigenen Rechner (`127.0.0.1`), auch wenn sie im Browser angezeigt wird.
  Das wird in den automatischen Tests geprüft.
- Alle Daten liegen in **deiner** Projektdatei; nichts wird hochgeladen.
- Namen lassen sich beim Import ersetzen, bevor der Text eingefroren wird –
  siehe [Pseudonymisieren beim Import](Dokumente-importieren.md#pseudonymisieren-beim-import).
- Das Zusammenführen mit dem Projekt eines Teammitglieds ([Teamarbeit](Teamarbeit.md))
  wird nicht mit Strg+Z rückgängig gemacht; jellyqda legt direkt davor ein Backup an.
- Interviewdaten **nicht in Git** einchecken: jellyqda legt keine `.gitignore`
  an. Trag dort selbst `*.jellyqda`, `originals/`, `exports/`, `jellyqda-backups/` und
  deine Transkripte ein.
