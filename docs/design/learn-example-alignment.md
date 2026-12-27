# Learn curriculum and local examples

December25, 2026. B001/B015 bounded release-workflow increment.

The full **Learn sidebar**, authored in `website/components.gsx` (`DocsSidebar`),
owns section, subgroup and lesson order. The learning-path page is a reading
guide within that hierarchy. `tools/learn_curriculum.goose` uses the shared GSX
parser to extract it; Python does not parse GSX navigation.

`website/learn/examples.json` associates lesson URLs with canonical catalog,
checked snippet or checked inline-example identities. It does not own order.
Inline bodies/context come from gsdoc's verified extraction plan; ordinary
snippet context comes from `docs/examples.json`. Catalog source files remain the
same files used by gsexamples and previews. The association refresh checks all
sidebar URLs and source hashes. New relationships need explicit associations.

## Editable hierarchy

Prepared workcopies go directly under `examples/`: numbered sections,
numbered subgroups where present, and numbered independent example leaves.
Reading-only lessons appear in indices without empty pseudo-project folders.
Cross-reference links do not pull advanced examples into the Overview; embedded
teaching examples determine an example's home. Reused source/context has one
project linked by every applicable lesson.

Every leaf contains a README, SDK pin and source provenance. `src/tree/` is its
only source tree and retains relative module paths; there are no `canonical/`
snapshot folders. Source paths/hashes remain metadata in `.learn-project.json`.
A generated entry wrapper may select
a zero-argument root; partial snippets include their checked prefix/suffix and
inline examples include their checked body. Additions are recorded separately
from original source. These are generated editable copies, not a second
hand-maintained teaching source. Local edits do not alter website publication.
Edit canonical source when proposing a teaching change.

Three execution classes remain distinct:

- **Runnable app:** the selected installed SDK passed `gandr check .` and
  `gandr build .` from the leaf. `gandr dev --watch .` uses the same default
  profile. Representative extracted ZIP/browser checks cover the project-root
  workflow; buildability alone is not full UI conformance.
- **Native Goose program:** its executable entry builds/runs with exact expected
  stdout. `./run.sh` uses `GANDR_SDK`, or the pinned version under an activated
  `GANDR_HOME`, and creates its own `build/` output.
- **Source bundle:** a specialized compiler profile, host or reading context is
  still required. A website preview is not evidence of an independent default
  app. These bundles do not advertise `gandr dev` commands.

No language/profile admission is widened. On December26 Toby authorized discarding
his edits, so the six superseded trial copies and their obsolete indexes were
removed. The numbered Learn hierarchy is the user-facing project collection;
unnumbered source directories remain canonical website/test inputs, helpers and
compiler fixtures. Preparation still never replaces an existing editable leaf.

## Preparation and publication

For focused contributor work, the existing exporter accepts repeatable
`--only EXAMPLE_ID` selectors. It still derives numbering and shared-example
homes from the complete sidebar; unselected projects are never prepared. Use
a fresh output directory:

```sh
python3 scripts/prepare-learn-examples.py \
  --nav build/learn-curriculum/learn-curriculum.json \
  --sdk /absolute/path/to/sdk --out build/selected-learn \
  --only catalog:typed-bindings --only catalog:ref-blur
```

These manifests are explicitly partial. Full website publication rejects them;
they do not replace the complete download inventory or installed workcopies.
The existing project proof checks stable numbering, exact archives, unknown
selectors and the publication guard. New lesson links and six selected exports
use the same canonical source paths and format-2 metadata.

Deterministic-archive checks reuse already verified workcopies for repacking;
they do not repeat SDK compilation merely to compare ZIP bytes. Exported
metadata and READMEs retain the primary teaching source and any declared
profile/context. A website code-only label is separate from the SDK-verified
app/native/source-bundle execution class; profile metadata alone never grants
app commands or supplies a host.

Contributor command (installed consumers need neither Python nor Node):

```sh
python3 website/buildtools/learn_projects.py --sdk /absolute/path/to/sdk --install-workcopies
```

Complete website preparation packages its SDK first, then prepares Learn archives
with that SDK. Unchanged validated inputs reuse the prepared batch. Source ZIPs
are published separately from workcopies. ZIPs include provenance, instructions,
SDK pin and LICENSE/NOTICE. Build caches/native generator binaries are excluded.
Packaging is deterministic, at most256KiB per ZIP and16MiB combined, matching the
existing native reply bound. The website uses an exact URL/file/hash allowlist;
request paths never become filesystem paths.

Lessons with material get a native-rendered local-example section linking their
ZIPs and folders. Labels explain runnable/native/specialized status. Website
source export includes only the manifest/listed ZIPs and excludes editable
numbered workcopies from compilation inputs. Navigation/outlines remain Goose.

`npm test -- --learn-examples-only` covers AST/render parity, source mutation,
installed root builds outside the checkout, context assembly, exact working ZIP
bytes without snapshots, native output, deterministic packaging, overwrite refusal, and
native download/HTML integration. `tests/learn_examples_browser.mjs` checks the
prepared local site in Chromium/Firefox, including source downloads and actual
first-component preview interaction. Publication evidence is separate from
language/runtime capability evidence. No remote deployment is included.

## Reuse and limits

Awesome Goose and Goose Index were consulted; no applicable GSX curriculum or
project-export adapter was found. This reuses Gandr's parser/module resolver,
gsdoc context, gsexamples catalog, SDK, SHA-256 and deterministic sample-packaging
conventions. No third-party dependency or replacement app model was added.

B001/B015 remain partial for broader documentation/application associations and
conformance. B085 manual example review and release signoff remain separate.
Private vulnerability reporting still needs enabling/verification before public
release.

## Native website composition boundary

The cold website build exposed flat Goose package-name collisions between
otherwise independent teaching apps (`messages` and `people`). Three fixed
synchronous previews now use `scripts/build-isolated-previews.py` and
`website/host/isolated_previews.goose`: each exact canonical model compiles
independently, a native fixture saves HTML and State from the same validated
initial state, and O2 Wasm comes from the unmodified matching generated model.
The website loads only source/hash-checked prepared assets. App event decisions
still run in generated Goose/Wasm. Native traces and browser interactions check
locale callbacks, plural updates and bounded UTF-8 record edits.

This is fixed initial SSR for those website previews, not a new general dynamic
SSR/profile API or a change to Goose's flat package rules. Canonical teaching
sources and their standalone uses remain unchanged. The Learn browser check
records Firefox's observed optional WebGL-unavailable diagnostics separately;
GPU/decorative graphics qualification belongs to its existing dedicated suite.

The development CLI now supports local creation with
`gandr new DEST --from EXAMPLE_DIR`, using this existing format-2 inventory.
It copies verified working files, provenance and available license notices,
retains the original SDK pin and labels app/native/source-only usage. Source
content is never executed by the copy. Focused native checks cover exact bytes,
all three classes and no-write rejection; SDK delivery is batched separately.

Remote catalog discovery and a Git-hosted descriptor pinned to an SDK revision
remain B085 review options, not selected distribution contracts. The local
directory copier does not require either decision.

Reuse: Awesome Goose and Goose Index were revisited. This increment uses
Gandr's existing pinned argument parser, template directory helpers, standard
JSON/SHA-256 support and Learn inventory. Archive/download packages are not
needed for local directory input; no dependency or descriptor format was added.

December26 development evidence is intentionally targeted: six new/updated
source groups are associated with their actual Learn topics. The selected SDK
batch proves three default apps and keeps three specialized sources labeled as
bundles. It does not replace the existing numbered workcopies or full website
ZIP inventory; those remain a separate full publication step. Source-only
metadata now exposes the teaching entry and declared context, and two standalone
bundles lower successfully with the actual packaged compiler.
