# Authored documentation snippets

These files are the sole authored source for their code views and verification.
The landing Counter is also included as executable GSX. `docs/examples.json`
selects their verification mode and any explicit context. Generated components
and output belong under `build/doc-examples`, never here.

The three GooseBasics, GooseInline and GooseReferences programs are adapted
teaching examples based on **Goose, by example**, by the Goose project:
https://aardappel.github.io/goose/docs/tutorial.html

Upstream source: https://github.com/aardappel/goose/blob/master/docs/tutorial.md
Upstream license: Apache License 2.0 (https://github.com/aardappel/goose/blob/master/LICENSE).
The examples adapt names, values and entry-point scaffolding for Gandr's checked
getting-started page; the explanatory prose on that page is original. The page
credits and links the upstream tutorial. These ordinary Goose examples teach
Goose foundations, not an assertion that every construct is supported inside
Gandr's current bounded GSX component parser.

`GooseInline.goose` deliberately uses its inner `labels` binding after the
block ends. Its registered result is a compiler rejection, not program output.
