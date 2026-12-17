# Glass Box self-assessment

Glass Box checks itself against its own criteria.
Criteria: <https://thedivingshellyfish.github.io/glassbox/criteria/>

- **Project:** Glass Box · No double black box
- **Criteria version:** 0.1
- **Checked on:** 2026-12-16, by Shelly Pröhl
- **Level reached:** Plus

This is a self-assessment, not a certification. Every tick links to its evidence,
so anyone can check it. Repeat the check with every release.
The levels build on each other: Plus includes Maxim, Excellent includes Plus.

## Maxim – all five required

- [x] **1. Imprint and accountability:** a clearly reachable person or organisation is responsible.\
  Evidence: [imprint](https://thedivingshellyfish.github.io/glassbox/imprint/), [`CITATION.cff`](CITATION.cff)
- [x] **2. Open source:** the complete source code is open to read.\
  Evidence: this repository, including the [build workflow](.github/workflows/website.yml)
- [x] **3. Public repository:** the code is in a public repository and its history can be followed.\
  Evidence: [commit history](https://github.com/thedivingshellyfish/glassbox/commits/main)
  - [x] AI use is disclosed: *that* and *how* AI was used. Evidence: [`AI_DISCLOSURE.md`](AI_DISCLOSURE.md), [AI disclosure](https://thedivingshellyfish.github.io/glassbox/ai-disclosure/)
  - [x] A short ethics reflection on the use of AI. Evidence: [`AI_DISCLOSURE.md` › Reflection](AI_DISCLOSURE.md#reflection)
  - [x] It is stated how the code is checked (community, tests, audits, peer review). Evidence: [`AI_DISCLOSURE.md` › How the project is checked](AI_DISCLOSURE.md#how-the-project-is-checked)
- [x] **4. Free licences:** code and content are under a free licence.\
  Evidence: code [MIT](LICENSE), content [CC0 1.0](LICENSE-CONTENT.md)
- [x] **5. No paywall, no data trading:** free to use, usage data is not sold or monetised.\
  Evidence: [privacy statement](https://thedivingshellyfish.github.io/glassbox/imprint/#privacy): no cookies, no tracking, no analytics

## Plus – Maxim and

- [x] **6. Privacy first:** it is stated that the software sends nothing over the network,
  or exactly what, where, when, why, and how to switch it off.\
  Evidence: [privacy statement](https://thedivingshellyfish.github.io/glassbox/imprint/#privacy): the site loads nothing from other servers;
  hosting by GitHub Pages is named under [Hosting](https://thedivingshellyfish.github.io/glassbox/imprint/#hosting)

## Excellent – Plus and

- [x] **7. ORCID:** the person responsible can be identified through ORCID.\
  Evidence: [0009-0007-8371-9465](https://orcid.org/0009-0007-8371-9465), also in [`CITATION.cff`](CITATION.cff)
- [x] **8. Zenodo:** releases are archived on Zenodo with a DOI.\
  Evidence: pending, the first release (v0.1.0) is not archived yet

## Badge

[![Glass Box: Excellent](https://thedivingshellyfish.github.io/glassbox/badges/glassbox-excellent.svg)](GLASSBOX.md)
