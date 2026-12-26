---
title: "AI & responsibility"
description: "How jellyqda is built with AI, why there is no AI in the analysis, three levels of digital sovereignty and open questions to discuss."
url: /ethics/
translationKey: ethics
eyebrow: Ethics
heading: "AI, sovereignty and responsibility"
wrap_class: eth
css: [ethics]
og: { image: ethics-en.png, alt: "AI, sovereignty and responsibility at jellyqda" }
toc:
  - { id: two-questions, title: "Two questions" }
  - { id: sovereignty, title: "Sovereignty" }
  - { id: positions, title: "Positions" }
  - { id: discussion, title: "Discussion" }
  - { id: what-jellyqda-does, title: "What jellyqda does" }
  - { id: cite, title: "Citing" }
  - { id: disclose, title: "Disclosing AI help" }
# German page: content/de/ethik.md – change both together.
---
jellyqda is built with the help of AI, and I say so openly. This page explains
what that means for me and for you, and what it does not mean, where I see
tensions and which questions I cannot answer yet. It is an invitation to think
along and join in.
{.lede}

{{< toc >}}

{{< section id="two-questions" title="Two questions worth keeping apart" >}}
{{< group qpair >}}
{{< qcard yes "Is the software built with AI?" "Yes" >}}
I develop jellyqda with **Claude** (Anthropic) and **Mistral Vibe**. Ideas,
requirements from research practice and decisions come from me. I read and
test every change, and I am learning the code myself.
{{< /qcard >}}

{{< qcard no "Does the software analyse with AI?" "No" >}}
jellyqda codes, counts and compares by fixed, traceable rules. There is no AI
in the analysis, and the R package does not connect to the internet on its
own: interviews never leave your computer.
{{< /qcard >}}
{{< /group >}}

{{< box callout >}}
Many concerns about AI in research are about analysis and about passing data
on. **Coding with jellyqda gives no data to any AI.**
{{< /box >}}
{{< /section >}}

{{< section id="sovereignty" title="Three levels of digital sovereignty" >}}
Sovereignty here means being able to decide for yourself without depending on
others. It is worth asking **what** it refers to: the software you work with,
or the project it comes from. Those are two different things.

{{< group levels >}}
{{< level scope="Concerns: using it" title="Data" q="Who holds the interviews?"
          rating="strong" label="Strong" >}}
jellyqda runs freely in R on your own computer. A project is a file you keep
(SQLite), not an account with a provider. Names can be pseudonymised right at
import, and an audit trail records what changed in the project. None of this
needs GitHub, an account or AI.

Your data is not locked in: the whole project can be exported in the open
exchange format REFI-QDA (.qdpx), tables and reports as CSV, Excel or Word.
The REFI-QDA export is checked against the official schema on every change.
A round trip with QualCoder (export, import into QualCoder, comparison) runs in
the tests of jellyqda-converter, whenever the converter changes or when started
by hand, against the current development version of jellyqda. It is an early
warning, not a guarantee: QualCoder's support for the format changes between
versions. The export has not yet been tried with real imports into MAXQDA,
ATLAS.ti or NVivo. Segments, the summary grid
and the audit trail have no place in the format and stay in jellyqda.

The limit: what happens to the file on your computer is up to you. If your
project folder is mirrored to a cloud automatically (OneDrive, iCloud,
Dropbox), the data does leave after all.
{{< /level >}}

{{< level scope="Concerns: the project" title="Infrastructure" q="Where does the code live, who owns the platform?"
          rating="weak" label="Compromise" >}}
The code is public on GitHub, and GitHub belongs to Microsoft. That is a
deliberate choice: GitHub is the largest platform. People find each other
there, the project becomes visible, and especially for first projects there is
a lot of support.

What depends on it is the collaboration, not the use. With Git every copy
holds all of the code and its history; I could keep working entirely locally
or move elsewhere. Issues and Discussions, however, are tied to GitHub. And
the non-profit alternative Codeberg excludes projects that consist mostly of
AI-written code.
{{< /level >}}

{{< level scope="Concerns: building it" title="Design" q="Who decides what a tool can do?"
          rating="new" label="Newly possible" >}}
With AI, practitioners can build tools that follow the logic of their own
profession instead of adapting to commercial software. jellyqda grew out of a
master's thesis: a coding guideline with definition, anchor example and coding
rule, Mayring's summarising analysis, German and English on equal footing.
These are decisions from research practice, not from a product plan.

Others can shape it too: the code is MIT-licensed and may be adapted and built
on. Wishes from practice reach the project through Issues and Discussions, and
[drift & play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/)
lowers the barrier to understanding and changing the code yourself.

The limit: building still depends on AI services from large providers. The
finished tool does not; it keeps running even if those services disappear
tomorrow.
{{< /level >}}
{{< /group >}}

{{< box callout >}}
**In short:** using jellyqda is independent. Building it depends on GitHub and
on AI providers.
{{< /box >}}
{{< /section >}}

{{< section id="positions" title="Positions in the field" >}}
How do academia and the open source community deal with AI? Three positions
show the range.

{{< group positions >}}
{{< position num="1" stance="Avoid and strictly limit" title="*Qualitative Psychology* (APA)" >}}
Since January 2026 the journal advises avoiding AI entirely when writing
scholarly articles. It names eight concerns: fabricated content and sources,
bias, lack of reflexivity, models trained on AI-generated data, unclear
provenance of training data, appropriation of others' work, environmental
costs and social justice. It does not publish articles in which AI was used
for literature reviews, method sections, **collecting or analysing data**,
describing or interpreting results, or as an unchecked source. Confidential
data should not go into AI programs that store data.

[Read the APA policy](https://www.apa.org/pubs/journals/qua/ai-policy)
{.src}
{{< /position >}}

{{< position num="2" stance="Disclose and take responsibility" title="*Journal of Open Source Software* (JOSS)" >}}
JOSS allows generative AI for most parts of a submission but requires an **AI
usage disclosure**. Submitters confirm that they reviewed AI output and made
the core decisions themselves. Incomplete disclosure can be treated as a
breach of research ethics.

[JOSS policies](https://joss.readthedocs.io/en/latest/policies.html) · [Blog
post, January
2026](https://blog.joss.theoj.org/2026/01/preparing-joss-for-a-generative-ai-future)
{.src}
{{< /position >}}

{{< position num="3" stance="Exclude at platform level" title="Codeberg" >}}
Codeberg, a non-profit association based in Berlin, decided at its 2026
general assembly to exclude projects that consist mostly of AI-written code.
The reasons: unclear copyright status and too few safeguards against harmful
code. jellyqda would therefore not be welcome there.

[Change to the terms of
use](https://codeberg.org/Codeberg/org/commit/71149c7fc95ccfeae36109b5cddca339e4aa1473)
{.src}
{{< /position >}}

{{< position num="🪼" stance="Balance, disclose, double-check" title="My position" mine="true" >}}
I share the concerns behind these positions, but not the radicalism of giving
AI up altogether. For many, academia is a precarious place to work: projects
move from one grant to the next, research is supposed to be fast, thorough and
cheap, and anyone without assistants, budget or licences is at a disadvantage.
AI can balance some of that load: summarising texts, preliminary research, a
locally run and double-checked transcription, or building an open tool of your
own.

For me, that comes with clear conditions:

{{< checklist >}}
- **Disclose:** every AI contribution to jellyqda is named.
- **Double-check:** no AI output taken over unchecked, no source cited
  unchecked.
- **Local when data is involved:** interview data does not belong in any cloud
  service.
- **No AI in the analysis:** interpreting stays human work.
- **The responsibility stays with me:** also for code I did not type myself.
{{< /checklist >}}

{{< box counter >}}
**The flip side:** if AI makes research cheaper, the pressure to deliver more
in the same time can grow. Then it does not balance the load, it shifts it.
{{< /box >}}
{{< /position >}}
{{< /group >}}
{{< /section >}}

{{< section id="discussion" title="Up for discussion" >}}
I have no finished answer to these questions. I would love to hear how you see
them.

{{< group disc >}}
{{< question label="Question 1 · Sovereignty" discussion="36" note="Food for thought: the [three levels](#sovereignty) above."
  ask="What kind of sovereignty matters for research: sovereignty over data, infrastructure, or the design of one's own tools?" >}}
With AI, a specialist can build a tool based on the logic of their own
profession, and each person can build one based on their own life context.
However, this development (often) relies on AI services provided by large
vendors. Initiatives such as Codeberg, in turn, largely exclude AI-programmed
projects.
{{< /question >}}

{{< question label="Question 2 · Responsibility and trust" discussion="38"
  ask="What conditions must be met for you before sensitive data may be processed by a program co-written with AI? Are disclosure, testing and open source code enough?" >}}
A person, like me, is using AI to build a tool for sensitive interview data.
Interviews often contain very personal things, and whoever processes them is
responsible to the people who gave them. With commercial QDA software, we
usually trust code that nobody outside can inspect. With jellyqda the code is
open and tested, and it is disclosed that parts of it were written with AI.
{{< /question >}}
{{< /group >}}

The discussions also exist in German
([#35](https://github.com/thedivingshellyfish/jellyqda/discussions/35),
[#37](https://github.com/thedivingshellyfish/jellyqda/discussions/37)). You
need a free GitHub account. Without one: jellyqda {@} systemli.org
{.small}
{{< /section >}}

{{< group twocol "what-jellyqda-does" >}}
{{< section class="box" title="What jellyqda does about it" >}}
- **Disclosure:** commits co-written by Claude carry “Claude” as author or a
  `Co-Authored-By` line. To be honest: earlier versions (up to 0.9.2), the first
  versions of the converter, the assistant and drift & play, and the work with
  Mistral Vibe are not marked one by one yet. One commit of the demo is by
  **Codex** (OpenAI) and says so. From now on, every AI contribution is named.
- **Checking:** more than 300 automated tests run on Linux, macOS and Windows
  with every change, and the REFI-QDA export is validated against the official
  schema.
- **Protecting data:** no network connections, no account, no cloud, no AI while
  you use it, pseudonymisation at import.
- **Understanding:** [drift &
  play](https://thedivingshellyfish.github.io/jellyqda-drift-and-play/) explains
  the code in 46 lessons, so others can follow what jellyqda does and learn to
  program along the way.
{{< /section >}}

{{< section class="box open" title="What remains open" >}}
- **Do I understand every line?** I am working on it, but it remains a goal, not
  a state.
- **A one-person project:** it needs co-builders who help check. So far friends
  and family help. [Join the bloom](../join/).
- **Copyright:** whether and how AI-generated code is protected is unresolved;
  under German law only personal intellectual creations count as works (§ 2(2)
  UrhG). For an MIT-licensed project that is less dramatic than it sounds, but
  it is an open question.
- **Environmental costs and social justice:** AI uses electricity, water and raw
  materials, and the burden often falls on others than those who benefit.
{{< /section >}}
{{< /group >}}

{{< section id="cite" title="Citing jellyqda" >}}
Every release since 0.10.0 has a permanent DOI on Zenodo. The concept DOI always
leads to the latest one; for a development version, name it and the version number:

{{< copy conceptdoi >}}10.5281/zenodo.24657122{{< /copy >}}

In APA style, for example:

{{< cite >}}

In R: `citation("jellyqda")`. On GitHub, the “Cite this repository” button
shows the same details.
{.small}
{{< /section >}}

{{< section id="disclose" title="Disclosing AI help in your own work" >}}
For students and researchers who work with AI themselves:

- **Check the local rules first:** examination regulations, supervisors,
  journals. They vary widely (see [above](#positions)).
- **Cite it as a source** when you take over, paraphrase or quote content from
  an AI chat (APA: company as author, date, title, description, URL; [APA
  Style](https://apastyle.apa.org/blog/cite-generative-ai-references)).
- **Disclose rather than cite** when AI helped with the work, for example in the
  methods section or a footnote: what for, with which tool, how it was checked.
- **No participant data** in AI services that store data.

More in the
[assistant](https://thedivingshellyfish.github.io/jellyqda-assistant/), in the
module on transcription, data protection and ethics.
{{< /section >}}

🪼 As of December 2026. This page will grow as rules, tools or my view change.
It stores nothing about you and loads nothing from other servers.
{.ethnote}
