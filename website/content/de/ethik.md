---
title: "KI & Verantwortung"
description: "Wie jellyqda mit KI entsteht, warum in der Auswertung keine KI steckt, drei Ebenen digitaler Souveränität und offene Fragen zum Mitdiskutieren."
url: /de/ethik/
translationKey: ethics
eyebrow: Ethik
heading: "KI, Souveränität und Verantwortung"
wrap_class: eth
css: [ethics]
og: { image: ethics-de.png, alt: "KI, Souveränität und Verantwortung bei jellyqda" }
toc:
  - { id: zwei-fragen, title: "Zwei Fragen" }
  - { id: souveraenitaet, title: "Souveränität" }
  - { id: positionen, title: "Positionen" }
  - { id: diskussion, title: "Zur Diskussion" }
  - { id: was-jellyqda-tut, title: "Was jellyqda tut" }
  - { id: zitieren, title: "Zitieren" }
  - { id: offenlegen, title: "KI-Hilfe offenlegen" }
# Englische Seite: content/en/ethics.md – beide zusammen ändern.
---
jellyqda entsteht mit Unterstützung von KI, und das sage ich offen. Diese
Seite erklärt, was das für mich und für euch bedeutet und was nicht, wo ich
Spannungen sehe und welche Fragen ich noch nicht beantworten kann. Sie ist
eine Einladung zum Mitdenken und Mitmachen.
{.lede}

{{< toc >}}

{{< section id="zwei-fragen" title="Zwei Fragen, die man auseinanderhalten sollte" >}}
{{< group qpair >}}
{{< qcard yes "Wird die Software mit KI gebaut?" "Ja" >}}
Ich entwickle jellyqda mit **Claude** (Anthropic) und **Mistral Vibe**. Ideen,
Anforderungen aus der Forschungspraxis und Entscheidungen kommen von mir. Ich
lese und teste jede Änderung und lerne den Code selbst.
{{< /qcard >}}

{{< qcard no "Wertet die Software mit KI aus?" "Nein" >}}
jellyqda kodiert, zählt und vergleicht nach festen, nachvollziehbaren Regeln.
Es gibt keine KI in der Auswertung, und das R-Paket baut von sich aus keine
Verbindung ins Internet auf: Interviews verlassen nie den eigenen Rechner.
{{< /qcard >}}
{{< /group >}}

{{< box callout >}}
Viele Bedenken gegen KI in der Forschung betreffen die Auswertung und die
Weitergabe von Daten. **Wer mit jellyqda kodiert, gibt keine Daten an eine
KI.**
{{< /box >}}
{{< /section >}}

{{< section id="souveraenitaet" title="Drei Ebenen digitaler Souveränität" >}}
Souveränität heißt hier: selbst entscheiden können, ohne von anderen abhängig
zu sein. Dabei lohnt sich die Frage, **worauf** sich das bezieht: auf die
Software, mit der ihr arbeitet, oder auf das Projekt, in dem sie entsteht. Das
sind zwei verschiedene Paar Schuhe.

{{< group levels >}}
{{< level scope="Betrifft: die Nutzung" title="Daten" q="Wer hat die Interviews?"
          rating="strong" label="Stark" >}}
jellyqda läuft frei in R auf eurem eigenen Rechner. Das Projekt ist eine Datei
bei euch (SQLite), nicht ein Konto bei einem Anbieter. Namen lassen sich schon
beim Import pseudonymisieren, und ein Audit-Trail hält fest, was im Projekt
geändert wurde. Für all das braucht es weder GitHub noch ein Konto noch KI.

Eure Daten sind nicht eingesperrt: Das ganze Projekt lässt sich im offenen
Austauschformat REFI-QDA (.qdpx) exportieren, Tabellen und Berichte als CSV,
Excel oder Word. Der REFI-QDA-Export wird bei jeder Änderung gegen das
offizielle Schema geprüft. Ein Test hin und zurück mit QualCoder (Export,
Import in QualCoder, Vergleich) läuft in den Tests von jellyqda-converter,
sobald sich der Converter ändert oder wenn er von Hand gestartet wird, gegen die
aktuelle Entwicklungsversion von jellyqda. Er ist eine Frühwarnung, keine
Garantie: Wie gut QualCoder das Format unterstützt, ändert sich von Version zu
Version. Mit echten Importen in MAXQDA, ATLAS.ti oder NVivo ist der Export noch
nicht erprobt. Segmente, das Summary-Grid und der Audit-Trail haben im Format keinen
Platz und bleiben in jellyqda.

Die Grenze: Was auf eurem Rechner mit der Datei passiert, liegt bei euch. Wer
den Projektordner automatisch in eine Cloud spiegelt (OneDrive, iCloud,
Dropbox), gibt die Daten eben doch weiter.
{{< /level >}}

{{< level scope="Betrifft: das Projekt" title="Infrastruktur" q="Wo liegt der Code, wem gehört die Plattform?"
          rating="weak" label="Kompromiss" >}}
Der Code liegt öffentlich auf GitHub, und GitHub gehört Microsoft. Das ist
eine bewusste Wahl: GitHub ist die größte Plattform. Dort finden sich
Menschen, das Projekt wird sichtbar, und gerade bei ersten Projekten gibt es
dort viel Unterstützung.

Davon hängt die Zusammenarbeit ab, nicht die Nutzung. Mit Git hat jede Kopie
den ganzen Code samt Geschichte; ich könnte auch ganz lokal weiterarbeiten
oder umziehen. Issues und Discussions hängen allerdings an GitHub. Und die
gemeinnützige Alternative Codeberg schließt überwiegend KI-geschriebene
Projekte aus.
{{< /level >}}

{{< level scope="Betrifft: das Bauen" title="Gestaltung" q="Wer bestimmt, was ein Werkzeug kann?"
          rating="new" label="Neu möglich" >}}
Mit KI können Fachpersonen Werkzeuge nach den Logiken ihrer eigenen Profession
bauen, statt sich nach kommerzieller Software zu richten. jellyqda ist aus
einer Masterarbeit entstanden: Kodierleitfaden mit Definition, Ankerbeispiel
und Kodierregel, Zusammenfassung nach Mayring, Deutsch und Englisch
gleichberechtigt. Das sind Entscheidungen aus der Forschungspraxis, nicht aus
einem Produktplan.

Gestalten können auch andere: Der Code steht unter MIT-Lizenz und darf
angepasst und weitergebaut werden. Wünsche aus der Praxis kommen über Issues
und Discussions ins Projekt, und [drift &
play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/de/) senkt
die Schwelle, den Code zu verstehen und selbst zu ändern.

Die Grenze: Das Bauen hängt noch an KI-Diensten großer Anbieter. Das fertige
Werkzeug nicht, es läuft auch dann weiter, wenn es diese Dienste morgen nicht
mehr gibt.
{{< /level >}}
{{< /group >}}

{{< box callout >}}
**Kurz gesagt:** Wer jellyqda nutzt, ist unabhängig. Abhängig ist das Bauen:
von GitHub und von KI-Anbietern.
{{< /box >}}
{{< /section >}}

{{< section id="positionen" title="Positionen im Feld" >}}
Wie gehen Wissenschaft und Open-Source-Gemeinschaft mit KI um? Drei Positionen
zeigen die Spannbreite.

{{< group positions >}}
{{< position num="1" stance="Meiden und eng begrenzen" title="*Qualitative Psychology* (APA)" >}}
Die Fachzeitschrift rät seit Januar 2026, KI beim Schreiben wissenschaftlicher
Artikel ganz zu vermeiden. Sie benennt acht Bedenken: erfundene Inhalte und
Quellen, Verzerrungen, fehlende Reflexivität, Modelle, die mit KI-erzeugten
Daten trainiert werden, ungeklärte Herkunft der Trainingsdaten, Aneignung
fremder Arbeit, Umweltkosten und soziale Gerechtigkeit. Artikel, bei denen KI
für Literaturrecherche, Methodentexte, **Erhebung oder Auswertung von Daten**,
die Beschreibung oder Interpretation von Ergebnissen oder als ungeprüfte
Quelle genutzt wurde, veröffentlicht sie nicht. Vertrauliche Daten sollen
nicht in KI-Programme gelangen, die Daten speichern.

[Richtlinie der APA lesen](https://www.apa.org/pubs/journals/qua/ai-policy)
{.src}
{{< /position >}}

{{< position num="2" stance="Offenlegen und verantworten" title="*Journal of Open Source Software* (JOSS)" >}}
JOSS erlaubt generative KI für die meisten Teile einer Einreichung, verlangt
aber eine **Offenlegung** („AI usage disclosure“). Wer einreicht, bestätigt,
KI-Ergebnisse geprüft und die wesentlichen Entscheidungen selbst getroffen zu
haben. Unvollständige Offenlegung kann als Verstoß gegen die Forschungsethik
gelten.

[Richtlinien von JOSS](https://joss.readthedocs.io/en/latest/policies.html) ·
[Blogbeitrag, Januar
2026](https://blog.joss.theoj.org/2026/01/preparing-joss-for-a-generative-ai-future)
{.src}
{{< /position >}}

{{< position num="3" stance="Ausschließen auf Plattform-Ebene" title="Codeberg" >}}
Codeberg, ein gemeinnütziger Verein aus Berlin, hat 2026 per
Mitgliederversammlung beschlossen, Projekte auszuschließen, die überwiegend
aus KI-geschriebenem Code bestehen. Begründung: ein unklarer
Urheberrechtsstatus und zu wenig Schutz vor schädlichem Code. Damit dürfte
jellyqda dort nicht liegen.

[Änderung der
Nutzungsbedingungen](https://codeberg.org/Codeberg/org/commit/71149c7fc95ccfeae36109b5cddca339e4aa1473)
{.src}
{{< /position >}}

{{< position num="🪼" stance="Ausgleichen, offenlegen, gegenprüfen" title="Meine Position" mine="true" >}}
Ich teile die Sorgen hinter diesen Positionen, aber nicht die Radikalität
eines grundsätzlichen Verzichts. Wissenschaft ist für viele ein prekäres
Arbeitsfeld: Projekte hangeln sich von Finanzierung zu Finanzierung, Forschung
soll schnell, gründlich und günstig sein, und wer keine Hilfskräfte, kein
Budget und keine Lizenzen hat, ist im Nachteil. KI kann hier Lasten
ausgleichen: beim Zusammenfassen von Texten, bei einer Vorrecherche, bei einer
lokal laufenden und gegengeprüften Transkription oder eben beim Bauen eines
eigenen, offenen Werkzeugs.

Dafür gelten für mich klare Bedingungen:

{{< checklist >}}
- **Offenlegen:** Jeder KI-Beitrag zu jellyqda wird genannt.
- **Gegenprüfen:** Kein KI-Ergebnis ungeprüft übernehmen, keine Quelle ungeprüft
  zitieren.
- **Lokal, wenn Daten im Spiel sind:** Interviewdaten gehören in keinen
  Cloud-Dienst.
- **Keine KI in der Auswertung:** Deuten und Interpretieren bleibt Arbeit von
  Menschen.
- **Verantwortung bleibt bei mir:** auch für Code, den ich nicht selbst getippt
  habe.
{{< /checklist >}}

{{< box counter >}}
**Die Kehrseite:** Wenn KI Forschung billiger macht, kann der Druck steigen,
in derselben Zeit mehr zu liefern. Dann gleicht sie Lasten nicht aus, sondern
verschiebt sie.
{{< /box >}}
{{< /position >}}
{{< /group >}}
{{< /section >}}

{{< section id="diskussion" title="Zur Diskussion" >}}
Auf diese Fragen habe ich keine fertige Antwort. Ich würde gern hören, wie ihr
sie seht.

{{< group disc >}}
{{< question label="Frage 1 · Souveränität" discussion="35" note="Zum Weiterdenken: die [drei Ebenen](#souveraenitaet) oben."
  ask="Welche Souveränität zählt für die Forschung: über die Daten, die Infrastruktur oder die Gestaltung eigener Werkzeuge?" >}}
Mit KI kann eine Fachperson ein Werkzeug nach den Logiken ihrer eigenen
Profession bauen und jede Person entsprechend ihrer Lebenswelt. Das Bauen
hängt aber (häufig) an KI-Diensten bei großen Anbietenden. Initiativen wie
Codeberg schließen wiederum überwiegend KI-programmierte Projekte aus.
{{< /question >}}

{{< question label="Frage 2 · Verantwortung und Vertrauen" discussion="37"
  ask="Welche Bedingungen müssen für dich erfüllt sein, damit sensible Daten von einem mit KI co-programmierten Programm verarbeitet werden dürfen? Reichen Offenlegung, Tests und offener Quellcode?" >}}
Eine Person, so wie ich, baut mit KI ein Werkzeug für sensible Interviewdaten.
Interviews enthalten oft sehr Persönliches, und wer sie verarbeitet, trägt
Verantwortung gegenüber den Menschen, die sie gegeben haben. Bei kommerzieller
QDA-Software vertrauen wir meist Code, den niemand von außen einsehen kann.
Bei jellyqda ist der Code offen und getestet, und es ist offengelegt, dass
Teile davon mit KI geschrieben wurden.
{{< /question >}}
{{< /group >}}

Die Diskussionen gibt es auch auf Englisch
([#36](https://github.com/thedivingshellyfish/jellyqda/discussions/36),
[#38](https://github.com/thedivingshellyfish/jellyqda/discussions/38)). Du
brauchst dafür ein kostenloses GitHub-Konto. Ohne Konto: jellyqda {@}
systemli.org
{.small}
{{< /section >}}

{{< group twocol "was-jellyqda-tut" >}}
{{< section class="box" title="Was jellyqda dafür tut" >}}
- **Offenlegung:** Commits, an denen Claude mitgeschrieben hat, tragen „Claude“
  als Autor oder eine `Co-Authored-By`-Zeile. Ehrlich: Frühere Versionen (bis 0.9.2),
  die ersten Fassungen von Converter, Assistenz und drift & play sowie die
  Arbeit mit Mistral Vibe sind noch nicht einzeln markiert. Ein Commit der Demo
  stammt von **Codex** (OpenAI) und sagt das auch. Ab jetzt wird jeder KI-Beitrag
  genannt.
- **Prüfen:** Bei jeder Änderung laufen über 300 automatische Tests auf Linux,
  macOS und Windows, und der REFI-QDA-Export wird gegen das offizielle Schema
  geprüft.
- **Daten schützen:** keine Netzverbindungen, kein Konto, keine Cloud, keine KI
  bei der Nutzung, Pseudonymisieren beim Import.
- **Verstehen:** [drift &
  play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/de/)
  erklärt den Code in 46 Lektionen, damit andere nachvollziehen können, was
  jellyqda tut, und dabei programmieren lernen.
{{< /section >}}

{{< section class="box open" title="Was offen bleibt" >}}
- **Verstehe ich jede Zeile?** Daran arbeite ich, aber es bleibt ein Ziel, kein
  Zustand.
- **Ein-Personen-Projekt:** Es braucht Mitbauende, die mitprüfen. Bisher helfen
  Freund\*innen und Familie. [Tauch mit ein](../mitmachen/).
- **Urheberrecht:** Ob und wie KI-erzeugter Code geschützt ist, ist ungeklärt;
  nach deutschem Recht sind nur persönliche geistige Schöpfungen Werke (§ 2 Abs.
  2 UrhG). Für ein Projekt unter MIT-Lizenz ist das weniger dramatisch, als es
  klingt, aber eine offene Frage.
- **Umweltkosten und soziale Gerechtigkeit:** KI verbraucht Strom, Wasser und
  Rohstoffe, und die Lasten tragen oft andere als die, die profitieren.
{{< /section >}}
{{< /group >}}

{{< section id="zitieren" title="jellyqda zitieren" >}}
Jedes Release seit 0.10.0 hat eine dauerhafte DOI auf Zenodo. Die Concept-DOI führt
immer zum neuesten; für eine Entwicklungsversion diese DOI und die Versionsnummer
angeben:

{{< copy conceptdoi >}}10.5281/zenodo.24657122{{< /copy >}}

Nach APA, zum Beispiel:

{{< cite >}}

In R: `citation("jellyqda")`. Auf GitHub zeigt der Knopf „Cite this
repository“ dieselben Angaben.
{.small}
{{< /section >}}

{{< section id="offenlegen" title="KI-Hilfe in der eigenen Arbeit offenlegen" >}}
Für Studierende und Forschende, die selbst mit KI arbeiten:

- **Zuerst die Regeln vor Ort prüfen:** Prüfungsordnung, Betreuung, Zeitschrift.
  Sie gehen weit auseinander (siehe [oben](#positionen)).
- **Als Quelle zitieren,** wenn Inhalte aus einem KI-Chat übernommen,
  paraphrasiert oder zitiert werden (APA: Hersteller als Autor, Datum, Titel,
  Beschreibung, URL; [APA
  Style](https://apastyle.apa.org/blog/cite-generative-ai-references)).
- **Offenlegen statt zitieren,** wenn KI beim Arbeiten geholfen hat, zum
  Beispiel im Methodenteil oder in einer Fußnote: wofür, mit welchem Werkzeug,
  wie geprüft.
- **Keine Daten von Teilnehmenden** in KI-Dienste geben, die Daten speichern.

Mehr dazu in der
[Assistenz](https://thedivingshellyfish.github.io/jellyqda-assistant/de/),
Modul „Transkription, Datenschutz & Ethik“.
{{< /section >}}

🪼 Stand: Dezember 2026. Diese Seite wird mitwachsen, wenn sich Regeln,
Werkzeuge oder meine Sicht ändern. Diese Seite speichert nichts über dich und
lädt nichts von anderen Servern.
{.ethnote}
