# Filesystem-site sample

A complete seven-route Gandr project with shared GSX, nested layouts, typed
Markdown, one stylesheet and interactive counters. Build configuration is ordinary Goose in `build.goose`.

With Gandr installed:

```sh
gandr check
gandr build
gandr export
gandr dev
```

From the framework checkout, enter `examples/apps/filesystem-site` first.
The build output is `build/gandr` inside this project.
Run its native executable with that directory as the working directory. Copy
the whole output tree to relocate it; copying only the executable omits assets.

`gandr export` writes a clean static site under `build/gandr/static`. Serve
that directory with a normal static host: it contains HTML, CSS and the counter's
Wasm/browser assets. It needs no Gandr server at request time. A failed export
retains the last successful static tree; deleting a route removes its old HTML
from the next successful export.

Routes: `/`, `/about`, `/blog` (the named index `blog/(blog).gsx`), `/counter`,
`/learn`, `/learn/counter` and `/learn/article`. The `learn.gsx` file wraps its
matching directory. The nested article template requires typed `title`
frontmatter from its Markdown page; missing metadata fails the build.
Static routes omit browser Wasm; the counter resumes its native-rendered state.
The filesystem-site slice supports synchronous GSX/Markdown routes, matched
Children layouts and one shared stylesheet. Dynamic paths, server functions and
streaming are outside this sample. Navigation loads a complete document; it does
not retain a layout instance across pages.

## Try the counters

Open `/counter` to see a parent-owned `count` signal and a readonly
`doubled` value passed to pure typed children. The controls use compile-time
typed callback arguments for increment, decrement and reset.

The independent `/learn/counter` route gives each keyed row a local `count`
seeded with `untrack(user.start)`. Updating that readonly seed prop changes
the seed while the row's count persists; reversing rows keeps state, while
removing and reinserting a key starts a fresh lifetime.
