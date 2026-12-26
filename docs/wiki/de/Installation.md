> 🌐 [English](../Installation.md) · **Deutsch**

# Installation

Du brauchst das nur **einmal** zu machen. Danach läuft jellyqda ohne Internet.

## 1. R und RStudio installieren (falls noch nicht vorhanden)

- **R** (ab Version 4.2): <https://cran.r-project.org>
- **RStudio** (empfohlen, aber nicht nötig): <https://docs.posit.co/ide/user/download.html>

Beides ist kostenlos und läuft unter Windows, macOS und Linux.

## 2. jellyqda installieren: eine Zeile

Öffne RStudio (oder R) und füge in die **Konsole** ein:

```r
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"), dependencies = TRUE)
```

R lädt jellyqda und alle Pakete, die die App braucht, von
[r-universe](https://thedivingshellyfish.r-universe.dev) (fertige Pakete für
Windows und macOS). Beim ersten Mal dauert das ein paar Minuten. Sobald die
Konsole wieder das Zeichen `>` zeigt, bist du fertig.

**Unter Linux** vorher die Systembibliotheken installieren (siehe unten),
dann dieselbe Zeile.

## Linux: Systembibliotheken

Für den PDF- und Word-Import braucht R unter Linux einmalig ein paar
Systembibliotheken, z. B. für Ubuntu/Debian (im **Terminal**, nicht in R):

```bash
sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev
```

Die Befehle für andere Distributionen stehen in der
[Installationsanleitung auf der Website](https://thedivingshellyfish.github.io/jellyqda/de/#install).

## Alternative: das Installationsskript

Das Skript installiert alle Pakete, prüft die Installation und nennt den
genauen Befehl, falls eine Systembibliothek fehlt:

```r
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")
```

**Schneller unter Ubuntu, Debian, Pop!_OS und Mint:** Dort installiert das
Skript fertige Linux-Pakete vom [Posit Package Manager](https://packagemanager.posit.co/),
statt alles zu kompilieren (Minuten statt einer halben Stunde).

Optionen, vor `source(...)` setzen:

```r
# aus einer heruntergeladenen ZIP-Datei (siehe Releases; ohne Internet geht es nur,
# wenn die anderen Pakete schon installiert sind):
options(jellyqda.install.path = "~/Downloads/jellyqda.zip")

# einen bestimmten Branch oder Tag installieren:
options(jellyqda.install.ref = "main")

# nach der Installation direkt eine Demo starten:
options(jellyqda.install.start_app = TRUE)

# Linux: aus dem Quellcode bauen statt fertige Pakete nehmen:
options(jellyqda.install.binaries = FALSE)
```

## Aktualisieren

In RStudio zuerst **Session → Restart R** (damit keine alte Version geladen
ist), dann dieselbe `install.packages(...)`-Zeile wie oben noch einmal
ausführen.

> ⚠️ Vor dem ersten Öffnen eines bestehenden Projekts mit einer neuen Version:
> mit der alten Version ein Backup anlegen, in der App über **Export ▾ → Backup
> anlegen** oder mit `qda_backup("backups")`.

Weiter mit: **[Erste Schritte](Erste-Schritte.md)**
