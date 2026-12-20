# Gandr documentation

These Markdown files are the source of the documentation website and are also
readable directly in the repository. Code blocks contain the actual examples;
HTML-comment annotations let the site add checked Code/Preview or Output views.

- [Introduction](learn/index.md)
- [Why Gandr](learn/why-gandr.md)
- [Why Goose](learn/why-goose.md)
- [Installation and SDK versions](learn/installation.md)
- [Quick start](learn/quick-start.md)
- [Goose foundations](learn/goose.md)
- [Your first component](learn/first-component.md)
- [Learning path](learn/learning-path.md)
- [Reactive concepts](learn/concepts/reactivity.md)
- [Routing](learn/routing.md)
- [Compiler reference](reference/compiler.md)
- [Editor and language server](reference/editor.md)
- [Static and server rendering](learn/building/rendering.md)
- [Signals reference](reference/signal.md)
- [Building Gandr and the website](contributing/development.md)
- [Writing and checking documentation](contributing/documentation.md)

## Core platform and first-party extensions

Core compiler, runtime, routing and server documentation describes the
framework contract. Optional first-party packages live under `extensions/` in
the public documentation and correspond to replaceable package implementations
under the repository's extension area. They use the same supported Goose
source/import and build pathways; choosing one does not make it part of the
core platform.

Optional packages have separate documentation:

- [UI components](extensions/ui/index.md)
- [ORM](extensions/database/index.md)
- [Internationalization](extensions/i18n/index.md)
- [Authentication](extensions/auth/index.md)
- [Static search](extensions/search/index.md)
- [Native prompts](extensions/prompts/index.md)

Full application samples remain real projects under [examples](../examples).
[Upstream issues and local adaptations](design/upstream-followups.md) are tracked
separately for contributors, with reproductions and eventual removal criteria.
[Design notes and backlog](design/burndown.md) describe planned work; they are
separate from the supported-feature Learn and Reference articles.
