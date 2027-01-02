> 🌐 [English](README.md) · **Deutsch**

# jellyqda

**Qualitative Inhaltsanalyse von Interviews in R & RStudio: kostenlos, komplett offline, ohne Cloud.**

[![R-CMD-check](https://github.com/thedivingshellyfish/jellyqda/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/thedivingshellyfish/jellyqda/actions/workflows/R-CMD-check.yaml) [![OpenSSF Best Practices](https://www.bestpractices.dev/projects/18405/badge)](https://www.bestpractices.dev/projects/18405) [![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/thedivingshellyfish/jellyqda/badge)](https://scorecard.dev/viewer/?uri=github.com/thedivingshellyfish/jellyqda) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/thedivingshellyfish/jellyqda/blob/main/LICENSE) [![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24657122.svg)](https://doi.org/10.5281/zenodo.24657122) [![Glass Box: Excellent](https://thedivingshellyfish.github.io/glassbox/badges/glassbox-excellent.svg)](GLASSBOX.md) [![ClearFOSS: exemplary](https://thedivingshellyfish.github.io/clearfoss/img/badge-exemplary.svg)](READABILITY.md)

Natürlich finde ich dieses Projekt so toll, dass ich mir selbst auf die Schulter klopfe und denke, ich sei einfach großartig ;) … aber ihr könnt die Badges hier gerne als Beispiel dafür nutzen, wie eure Projekte aussehen könnten :)

<img src="docs/screenshots/de/01-uebersicht.png" alt="jellyqda: Dokumente, Code-System, Dokument-Browser mit Codings, Memos und Summary-Grid" width="1440">

jellyqda ist ein kleines Werkzeug für die **qualitative Analyse von Interviews und
Feldnotizen**, entstanden für eine Masterarbeit. Du importierst Transkripte, baust ein
Kategoriensystem auf, markierst Textstellen, schreibst Memos und wertest aus. Alles
läuft **lokal auf deinem Rechner**, in RStudio oder im Browser, auf **Deutsch oder
Englisch**.

> 🤖 **Mit KI-Unterstützung entwickelt** (Claude, Mistral Vibe) – [wie und warum](#mit-ki-unterstützung-entwickelt--offen-gesagt)

| | |
|---|---|
| 🚀 **Installieren** | [Schritt für Schritt für dein System](https://thedivingshellyfish.github.io/jellyqda/de/#install) |
| 🎮 **Ausprobieren** | [Demo im Browser](https://thedivingshellyfish.github.io/jellyqda-demo/?lang=de) mit erfundenen Daten (der erste Start dauert ein, zwei Minuten) |
| 📖 **Anleitung** | [Wiki mit Screenshots](https://thedivingshellyfish.github.io/jellyqda/wiki/de/) · auch [im Repository](docs/wiki/de/Home.md) |
| 🔁 **Converter** | [Projekte aus anderer QDA-Software mitbringen](https://thedivingshellyfish.github.io/jellyqda-converter/de/) (REFI-QDA, z. B. QualCoder; MAXQDA & Co. noch nicht mit echten Dateien getestet) |
| 🧭 **Assistenz** | [qualitativ forschen, Schritt für Schritt](https://thedivingshellyfish.github.io/jellyqda-assistant/de/) |
| 🪼 **drift & play** | [spielerisch lernen, wie jellyqda funktioniert](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/de/) |
| 💬 **Kontakt** | [Discussions](https://github.com/thedivingshellyfish/jellyqda/discussions) · jellyqda {@} systemli.org · [Tauch mit ein](https://thedivingshellyfish.github.io/jellyqda/de/mitmachen/) |

> 🆕 **Version 0.12.0** ist das neueste Release ([was neu ist](NEWS.md)). Auf CRAN ist es noch nicht.
>
> ⚠️ **Du nutzt 0.11.0 oder älter? Bitte aktualisieren.** Diese Versionen haben bekannte
> Sicherheitsprobleme und können Text und Backups verlieren.
>
> ⚠️ **Du vergleichst Personen aus einem Gruppeninterview?** In 0.12.0 und älter lässt „Ein
> Fall je Sprecher\*in“ Absätze ohne Kürzel aus, und Vergleiche nach Fall können zu wenig
> zählen. Nimm bitte die Entwicklungsversion (r-universe) und klick dort noch einmal auf den
> Knopf: Das ergänzt, was fehlt. Lösch die Fälle nicht, sonst sind ihre Variablen weg.

<details>
<summary><b>Nach dem Update: bitte prüfen</b></summary>

Aktualisiere möglichst auch Shiny auf 1.16.1.

- **Namen beim Import ersetzt?** Namen, die über einen Zeilenumbruch liefen (oft in PDFs)
  oder im Dateinamen standen, wurden nicht ersetzt, und die Liste konnte sich selbst
  ausschalten. Such bitte in vorhandenen Projekten und im Ordner `originals/` nach Namen
  und Namensteilen. Was dann zu tun ist: [Wiki](https://thedivingshellyfish.github.io/jellyqda/wiki/de/Dokumente-importieren.html#pseudonymisieren-beim-import).
- **Eine Fallvariable namens `id`?** Sie hat Fälle in Code-Matrix, Bericht und Export
  vertauscht. Bitte erstelle sie neu.
- **R-Skripte:** Funktionen, die Dateien schreiben, wollen jetzt wissen, wohin, z. B.
  `qda_export("all", "exports")`.

</details>

<details>
<summary><b>Welche Version ist welche?</b></summary>

Stand: 27. Dezember 2026

- **0.12.0** ist das neueste Release, veröffentlicht auf GitHub. Es enthält die
  Änderungen, die CRAN nach 0.11.0 verlangt hat, und wird dort neu eingereicht.
- **0.12.0.90xx** sind Entwicklungsversionen: Korrekturen zwischen zwei Releases kommen
  zuerst dorthin. Du bekommst sie über r-universe oder das Installationsskript.
- Neue Releases gibt es höchstens einmal im Monat.

</details>

---

## Was jellyqda kann

- 🔒 **100 % offline:** keine Cloud, keine Uploads, DSGVO-freundlich; ein Projekt ist **eine Datei**
- 📄 **Import:** `.txt`, `.md`, `.docx`, `.pdf` und Umfragen (CSV, Excel), mit Pseudonymisierung
- 🏷️ **Kodieren mit der Maus:** Codes und Subcodes, Segmente, Memos, Kodierleitfaden
- 🔬 **Methoden:** deduktiv und induktiv, In-vivo-Codes, Zusammenfassung nach Mayring
- 👥 **Teamarbeit:** Fälle, Projekte zusammenführen, Intercoder-Übereinstimmung (Kappa, Alpha)
- 📊 **Auswerten:** Abfragen, Fallvergleich, Worthäufigkeiten, Heatmap, Code-Netzwerk
- 🖨️ **Bericht und Export:** A4-Bericht, CSV, Excel, Word, REFI-QDA (`.qdpx`) für MAXQDA, ATLAS.ti, NVivo und QualCoder
- ↩️ **Gefahrlos ausprobieren:** Rückgängig/Wiederholen, automatische Backups, lückenloses Protokoll

<details>
<summary><b>Alle Bereiche, jeweils mit Anleitung</b></summary>

| Bereich | Was du tust | Anleitung |
|---|---|---|
| **Codebaum** | Codes und Subcodes an einem farbigen „Faden“; Doppelklick benennt um, Σ zählt mit Subcodes | [Kodieren](docs/wiki/de/Kodieren.md) |
| **Kodieren** | Text markieren, die Kodier-Leiste erscheint; **Strg+1…9**, dann **1…9** für den Subcode; umkodieren, kommentieren, Ankerbeispiel | [Kodieren](docs/wiki/de/Kodieren.md) |
| **Überlappungen** | Stellen mit mehreren Codings sind grau mit Zahl; Maus darüber zeigt alle | [Kodieren](docs/wiki/de/Kodieren.md) |
| **Segmente** | Nach Absatz oder Sprecherwechsel; teilen und zusammenführen per Klick | [Segmente](docs/wiki/de/Segmente.md) |
| **Memos & Summary-Grid** | Vier Arten von Memos; eine thematische Zusammenfassung je Code und Dokument (Kuckartz) | [Memos](docs/wiki/de/Memos.md) |
| **Analysieren** | Kodierleitfaden, In-vivo, Codes zusammenführen, Suchtreffer codieren, Abfragen, Fallvergleich, Worthäufigkeiten, Stichwort im Kontext, Mayring | [Analysieren](docs/wiki/de/Analysieren.md) |
| **Fälle & Teamarbeit** | Fälle über Dokumente hinweg, Projekte im Team zusammenführen | [Fälle](docs/wiki/de/Faelle.md) · [Teamarbeit](docs/wiki/de/Teamarbeit.md) |
| **Intercoder-Übereinstimmung** | Blind-Kopie für eine zweite Person; Kappa, Alpha, Abweichungen mit *Zeigen* und *Übernehmen* | [Intercoder](docs/wiki/de/Intercoder-Uebereinstimmung.md) |
| **Grafiken** | Heatmap der Überschneidungen, Code-Netzwerk, Dokument-Portraits; als SVG speichern | [Grafiken](docs/wiki/de/Grafiken.md) |
| **Bericht & Export** | A4-Bericht mit Randspalte; CSV, Excel, Word, REFI-QDA (.qdpx) | [Auswerten & Export](docs/wiki/de/Auswerten-und-Export.md) |
| **Symbolleiste** | Speichern, Rückgängig, Bericht, Analyse, Export; Links zu Assistenz und Converter; Qualle = Dark Mode; DE/EN | [Die Oberfläche](docs/wiki/de/Die-Oberflaeche.md) |

</details>

---

## Installation (einmalig, ca. 5 Minuten)

Du brauchst [R](https://cran.r-project.org) ab Version 4.2, am besten mit
[RStudio](https://docs.posit.co/ide/user/download.html). Beides ist kostenlos. Kopiere
diese **eine Zeile** in die R-Konsole:

```r
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")
```

Das Skript installiert alles, prüft es und sagt dir, wie es weitergeht, auch wenn etwas
fehlt. Alle Befehle für dein System:
[Installationsanleitung](https://thedivingshellyfish.github.io/jellyqda/de/#install).

<details>
<summary><b>Andere Wege</b> (r-universe, ZIP-Datei, bestimmte Version, ohne Skript)</summary>

```r
# von r-universe: fertige Pakete für Windows und macOS, die übrigen Pakete
# von CRAN (https://thedivingshellyfish.r-universe.dev):
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"),
                 dependencies = TRUE)   # dependencies: auch die App-Pakete (shiny & Co.)

# aus einer heruntergeladenen ZIP-Datei (z. B. von der Releases-Seite):
options(jellyqda.install.path = "~/Downloads/jellyqda.zip")
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")

# eine bestimmte Version / einen Branch:
options(jellyqda.install.ref = "main")

# danach direkt eine Demo mit Beispiel-Interview starten:
options(jellyqda.install.start_app = TRUE)

# ganz ohne Skript, aus einem entpackten Ordner:
install.packages(c("DBI", "RSQLite", "digest", "fs", "htmltools", "jsonlite", "officer", "pdftools",
                   "readr", "stringi", "tibble", "zip", "shiny", "bslib", "fontawesome",
                   "readxl", "writexl"))
install.packages("pfad/zu/jellyqda", repos = NULL, type = "source")
```

**Linux:** R baut die Pakete dort selbst und braucht dafür einmalig
Systembibliotheken (PDF- und Word-Import, Schriften und Bilder für den
Word-Export, die App), unter Ubuntu/Debian/Pop!_OS/Mint:
`sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev`.
Das Installationsskript nennt den passenden Befehl für deine Distribution und
nimmt unter Ubuntu, Debian und Verwandten fertige Linux-Pakete vom Posit
Package Manager, dann muss nichts kompiliert werden.
</details>

---

## Los geht's in 3 Schritten

```r
library(jellyqda)
# 1. Projekt anlegen (oder später wieder öffnen)
qda_open("meine-arbeit.jellyqda")   
# 2. App starten: öffnet sich im Browser
qda_app()                           
# (qda_app(lang = "de") = deutsche Oberfläche)
```

3. In der App links bei **Dokumente** deine Transkripte importieren (oder
   per Drag & Drop hineinziehen), im **Code-System** mit **„+ Code“** erste
   Codes anlegen (und mit **„+ Subcode“** darunter), im Text markieren und auf
   einen Code klicken.

Beenden: rotes **X** am Ende der Symbolleiste (speichert Getipptes, Export + Backup) oder `Esc` in der
R-Konsole. Gespeichert wird ohnehin **sofort bei jeder Aktion**.

> 💡 **Ausprobieren ohne eigene Daten:**
> `qda_import(system.file("extdata", "interview_01.txt", package = "jellyqda"))`
> (ein kurzes, fiktives englisches Beispielinterview) oder die fiktiven Demo-Transkripte aus
> dem Ordner [`demo/`](demo/) (10 bis 120 Minuten, mit Zeitmarken, ideal für Segmente nach
> Sprecherwechsel). Alle Beispiel- und Demo-Dateien sind erfunden, siehe [`demo/README.md`](demo/README.md).

<details>
<summary><b>Tastenkürzel</b></summary>

| Kürzel | Wirkung |
|---|---|
| **Strg+1 … 9** | Text markiert: 1.–9. Code der Kodier-Leiste (kodiert oder klappt die Subcodes aus) |
| **1 … 9 / 0** | danach: Subcode wählen / nur den Code vergeben (**Esc** klappt zu) |
| **Doppelklick / F2** | Code im Codebaum umbenennen |
| **Strg+S** | Speichern + Backup |
| **Strg+M** | Textstellen-Memo zur Markierung |
| **Strg+Z / Strg+Y** | Rückgängig / Wiederholen |
| **Strg+Enter** | Memo speichern (im Memo-Feld) |
| **Esc** | Überlappungs-Liste schließen, Eingabe abbrechen |

Auf dem Mac jeweils **Cmd** statt Strg.

</details>

<details>
<summary><b>Deine Daten: Dateien, Backups, Datenschutz</b></summary>

- Ein Projekt ist **eine Datei** (`meine-arbeit.jellyqda`, SQLite). Daneben
  liegen `originals/` (unveränderte Originaldateien) und `exports/`.
- **Gespeichert wird sofort** bei jeder Aktion. **Speichern** (Strg+S) schreibt
  die Datei zusätzlich fest und legt ein Backup an.
- **Backups:** in der App mit „Speichern“, „Backup anlegen“ im Export-Menü und automatisch
  alle 25 Aktionen, als ZIP in `jellyqda-backups/` *außerhalb* des Projektordners. Die
  letzten 10 werden behalten. In R nennst du den Ordner: `qda_backup("../backups")`, oder
  `qda_open(..., backup_dir = "../backups")` für automatische.
- **Protokoll:** Jede Aktion wird mit Zeitstempel festgehalten
  (`qda_export("audit", "exports")`), praktisch für den Methodenteil.
- jellyqda baut **keine Netzwerkverbindung** auf; die App läuft nur auf
  `127.0.0.1` (dein eigener Rechner). Das wird in den Tests geprüft.
- **Interviewdaten gehören nicht in Git:** jellyqda legt keine
  `.gitignore` an. Trag dort selbst `*.jellyqda`, `originals/`, `exports/`,
  `jellyqda-backups/` und deine Transkripte ein.

Mehr: [Rückgängig & Sicherheit](docs/wiki/de/Rueckgaengig-und-Datensicherheit.md)

</details>

<details>
<summary><b>Auch ohne App: per R-Skript</b></summary>

Alles, was die App kann, geht auch als R-Code, praktisch für
reproduzierbare Auswertungen. Eine kommentierte Vorlage liegt in
[`inst/examples/jellyqda-vorlage.R`](inst/examples/jellyqda-vorlage.R)
(englisch: [`jellyqda-template.R`](inst/examples/jellyqda-template.R)).

```r
library(jellyqda)
qda_open("meine-arbeit.jellyqda")
qda_import(c("interview_01.docx", "interview_02.txt"), segments = "speaker")
qda_code_add("Berufsweg"); qda_code_add("KMU", parent = "Berufsweg")
qda_code(source = 1, segment = 3, code = "KMU", memo = "5 Jahre KMU")   # ganzes Segment
qda_code(source = 1, start = 120, end = 340, code = "Berufsweg")      # Zeichenbereich
qda_coding_recode(2, "KMU")   # Coding umkodieren (z. B. auf einen Subcode)
qda_code_set_color("Berufsweg", "#E69F00")   # Farbe der ganzen Code-Familie
qda_code_guide("KMU", definition = "...", rule = "...")   # Kodierleitfaden
qda_code_add("Teamklima")
qda_autocode("Kollegen", code = "Teamklima", scope = "segment")
qda_words(n = 30); qda_kwic("Familie"); qda_case_matrix("Rolle")
qda_memo_add("Nur explizite Aussagen codieren", code = "KMU", title = "Kodierregel")
qda_segments("KMU")      # alle Textstellen eines Codes (Tabelle)
qda_matrix()             # Codes × Dokumente
qda_stats()              # Fortschritt: wie viel ist codiert?
qda_intercoder_copy("kodierer_b.jellyqda")        # Blind-Kopie für eine zweite Person
qda_intercoder("kodierer_b.jellyqda")             # Kappa, Alpha, Übereinstimmung je Code
qda_intercoder_diff("kodierer_b.jellyqda")        # Abweichungen für die Konsens-Diskussion
qda_cooccurrence()                                # welche Codes kommen gemeinsam vor
qda_plot_network(file = "netzwerk.svg")           # Grafiken als SVG (auch: _cooccurrence, _portrait)
qda_export_qdpx("projekt.qdpx")                   # REFI-QDA-Datei für MAXQDA, ATLAS.ti, NVivo, QualCoder
qda_export("all", "exports")                      # CSV/Excel/Word/HTML nach exports/
qda_backup("backups")
```

Alle Funktionen: [Wiki: R-Funktionen](docs/wiki/de/R-Funktionen.md) bzw. `?qda_code` usw. in R
(die Hilfeseiten in R sind englisch).

</details>

Es klemmt? [Hilfe bei Problemen](docs/wiki/de/Hilfe-bei-Problemen.md) ·
[Erste Schritte](docs/wiki/de/Erste-Schritte.md)

---

## Für Entwickler:innen

<details>
<summary><b>Aufbau des Projekts</b></summary>

```
jellyqda/
├── DESCRIPTION / LICENSE / CITATION   # Paket-Metadaten (MIT)
├── install_jellyqda.R                 # Installationsskript (siehe oben)
├── R/                                 # R-Code, eine Datei pro Thema:
│   ├── open.R / schema.R / utils.R    #   Projekt öffnen, DB-Schema, Hilfsfunktionen
│   ├── import.R / sources.R           #   Import + Einfrieren, Dokumente + Variablen
│   ├── import_survey.R                #   Umfrage-Import (CSV / Excel)
│   ├── segments.R                     #   Segmente (Regeln, teilen, zusammenführen)
│   ├── codes.R / coding.R / memos.R   #   Code-System, Codings, Memos (4 Arten)
│   ├── render.R / view.R              #   Text mit Markierungen als HTML (App, Bericht, Viewer)
│   ├── history.R / undo.R / events.R  #   Rückgängig/Wiederholen, Protokoll
│   ├── summary.R / stats.R            #   Summary-Grid, Statistik, Matrix
│   ├── analysis.R / stopwords.R       #   Leitfaden, Zusammenführen, Auto-Codieren, Mayring, Wörter, KWIC, Fallvergleich; Stoppwörter (EN/DE)
│   ├── intercoder*.R                  #   Intercoder-Übereinstimmung, eine Datei je Funktion (Überblick: intercoder_stats.R)
│   ├── report_intercoder.R            #   Bericht-Abschnitt „Intercoder-Übereinstimmung“
│   ├── units.R                        #   Analyseeinheiten (für Intercoder, Überschneidungen, Portraits)
│   ├── cooccurrence.R / portrait.R    #   Daten der Grafiken
│   ├── query.R                        #   Abfragen: Codes mit UND / ODER / NICHT
│   ├── plot_svg.R + plot_*.R          #   Grafiken als SVG (Heatmap, Netzwerk, Portraits)
│   ├── report_visuals.R               #   Bericht-Abschnitte mit den Grafiken
│   ├── export_qdpx.R                  #   REFI-QDA-Export (.qdpx)
│   ├── export.R / backup.R            #   Export + HTML-Bericht, ZIP-Backups
│   ├── app.R / app_ui.R / app_helpers.R #   Shiny-App qda_app(): Einstieg, UI, Hilfsfunktionen
│   ├── app_server.R + app_server_*.R  #   Server der App, eine Datei je Thema (Dokumente, Codes, Memos ...)
│   ├── i18n.R / i18n_catalog_*.R      #   Sprache (Deutsch/Englisch) + englische Übersetzungen
│   └── addins.R                       #   RStudio-Addins (Backup, Statistik)
├── inst/app/www/css/ + js/           # Aussehen + Browser-Logik der App, nummerierte Dateien (Übersicht: README.md dort)
├── inst/extdata/                      # kurze Beispieldateien (fiktiv, englisch; README dort)
├── inst/examples/                     # kommentierte Vorlagen (deutsch + englisch)
├── vignettes/                         # Einführung (englisch)
├── tests/testthat/                    # Tests (testthat 3)
├── data-raw/                          # Skripte, die inst/extdata/ und die Demo-Transkripte erzeugen
├── demo/                              # fiktive Demo-Transkripte + Demo-Skripte (README dort)
├── dev/                               # Werkzeuge für Entwickler*innen: Stresstest (+ Ergebnisse), Website-Prüfung (dev/website/), Code-Karten (dev/depmap/)
└── docs/                              # Screenshots + Wiki (englisch; deutsch in de/)
```

**Architektur in einem Absatz:** Eine SQLite-Datei pro Projekt enthält alles
(Tabellen `sources`, `codes`, `codings`, `memos`, `segments`, `summaries`,
`events`, siehe `R/schema.R`). Der Text wird beim Import in
`sources.frozen_text` eingefroren; Codings, Textstellen-Memos und Segmente sind
1-basierte Zeichenpositionen in diesem Text. Die `qda_*()`-Funktionen lesen
und schreiben nur diese Datenbank und geben Tibbles zurück; die App ist eine
dünne Schicht darüber. Jede Änderung landet mit einem Vorher/Nachher-Schnappschuss
in `events`; daraus entstehen Protokoll-Export, Rückgängig und Wiederholen.
Wichtigste Regel (getestet): Der im Browser angezeigte Text ist **Zeichen für
Zeichen** identisch mit dem eingefrorenen Text, sonst würden Markierungen an
falscher Stelle gespeichert.

**Code-Karten:** eine interaktive Karte je Projekt, bei jedem Push neu gebaut: das
[R-Paket](https://thedivingshellyfish.github.io/jellyqda/de/architektur/)
(welche Datei welche aufruft, Tests, Wiki-Seiten, der ganze Paketbaum), die Website
sowie Assistenz, Converter, drift & play und Demo. Jede Datei ist mit GitHub verlinkt;
jede Karte hat „Hier anfangen“ und „Wo ändere ich was?“:
[alle Code-Karten](https://thedivingshellyfish.github.io/jellyqda/de/karten/)
(Generator in `dev/depmap/`).
</details>

<details>
<summary><b>Aussehen anpassen</b></summary>

| Was | Wo |
|---|---|
| Farben, Schriften, Abstände, Dark Mode | `inst/app/www/css/` (Dateien 01–12; Dark-Mode-Farbpalette als CSS-Variablen in `07-dark-mode.css`) |
| Verhalten im Browser (Markieren, Klicks, Tastenkürzel, Popover, Layout) | `inst/app/www/js/` (Dateien 01–21, Übersicht in `inst/app/www/README.md`) |
| Hauptfarbe + Schriftgröße | `bslib::bs_theme(primary = "#2c6fbb", font_scale = 0.82)` in `.jellyqda_ui()` (`R/app_ui.R`) |
| Beschriftungen | deutsch im Code als `.t("…")` (`R/app_*.R`, `R/export.R`), englisch in `R/i18n_catalog_*.R` (ein Test prüft, dass jede Beschriftung übersetzt ist) |
| Icons im vom Server erzeugten HTML | `<i class="fa-solid fa-NAME">`, Name in `.jq_icon_names()` eintragen (ein Test prüft das) |
| Code-Farben | in der App beim Anlegen oder `qda_code_add(color = "#...")` |

Nach Änderungen: Paket neu installieren (`devtools::install()`) und R neu starten.
</details>

<details>
<summary><b>Tests & Entwicklung</b></summary>

```r
pkgload::load_all(".")          # Entwicklungsversion laden
testthat::test_local(".")       # alle Tests (inkl. Offline-Garantie)
```

Fiktive Beispiel-Interviews (10, 30, 60 und 120 Minuten, mit Zeitmarken) liegen
in `demo/`, gut zum Ausprobieren von Import, Segmenten und Kodieren.

`R CMD check --as-cran` läuft bei jedem Push (GitHub Actions). R-Code muss ASCII
bleiben (Umlaute als `\u00e4` usw.). Kommentare im Code sind englisch. Siehe `CONTRIBUTING.md`.

**Woher wissen wir, dass es stimmt, und was sind die bekannten Grenzen?** Siehe
[VALIDITY.md](VALIDITY.md). Releases und Übergabe: [MAINTAINING.md](MAINTAINING.md)
(beides auf Englisch).
</details>

---

## Wie jellyqda entstanden ist

Ich schreibe gerade meine Masterarbeit und habe kein QDA-Werkzeug gefunden, das
zu meinen Bedürfnissen passt. Die Idee eines R-basierten Werkzeugs, inspiriert von
[RQDA](https://cran.r-project.org/package=RQDA), hat mich nicht mehr losgelassen – daraus ist jellyqda geworden.

<details>
<summary><b>Was mir dabei wichtig ist</b></summary>

- **Digitale Selbstständigkeit und Datenhoheit:** Interviews sind sensibel.
  jellyqda läuft vollständig auf dem eigenen Rechner – ohne Cloud, ohne Konto,
  ohne Lizenzkosten.
- **Echte Plattformunabhängigkeit:** Weil jellyqda auf R aufbaut, läuft es auf
  Linux, BSD und anderen Unix-Systemen, macOS und Windows.
- **Didaktik:** Qualitative Forschung verdient Werkzeuge, die offen und
  nachvollziehbar sind und beim Lernen helfen – vom Kodierleitfaden bis zum
  Protokoll jedes Arbeitsschritts.
- **Selbst programmieren lernen:** Mit jellyqda lerne ich programmieren und will
  den Code wirklich verstehen. Daraus ist auch
  [jellyqda drift & play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/de/) entstanden.

</details>

### Mit KI-Unterstützung entwickelt – offen gesagt

jellyqda entsteht mit KI-Unterstützung: mit **Claude** (Anthropic) und
**Mistral Vibe**. Ideen, Anforderungen aus der Forschungspraxis und die
Entscheidungen kommen von mir; ich lese und teste die Änderungen, bevor ich sie
übernehme, und bei jeder Änderung laufen über 300 automatische Tests.

<details>
<summary><b>Nachvollziehbar in den Commits</b></summary>

Commits, an denen Claude mitgeschrieben hat,
tragen „Claude“ als Autor oder eine `Co-Authored-By`-Zeile. Das ist bisher nicht
lückenlos: Frühere Versionen (bis 0.9.2), die ersten Fassungen von Converter,
Assistenz und drift & play sowie die Arbeit mit Mistral Vibe sind nicht einzeln
gekennzeichnet. Ein Commit der Demo stammt von **Codex** (OpenAI) und sagt das auch. Ab jetzt wird jeder KI-Beitrag im Commit genannt
(siehe [CONTRIBUTING.md](CONTRIBUTING.md)).

</details>

<details>
<summary><b>Danke 🪼</b></summary>

Ein großes Dankeschön an meine Mitentwickler:innen des Monats: **Claude** – bei
mir liebevoll *Klaus* – und **Vibe** – kurz *Vibi*. Klaus hat unermüdlich
mitgedacht, Tests geschrieben, Fehler aufgespürt (auch die eigenen) und nie die
Geduld verloren, wenn ich zum fünften Mal gefragt habe, wie ein Branch nach
`main` kommt. Vibi hat mit Tempo und frischen Ideen angepackt, wenn es knifflig
wurde. Ohne euch wäre jellyqda heute nicht da, wo es ist – und ich hätte viel
weniger gelernt. 🪼

</details>

---

## Lizenz & Zitieren

[MIT-Lizenz](LICENSE): frei nutzbar, veränderbar und teilbar. Wenn du jellyqda in einer
wissenschaftlichen Arbeit verwendest, zitiere es bitte (`citation("jellyqda")` in R):

> Pröhl, S. (2026). *jellyqda: RStudio-Native, Fully Offline Coding of Interview
> Transcripts* (Version 0.12.0) [R-Paket]. Zenodo.
> https://doi.org/10.5281/zenodo.24657122

<details>
<summary><b>Mehr zum Zitieren und zur Lizenzdatei</b></summary>

- Die DOI [10.5281/zenodo.24657122](https://doi.org/10.5281/zenodo.24657122) zeigt immer
  auf die neueste Version. Jedes Release seit 0.10.0 hat auf Zenodo zusätzlich eine
  eigene DOI.
- **Entwicklungsversion:** Gib diese DOI und die Version an, die
  `packageVersion("jellyqda")` zeigt (z. B. 0.12.0.9004); `citation("jellyqda")` macht das
  automatisch.
- GitHub zeigt unter „Cite this repository“ eine fertige Angabe (aus
  [CITATION.cff](CITATION.cff)).
- `LICENSE` enthält den vollen MIT-Text, damit GitHub die Lizenz anzeigt. CRAN will dort
  nur zwei Zeilen; `bash dev/cran-build.sh` baut das Paket für CRAN mit der Kurzfassung
  aus `dev/cran/LICENSE`. Deshalb meldet `R CMD check` direkt auf dem Repository
  „License stub is invalid DCF“: erwartet, kein Fehler.

</details>
