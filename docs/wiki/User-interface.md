> 🌐 **English** · [Deutsch](de/Die-Oberflaeche.md)

# The user interface

<img src="../screenshots/01-uebersicht.png" alt="Overview" width="1440">

## Layout

| Area | Content |
|---|---|
| **Top** | statistics (sources, codes, codings, % coded), "All saved · …", **Save**, undo, redo, **Report** (new tab), **Analysis**, **Export** menu and the toolbar |
| **Left** | **Documents** (list, import, variables, segments) and **Code system** |
| **Middle top** | **Document browser**: the text with segments, codings and memos |
| **Middle bottom** | collapsed at first: **All codings** (all passages of the selected code, project search, variable filter; opens by itself when you click a code), **Summary grid**, **Code matrix** |
| **Right** | **Memos** |

## Toolbar (top right)

| Icon | Effect |
|---|---|
| folder, tags, grid | show/hide documents, code system, code matrix |
| document, highlighter | show/hide document browser, codings |
| sticky note, list | show/hide memos, summary grid |
| compass, arrows | open the **assistant** (plan your analysis) and the **converter** (bring a project from other QDA software along) on the jellyqda website, in a new browser tab; the app itself stays offline |
| 🪼 jellyfish | dark mode on/off: the jellyfish dives (dark) and surfaces again (light) |
| ? | help: all icons and keyboard shortcuts |
| **DE / EN** | switch the language (German/English); remembered by the browser |
| ✕ (red) | quit the app; what you are just writing is saved, and an export and a backup are created first |

<img src="../screenshots/18-hilfe.png" alt="Help window" width="504">

## Save, report, export

<img src="../screenshots/23-symbolleiste-export.png" alt="Toolbar with the export menu" width="920">

- **Save** (Ctrl+S): every action is saved immediately anyway; the button
  additionally writes the file to disk and creates a backup.
- **Report**: opens the report in a new browser tab, printable on A4.
- **Analysis**: word frequencies, keyword in context, Mayring table, see
  [Analysis](Analysis.md).
- **Export ▾**: export everything, codebook (Word + CSV), report as an HTML
  file, create a backup, reset the layout.

## Adjusting the layout

- **Move panels:** drag them by their header into another column. (Document
  browser and codings always stay in the middle.)
- **Column width:** drag the grey handles between the columns. The middle
  column takes the rest and follows the size of the window.
- **Height:** drag the small bar between two open panels of a column (or
  focus it with Tab and use the arrow keys); a double click makes both
  panels equally high.
- **Show/hide:** click the header of a panel (anywhere except its buttons),
  the arrow on the right of the header, or the toolbar.
- **Font size in the text:** **A-** / **A+** in the header of the document browser.
- **Export ▾ → Reset layout** restores the default arrangement.

The browser remembers layout (including heights), font size, dark mode, language and the last
opened document for the next start.

## Narrow windows

Below a width of 1100 pixels (RStudio viewer, half a screen, large zoom) the
app rearranges itself:

- **760 to 1099 pixels:** the text is on the left, *one* panel on the right.
  The buttons above it switch between **Documents**, **Codes** and **Memos**.
- **Below 760 pixels:** one panel fills the window, the bar at the bottom
  switches it. **More** shows codings, summary grid and code matrix. The menu
  at the top right holds save, report, analysis, export and the toolbar.
- A click on a document, a coding or a search hit leads to the text. With
  marked text the codes appear below the text; memo, in vivo and "As segment"
  are behind **More actions**.

In a wide window your own arrangement is back unchanged. jellyqda runs on your
own computer only: a phone cannot open the app, and using it with a finger has
not been tested.

## Dark mode

<img src="../screenshots/02-uebersicht-dark.png" alt="Dark mode" width="1440">

All labels and buttons are easy to read in both modes; the contrasts meet the
WCAG recommendation (AA).

## Language

The interface is available in **English** and **German**. By default it
follows your system; switch it with **DE / EN** in the toolbar, with
`qda_app(lang = "en")` / `qda_app(lang = "de")`, or for the whole R session
with `qda_language("en")`. The report uses the same language. Your codes,
memos and texts are of course never translated.

## Progress

Below every document a bar shows the share of the text that is already
coded. At the top you see the value for the whole project. The small sticky
note icon next to a document means: there is a [document memo](Memos.md)
(a click shows it).
