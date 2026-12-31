# GitHub GSX recognition — December30

The requested background review is complete. GitHub uses Linguist for language
classification and TextMate-compatible highlighting. A repository attribute
can select an existing language; it cannot register GSX or a custom grammar.
Do not misclassify GSX as JSX merely to change statistics.

First-class GSX support requires an upstream language entry, grammar, samples,
generated language ID and tests, plus sufficient independent public usage.
Current contribution guidance requires2,000 indexed files in the last year
for a normal multi-file extension, excluding forks, distributed across projects;
primary-owner-dominated results may be filtered. This is an upstream gate, not
an instruction to manufacture examples or claim that Gandr meets it.

Our starting point is editors/vscode/syntaxes/gsx.tmLanguage.json, source.gsx.
Review its includes and license compatibility before an upstream contribution.
No attributes, grammar changes or upstream submission were made for this review.
Track a later submission under B368; local VS Code and website highlighting
continue to use the existing maintained implementations.

Sources checked:
- https://github.com/github-linguist/linguist/blob/main/docs/overrides.md
- https://github.com/github-linguist/linguist/blob/main/CONTRIBUTING.md

Initial worker report: /tmp/gandr-github-gsx-review/report.md.
