# Documentation

- [Title block](#title-block) (both classes)
- [lab-report](#lab-report)
- [lr-handout](#lr-handout)

## Title block

Set in the preamble, printed by `\maketitle`. Anything left out (except `\title`) is not printed.

| Command | |
|---|---|
| `\infoline{…}` | top left; `\\` breaks the line |
| `\date{…}` | below the info line |
| `\logo[options]{file}` | top right; options go to `\includegraphics` |
| `\emblem[options]{file}` | watermark, bottom right of the first page |
| `\documenttype{…}` | label above the title |
| `\title[short]{…}` | short title for the running head |
| `\subtitle{…}` | |
| `\author[n]{…}` | up to three; `n` = number of the affiliation |
| `\affiliation[n]{…}` | numbers only shown with two or more affiliations |

`\emblem` options: `width` (default `0.85\paperwidth`), `color` (`black!8`), `right` and `bottom` (share past the page edge, `0.333`).

## lab-report

| Option | |
|---|---|
| `titlepage` | title on a page of its own |

| Command | |
|---|---|
| `\codefile[name]{file}{note}` | code listing with line numbers |

## lr-handout

| Option | |
|---|---|
| `margintoc` | table of contents in the margin, beside the title; with a logo beside the first `\section` |
| `margincites=first` | reference in the margin at the first citation of a source (default) |
| `margincites=all` | … at every citation |
| `margincites=none` | never |
| `margincitestyle=short` | `[1] Author et al., Title, Year` (default) |
| `margincitestyle=full` | entry as in the bibliography |

| Command | |
|---|---|
| `\sidenote[offset]{…}` | numbered note in the margin; `\footnote` does the same |
| `\marginnote[offset]{…}` | note without number |
| `\sidecite<offset>[pre][post]{keys}` | citation, reference always in the margin |
| `\margintoc[offset]` | table of contents in the margin, here |
| `\codefile[name]{file}{note}` | code listing with line numbers |
| `\printbibliography` | over the full width |

`offset` moves an item down, or up if negative, e.g. `[-1ex]`.

| Environment | |
|---|---|
| `figure`, `table` | caption in the margin |
| `marginfigure[offset]`, `margintable[offset]` | in the margin |
| `figure*`, `table*` | over the full width |
| `fullwidth` | text over the full width |
