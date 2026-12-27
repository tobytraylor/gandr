# Start a Gandr project

Begin in the project root. The current directory is the build boundary; do
not make a separate build checkout or run the compiler from the repository
root by habit.

1. Create or open a project. Without configuration, the resumable build uses
   `src/App.gsx` and writes outputs under `build/gandr/`. An optional
   `build.goose` overrides the entry/profile. See
   [Configuring builds](../learn/building/development.md#configuring-builds).
   To create a minimal project outside an existing checkout, run:

   ```text
   gandr new my-app --template=minimal
   cd my-app
   ```

   Then continue from that project root. To copy a prepared Learn example,
   use `gandr new my-example --from /path/to/unpacked-example` instead. This
   verifies its file inventory and preserves its SDK pin without running it.
   Follow its README: native programs and specialized source bundles are
   distinct from ordinary runnable apps. This command imports local files;
   it does not fetch a Git repository or URL.
2. Check source while editing:

   ```text
   gandr check
   ```

   Commands use the current directory by default. Pass an explicit project
   path only when operating on a different directory. `build/` is generated;
   edit `src/App.gsx` or the sources selected by `build.goose`, not generated modules.
   Use `gandr dev --watch` when ready to run; it builds and watches the app.
   Use `gandr build` when you only need artifacts, and `gandr doctor` when
   checking installation prerequisites. Do not repeat all of these for every
   edit or run broad tests for a prose-only change.
3. Keep the SDK pin in `.gandr-version` and use the matching compiler. A
   project release identity and the compiler's own build identity
   are related by the SDK manifest, not by an arbitrary environment variable.

For a first component, use the source-backed example below. It defines
`Counter`, so a direct compiler invocation must select `--root Counter`; a
normal project can keep its own `App` entry in `build.goose`. The generator
resolves the directive from `docs/examples.json` and inserts the actual snippet
inside the guide output.

<!-- example: doc-hero-counter -->

```text
gsxc website/snippets/Counter.gsx --root Counter --out build/counter
```

Continue with the [full quick start](../learn/quick-start.md), the
[authoring guide](../sdk/authoring-guide.md), and the
[project-root workflow](../design/sdk-project-root-workflow.md).
