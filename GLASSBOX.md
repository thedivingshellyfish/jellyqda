# Glass Box self-assessment

jellyqda checked against the Glass Box criteria.
Criteria: <https://thedivingshellyfish.github.io/glassbox/criteria/>

- **Project:** jellyqda
- **Criteria version:** 0.1
- **Checked on:** 2026-12-17, by Shelly Pröhl
- **Level reached:** Excellent

This is a self-assessment, not a certification. Every tick links to its evidence,
so anyone can check it. Repeat the check with every release.
The levels build on each other: Plus includes Maxim, Excellent includes Plus.

## Maxim – all five required

- [x] **1. Imprint and accountability:** a clearly reachable person or organisation is responsible.\
  Evidence: [legal notice](https://thedivingshellyfish.github.io/jellyqda/impressum/), [`CITATION.cff`](CITATION.cff), contact in the [README](README.md)
- [x] **2. Free Open source:** the complete source code is open to read.\
  Evidence: MIT licence ([`LICENSE`](LICENSE)); this repository: the R package ([`R/`](R/)), the app ([`inst/`](inst/)) and the website ([`website/`](website/))
- [x] **3. Public repository:** the code is in a public repository and its history can be followed.\
  Evidence: [commit history](https://github.com/thedivingshellyfish/jellyqda/commits/main), [NEWS.md](NEWS.md)
  - [x] AI use is disclosed: *that* and *how* AI was used. Evidence: [README › Developed with AI assistance – openly](README.md#developed-with-ai-assistance--openly), [CONTRIBUTING.md](CONTRIBUTING.md)
  - [x] A short ethics reflection on the use of AI. Evidence: [AI & responsibility](https://thedivingshellyfish.github.io/jellyqda/ethics/)
  - [x] It is stated how the code is checked (community, tests, audits, peer review). Evidence: [README › Developed with AI assistance – openly](README.md#developed-with-ai-assistance--openly): more than 300 automated tests on every change ([`tests/`](tests/), [R-CMD-check](.github/workflows/R-CMD-check.yaml))
- [x] **4. Free licences:** code and content are under a free licence.\
  Evidence: [MIT licence](LICENSE)
- [x] **5. No paywall, no data trading:** free to use, usage data is not sold or monetised.\
  Evidence: [README](README.md): free to use, 100 % offline, no cloud, no account, no licence fees

## Plus – Maxim and

- [x] **6. Privacy first:** it is stated that the software sends nothing over the network,
  or exactly what, where, when, why, and how to switch it off.\
  Evidence: [wiki › Privacy](docs/wiki/Undo-and-data-safety.md#privacy): no internet connection, checked by the automatic tests

## Excellent – Plus and

- [x] **7. ORCID:** the person responsible can be identified through ORCID.\
  Evidence: [0009-0007-8371-9465](https://orcid.org/0009-0007-8371-9465), in [`CITATION.cff`](CITATION.cff)
- [x] **8. Zenodo:** releases are archived on Zenodo with a DOI.\
  Evidence: [10.5281/zenodo.24657122](https://doi.org/10.5281/zenodo.24657122) (all versions), latest release 0.11.0: [10.5281/zenodo.24848329](https://doi.org/10.5281/zenodo.24848329)

## Badge

[![Glass Box: Excellent](https://thedivingshellyfish.github.io/glassbox/badges/glassbox-excellent.svg)](GLASSBOX.md)
