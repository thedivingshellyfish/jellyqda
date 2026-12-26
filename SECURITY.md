# Security policy

> 🇩🇪 Kurz auf Deutsch: Sicherheitslücken bitte **nicht** in einem
> öffentlichen Issue melden, sondern vertraulich über
> [„Report a vulnerability“](https://github.com/thedivingshellyfish/jellyqda/security/advisories/new)
> oder per Mail an jellyqda {@} systemli.org. Meldungen auf Deutsch sind
> willkommen. Du bekommst innerhalb einer Woche eine Antwort.
>
> **Bis 0.12.0 da ist, nimm bitte die Entwicklungsversion (ab 0.11.0.9034).** 0.10.0 und
> 0.11.0 haben bekannte Sicherheitsprobleme, die auf `main` behoben sind
> ([NEWS](NEWS.md#in-short)).

jellyqda is used for research data: interview transcripts, field notes and
names of participants. A bug that could expose such data, or let a file run
code it should not, is taken seriously – thank you for reporting it
responsibly.

## Reporting a vulnerability

Please **do not open a public issue or discussion**. Instead:

1. **GitHub (preferred):** [Report a vulnerability](https://github.com/thedivingshellyfish/jellyqda/security/advisories/new)
   (Security tab → "Report a vulnerability"). The report stays private
   until a fix is published.
2. **E-mail:** jellyqda {@} systemli.org, subject "Security".

Helpful to include: the version (`packageVersion("jellyqda")`), your
operating system, what an attacker could do, and steps or a small file to
reproduce it. **Never send real research data** – a made-up example is
enough.

For vulnerability databases, the CPE identifier of jellyqda is
`cpe:2.3:a:thedivingshellyfish:jellyqda:*:*:*:*:*:*:*:*`.

What happens then (jellyqda is maintained by one person, so these are
aims, not promises):

- a first answer **within 7 days**;
- an assessment and, if it is a vulnerability, a plan within 14 days;
- a fix in the development version on `main` (and r-universe), then a
  release on CRAN, and a GitHub security advisory that names you if you
  wish;
- please give us **90 days** before you publish details, or less once the
  fix is released.

## Supported versions

| Version | Security fixes |
|---|---|
| development version on `main` (r-universe, install script) | ✅ |
| latest release (CRAN / GitHub release) | ✅ |
| older versions | ❌ – please update |

**Until 0.12.0 is out, please use the development version (0.11.0.9034 or newer).**
0.10.0 and 0.11.0 have known security problems: prepared project files, other websites
with an old shiny, and real names left by pseudonymising. They are fixed on `main`; the
list is in [NEWS, "In short"](NEWS.md#in-short), published advisories are under
[Security](https://github.com/thedivingshellyfish/jellyqda/security/advisories).

## What counts

jellyqda runs **on your own computer and offline**: the app listens only on
`127.0.0.1`, projects are SQLite files, and jellyqda sends nothing anywhere
(the links to the web tools only open when you click them). In scope
are, for example:

- a project file, import file (TXT, DOCX, PDF, XLSX, CSV, REFI-QDA/QDPX) or
  code system that runs code, writes outside the expected folders or
  crashes R in a way that loses data;
- texts, codes or memos that end up as active HTML/JavaScript in the app,
  the HTML report or the exports (cross-site scripting);
- the app being reachable from other computers without the user choosing so
  (`qda_app(host = ...)`);
- a page of another website that connects to the running app;
- pseudonymisation that leaves the original names somewhere they should
  not be (export, report, backup, undo history);
- the install script (`install_jellyqda.R`) or the website and the web
  tools of the family (assistant, converter, drift & play, demo) loading
  code from places they should not.

Not a vulnerability: someone who already has access to your computer or to
your project file can read it – jellyqda does not encrypt projects; protect
them like any other research data (encrypted disk, access rights).
Problems in R itself or in other packages please report to them; if
jellyqda uses them unsafely, tell us.

Thank you for helping to keep research data safe. 🪼
