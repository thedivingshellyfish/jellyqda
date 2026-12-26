> 🌐 [English](../Troubleshooting.md) · **Deutsch**

# Hilfe bei Problemen

### Die Installation bricht ab: „Keine Verbindung zum Paket-Server“

Internetverbindung prüfen; an der Uni ggf. Proxy oder VPN. Anderen Server versuchen:

```r
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cran.r-project.org"), dependencies = TRUE)
```

### „Diese Pakete konnten nicht installiert werden: pdftools …“ (Linux)

Es fehlen Systembibliotheken. Das Installationsskript zeigt den passenden
Befehl; für Ubuntu/Debian im **Terminal**:

```bash
sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev
```

### Nach einem Update fehlen neue Funktionen

Eine alte Version ist noch geladen. In RStudio **Session → Restart R**, dann
`library(jellyqda)`. Prüfen: Das Installationsskript zeigt unter *[4/5]*,
ob alles da ist.

### „No jellyqda project is open“

Vor `qda_app()` bzw. anderen Funktionen zuerst `qda_open("datei.jellyqda")` aufrufen.

### Die App öffnet sich nicht / leeres Fenster

Die Adresse steht in der R-Konsole (`jellyqda app (local, offline): http://127.0.0.1:…`),
einfach im Browser öffnen. Läuft noch eine alte App? In der Konsole `Esc`, dann neu starten.

### Die App ist in der falschen Sprache

In der Symbolleiste auf **DE / EN** klicken oder mit `qda_app(lang = "de")`
starten. Der Browser merkt sich die Wahl; `qda_language("de")` gilt für die
ganze R-Sitzung (auch für exportierte Berichte).

### Die R-Konsole reagiert nicht mehr

Solange die App läuft, ist die Konsole belegt. App beenden: rotes **X** in der
App oder `Esc` in der Konsole.

### Ein PDF zeigt kaum Text (Warnung beim Import)

Das PDF ist vermutlich ein Scan ohne Textebene. Vorher mit einer OCR-Software
(z. B. Tesseract) in ein durchsuchbares PDF oder `.txt` umwandeln und neu importieren.

### Umlaute sehen falsch aus

`.txt`-Dateien werden automatisch erkannt (UTF-8, Latin-1 …). Falls doch etwas
schiefgeht: die Datei im Editor als **UTF-8** speichern und neu importieren
(bereits importierte Texte ändern sich nicht).

### Ich habe aus Versehen etwas gelöscht

**Strg+Z** bzw. `qda_undo()`, auch nach einem Neustart. Notfalls ein Backup aus
`jellyqda-backups/` entpacken.

### „Die Projektdatei wurde gelöscht, verschoben oder durch eine andere Datei ersetzt“

Die `.jellyqda`-Datei ist verschwunden, während jellyqda sie offen hatte, z. B.
im Dateimanager gelöscht oder von einer Cloud-Synchronisation (OneDrive,
Dropbox, iCloud) verschoben – oder eine Cloud-Synchronisation hat unter
demselben Namen eine andere Fassung abgelegt. Ab dann wird nichts mehr
gespeichert. jellyqda kann das offene Projekt aber noch vollständig lesen: In
der App im Dialog **Projekt retten** anklicken, in R `qda_rescue("neuer-ordner/arbeit.jellyqda")`
aufrufen und den neuen Ort selbst wählen. Die App schreibt eine neue Datei neben der
alten („… (gerettet).jellyqda“). Beides arbeitet in der neuen Datei weiter;
eine Datei, die das Projekt ersetzt hat, bleibt, wie sie ist.
Liegt die neue Datei in einem anderen Ordner, kopiert jellyqda die Originale der
Dokumente (`originals/`) mit und nennt die, die es nicht mehr findet.
Liegt dort schon ein gleichnamiges Original aus einem anderen Projekt, bricht jellyqda
ab und bittet um einen anderen Ordner.
Nach dem Retten zeigt die App, wo das Projekt jetzt liegt (war der Ordner weg oder
schreibgeschützt: im Home-Ordner). Was du gerade geschrieben hast, z. B. ein Memo, ist
darin gespeichert; was sich nicht speichern lässt, steht in der Meldung (*neu in
0.11.0.9032*). Eine aktive Pseudonymliste bleibt aktiv (*neu in 0.11.0.9033*; hast du mit
einer älteren Version bei aktiver Liste gerettet und danach importiert, such in diesen
Dokumenten bitte nach Namen). Vorher die App bzw. R nicht schließen. Unter Windows kommt das selten vor: Dort
lässt sich eine offene Datei meist gar nicht löschen oder ersetzen. *Neu in
0.11.0.9007; eine ersetzte Datei wird seit 0.11.0.9008 erkannt.*

### Code-Matrix, Summary-Grid oder „Alle Codings“ bleiben leer (0.11.0)

Ein Fehler in Version 0.11.0: Diese Panels starten eingeklappt und bleiben
beim Öffnen leer. Panel öffnen, dann die Seite neu laden (im Browser „Neu
laden“, in RStudio der Aktualisieren-Knopf des Viewers): Das Panel bleibt
offen und wird gefüllt. Behoben in der Entwicklungsversion und in 0.12.0;
welche du hast, zeigt `packageVersion("jellyqda")`.

### Das Layout ist durcheinander

Oben **Export ▾ → Layout zurücksetzen**. Was du gerade schreibst, wird vorher
gespeichert (*neu in 0.11.0.9033*).

### „Invalid icon“ beim Start der App

Kam mit älteren shiny-Versionen vor (z. B. aus den Ubuntu-/Debian-Paketquellen).
Ab jellyqda 0.5.0 behoben; sonst `install.packages("shiny")`.

### Fehler gefunden?

Bitte ein Issue anlegen: <https://github.com/thedivingshellyfish/jellyqda/issues>.
Hilfreich: was du gemacht hast, die Fehlermeldung, `sessionInfo()`.
**Keine echten Interviewdaten anhängen.**
