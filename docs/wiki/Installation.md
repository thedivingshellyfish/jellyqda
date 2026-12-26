> 🌐 **English** · [Deutsch](de/Installation.md)

# Installation

You only need to do this **once**. Afterwards jellyqda runs without internet.

## 1. Install R and RStudio (if you do not have them yet)

- **R** (version 4.2 or newer): <https://cran.r-project.org>
- **RStudio** (recommended, but not required): <https://docs.posit.co/ide/user/download.html>

Both are free and run on Windows, macOS and Linux.

## 2. Install jellyqda: one line

Open RStudio (or R) and paste into the **console**:

```r
install.packages("jellyqda", repos = c("https://thedivingshellyfish.r-universe.dev", "https://cloud.r-project.org"), dependencies = TRUE)
```

R downloads jellyqda and all packages the app needs from
[r-universe](https://thedivingshellyfish.r-universe.dev) (ready-made packages
for Windows and macOS). The first time this takes a few minutes. When the
console shows the `>` prompt again, you are done.

**On Linux** install the system libraries first (see below), then the same
line.

## Linux: system libraries

For PDF and Word import R needs a few system libraries on Linux, once, e.g.
for Ubuntu/Debian (in a **terminal**, not in R):

```bash
sudo apt install build-essential cmake libpoppler-cpp-dev libxml2-dev libssl-dev libcurl4-openssl-dev libfontconfig1-dev libfreetype-dev libharfbuzz-dev libfribidi-dev libpng-dev libjpeg-dev libtiff-dev libwebp-dev libuv1-dev zlib1g-dev libicu-dev
```

The commands for other distributions are in the
[install guide on the website](https://thedivingshellyfish.github.io/jellyqda/#install).

## Alternative: the installation script

The script installs all packages, checks the installation and names the
exact command if a system library is missing:

```r
source("https://raw.githubusercontent.com/thedivingshellyfish/jellyqda/main/install_jellyqda.R")
```

**Faster on Ubuntu, Debian, Pop!_OS and Mint:** there the script installs
ready-made Linux packages from the [Posit Package Manager](https://packagemanager.posit.co/)
instead of compiling everything (minutes instead of half an hour).

Options, set before `source(...)`:

```r
# from a downloaded ZIP file (see the releases; without internet this only works if
# the other packages are installed already):
options(jellyqda.install.path = "~/Downloads/jellyqda.zip")

# install a particular branch or tag:
options(jellyqda.install.ref = "main")

# start a demo right after the installation:
options(jellyqda.install.start_app = TRUE)

# Linux: build from source instead of ready-made packages:
options(jellyqda.install.binaries = FALSE)
```

## Updating

In RStudio first **Session → Restart R** (so no old version is loaded), then
run the same `install.packages(...)` line as above again.

> ⚠️ Before opening an existing project with a new version for the first time:
> make a backup with the old version: **Export ▾ → Create backup** in the app or
> `qda_backup("backups")`.

Next: **[First steps](First-steps.md)**
