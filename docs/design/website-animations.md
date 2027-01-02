# Website animation handoff

December 19 coordination with the existing `graphics-experiments` Codex thread
(`01a1effc-1942-7f90-8334-5d0d183d5360`), under B089. The selected effect sources are now integrated into the local
Gandr website, with the full hero and the separate quiet page background.
No public repository push, release or remote deployment was performed.

## Scroll feature sections and request-memory illustration — December30

Toby requested removing the carousel in favor of readable feature sections with
viewport entrances and staggered content. This increment is implemented under
B089; the
older carousel description below records the superseded implementation.
Existing word-reveal/website lifecycle machinery is reused, with no new browser
framework or application state model.

The Graphics Experiments thread supplied request-arenas.js and
request-arenas-model.js:23,495 bytes total, no additional dependency, SVG/ES
modules. Original bytes/hashes are retained in website/public/graphics/upstream.json
with the existing separate effect notice. Only those runtime files are selected;
workshop controls, icons and preview server are excluded. User-authorized local
website integration does not relicense the effect as Apache-2.0.

createRequestArenas(host, options) returns svg, pause/resume, renderAt, snapshot,
setOptions and destroy. Give the host a responsive height. Lazy-load near the
feature section; the renderer handles resize, offscreen/document-hidden pausing
and cleanup. Site activity must not resume it while reduced motion is active.
The static scene remains an illustration; no benchmark/GPU/per-device result is
claimed. Source handoff:
/home/toby/ideas/graphics-experiments/experiments/request-arenas/gandr-handoff.md.

Focused browser evidence: build/landing-scroll/browser-proof.json and adjacent
screenshots/logs. Chromium/Firefox pass eight scroll sections, source fidelity,
Counter interaction, mounted SVG, mobile width, reduced-motion static rendering
and no-JavaScript reading. Only the requested landing route compiled through the
normal watcher; no full-site/SDK build or remote publication was performed.

### Assumption reconciliation

- **Confirmed:** pinned Goose reference, Data stacks and Lifetimes sections:
  compiler-assigned data stacks, scope-owned reclamation by restoring stack tops,
  nonmoving contiguous growable elements, checked reference lifetimes. Ordinary
  fixed values use registers/call-stack storage. A root struct's fields do not
  have one contiguous value layout; not all program state is one arena.
- **Acceptable simplification:** one card is a buffered request, with call stack,
  one conceptual data stack (drawn over two rows), and a response buffer. Counts,
  slot geometry, relative sizes and animation rates are artistic, not runtime
  layouts, allocations or throughput. Async frames/tasks can survive an event
  callback; they do not disappear simply because its call stack unwinds.
- **Output boundary:** packages/server/transport.c::respond_cookie and
  stream_submit copy framing/body into Conn.output before uv_write. Temporary
  source storage may end after that copy; Conn.output must remain alive until
  completion/close (stream_written/connection cleanup). The drawing's response
  reset/ripple can mean completed buffered handoff, not confirmed client delivery.
  It is not evidence that the server currently sends Goose storage without copies.
- **Keep explicit:** scope reclamation is logical reuse, not zeroing or returning
  every page to the OS. Connections, caches, persistent state, external C memory
  and tasks have separate lifetimes. Contiguous storage supports bulk operations
  and borrowing; escaping, compression, retained I/O ownership and kernel copies
  still matter. Streaming uses multiple progress/buffer lifetimes and is not
  depicted literally by a whole-response build/flush cycle.

Proposed later feature visuals: affected signal edges, ready/waiting async work,
and staged/coherently revealed versions. These are review ideas only; they do
not authorize a separate animation implementation or imply parallel threads.

## Feature-story prototype — December 19

The hero now includes seven GSX-authored slides to the right of the large mascot:
native compilation without lifetime annotations or a garbage collector; first-class signals;
fine-grained reactivity; dependency-driven async; completed-state resumption; and
out-of-order streaming SSR with placeholders and subsequent HTML fragments;
and agent-first authoring.
Rust-class speed and shorter compile
times are explicitly goals. Native compilation and the memory model credit Goose.
The signal example reuses the checked `website/snippets/Derived.gsx` display;
there is no handwritten second copy of its program text.
Every slide credits its influences with links: Goose as the native foundation,
SolidJS for signals and fine-grained
reactivity, SolidJS 2 for built-in async, Qwik for resumption, and
SolidJS/Leptos for progressive streaming.
These acknowledge inspiration rather than equivalent implementations; the
Qwik credit does not claim equivalent lazy code loading or startup behavior.
The public streaming vocabulary follows the established term "out-of-order
streaming SSR"; placeholders are pending-region markers, not HTML `<slot>`
elements. SolidJS and Leptos are the direct design influences; React Suspense
and Marko also implement this broader streaming pattern, without an invention
claim for Gandr or any one credited framework.

Headings are ordinary GSX text with the `word-reveal` class. The website-only
`word-reveal.js` presentation helper wraps words after Wasm resumption, preserving
text, whitespace and compiler binding elements. CSS supplies the 800 ms reveal
and 100 ms stagger, configurable through custom properties. Without JavaScript,
the original text remains readable; this is not a new compiler syntax.

`HeroFeatures` owns selection, wraparound and play/pause state. The existing
document-clock capability supplies 8.5-second ticks; CSS fades/scales individual
words. Manual selection pauses advancement. Respecting reduced motion disables
automatic advancement and word animations while keeping manual navigation.
The clock also pauses this story while its host or document is out of view.
These presentation controls do not introduce another JavaScript application
model or change the reaction renderer's own clock.

The async slide displays the exact `website/snippets/AsyncMemoEffect.gsx`
source: a derived `signal` memo and an `effect` receiving its ready value.
The regular documentation fixture checks that syntax with seeded inputs;
`tests/hero_async_code.py` additionally compiles that exact snippet with real
async producers and verifies its native joined result and Wasm compilation.
Inspiration notes sit at the bottom of every slide, above the controls.
The agent-first slide states Gandr's design goal rather than a measured
productivity claim. The ordinary intro repeats its user-requested wording.

Both Goose library directories were consulted for this increment. Reuse/adapt
the existing GSX, clock and highlighting paths; no external carousel dependency
was selected. `tests/hero_slideshow.mjs` verifies the seven slides, actual native
Wasm controls, timer advancement/pause, source fidelity, retained Counter
interaction, and desktop/tablet/phone layouts in Chromium and Firefox. Local
screenshots and evidence are under `build/hero-slideshow`. Wording, pacing and
art direction remain subject to visual review.

## Source and reuse

The actual source checkout is `/home/toby/ideas/graphics-experiments`; its
AGENTS.md still names a missing `/home/toby/dev` location. The supplying thread
confirmed the seven-file closure below. Do not import workshop controls,
preview images, reference media, the development server or unrelated effects.
Both Awesome Goose and Goose Index were consulted. Directory entries do not
establish browser compatibility; the selected effect's actual source already
provides the required browser lifecycle. Reuse/adapt this implementation rather
than write another effect or adopt a desktop graphics binding.

The four effect sources are currently privately owned/closed-source according
to the supplying thread. Record an explicit distribution/license treatment for
those selected files before including them in a public Apache-licensed release.
Three.js 0.180.0 is MIT-licensed; preserve its THREE-LICENSE separately.
This handoff does not change either project's license or authorize publication.

| File relative to supplying checkout | Bytes | SHA-256 |
| --- | ---: | --- |
| `effects/reactivity.js` | 19,723 | `0535a1828d4c249dac454b584cdc90127698f321e1127421d4247a921c3845f3` |
| `effects/reactivity-model.js` | 13,308 | `d84b4333743601522ec44eca16c85887d5b30d0d78cb8b6a4b5f216734f81b6a` |
| `effects/reactivity-distant.js` | 11,784 | `61f7aef1b6fdd84b708983f5efb334854803e4c5ff6d0027b322ba3eea0665e6` |
| `effects/quantum-particles.js` | 2,534 | `e1bc125dead7f558a83ee109464305e928f197a6558a860628b3b7818e7b4691` |
| `shared/vendor/three.module.js` | 603,113 | `c8211c69345d2e9949dc7a8ac969380497aa0600a5a8ac6a459c8cd02dd9cb8a` |
| `shared/vendor/three.core.js` | 1,403,455 | `eb077d2417f61d3e6d9264c317cabc4ea35769ed6b0ab533067292a550784c20` |
| `shared/vendor/THREE-LICENSE` | 1,081 | `bfe119ea4fd413f5f7ca3fcd63adb0c4a073ed39daa2fe7d3e6b769e21272601` |

Total source/license closure: 2,054,998 bytes. Summed per-file deterministic gzip
sizes: 409,280 bytes. This is a local size calculation, not a measured served
bundle or a minified build. Three.js dominates the transfer cost. No Node
runtime, browser framework, CDN, images or WebGPU is required.

## Current prototype presets and lifecycle

Import `createReactivity` from `effects/reactivity.js`. An empty options object
selects the current prototype hero defaults: quantum haze, seed 42, 12 groups × 19
particles, speed 1, shared slow-motion factor 0.18, focus 0.7, camera distance 16,
depth 2.4, haze 0.7, particle opacity 0.65, jitter 0.45, 30 fps and quality 1.
These are tested experimental settings, not final production visual signoff.
Freeze them explicitly in the adapter and review against Gandr's own layout.
The scene clock slows particle motion, debris and camera together; it does not
slow DOM text, controls or the mascot. This is artistic, not nuclear physics.

For other pages use `REACTIVITY_BACKGROUND` from `reactivity-model.js`:
appearance distant, camera distance 125, focus 0, speed 0.45, 24 fps. It defaults
to 160 nuclei (3,040 points), up to 36 traveling points and roughly two draw
calls. Start opacity at 0.3 (consider 0.2 behind dense docs), parallax 0.22.
This renderer has constant tempo and no cinematic pans/slowdown.

The API returns canvas, setOptions(patch), pause(), resume(), renderAt(seconds),
snapshot() and destroy(). Mount only after a host has nonzero dimensions.
ResizeObserver already handles resizing; do not add a duplicate animation loop.
The website adapter destroys the hero when removed and keeps one shared background across document
navigation. On pagehide/unmount release the appropriate effect; restore on
pageshow when needed. The adapter follows Gandr's `gandr:document-mounted`, pagehide and pageshow lifecycle.

Both renderers pause while hidden/offscreen and start paused for reduced motion;
reduced motion also disables background scroll parallax. Background parallax
uses window.scrollY; custom scrolling containers need separate adaptation.
A fixed background always intersects the viewport, even behind opaque content:
explicitly pause it while the hero covers it to avoid two unnecessary renderers.
Pixel ratio is capped at 1.5; backing dimensions at 1920 × 1200. These are
budgets, not device performance/battery measurements.

## Gandr placement and fallback

Mount the hero in existing #hero-reactions, under the contrast overlay and
large left-side mascot. The title/intro and live code are now in a separate
two-column section below this animation band. Use a fixed, noninteractive sibling layer for the quiet
all-page background. Keep docs/code surfaces readable; adjust presentation
opacity without changing the prototype choreography. Palette values are baked
into the current renderers; there is no generic palette API.

These renderers use WebGL 2. Their canvas clears to opaque #0b1012 despite
requesting an alpha context. Catch mount failures and keep Gandr's static CSS
background; no automatic WebGL 1/CSS/video fallback exists in the supplied code.
Only load browser modules when needed. Preserve native HTML usability if the
renderer is unavailable. A reported physical Pixel blank-screen issue remains
unresolved; desktop Chromium and phone-sized tests do not qualify actual phones.

## Local implementation and evidence

The landing page's temporal replay adapts the Graphics Experiments review
prototype in GSX and CSS. Its request lanes and inspector follow the fixture
at `tests/fixtures/async-row-reinsert.json`. The prototype remains the visual
reference. Its JavaScript runtime is separate from this implementation.

`website/public/site-graphics.js` mounts the browser surfaces; the fixed native
asset allowlist is `website/host/graphics/website_graphics.goose`. Assets stay
under `website/public/graphics`, with original bytes, source hashes and their
separate license notice. Site distribution packaging includes that tree; the
consumer compiler/SDK does not acquire this website-only graphics dependency.

The hero has a raised mascot overlapping the desktop navbar. A local blur
mask obscures the bar behind it. The latest layout enlarges the desktop mascot
from 480 to 528px, then another10% to581px, and targets a roughly three-quarter-viewport hero, growing
when its content needs room. The reaction background ends with that section;
the carousel controls align along its bottom. The intro and code preview follow
in a normal two-column row, with no negative preview margin. Mobile uses a
readable stacked layout. This supersedes the earlier 180px raised-code teaser.

The JavaScript response cap in the generic native transport is now 2 MiB so the
1.4 MB Three.js core module can be served. Ordinary/request/RPC bounds and the
16 MiB aggregate output budget are unchanged. Graphics reply rejection returns
a small error response rather than waiting for a deadline.

`tests/website_graphics_browser.mjs` passed seven actual integration checks under
the shared GPU lock: seven exact HTTP asset hashes/MIMEs, moving hero frames,
raised logo/teaser geometry, working Counter, quiet animation retained across
Learn/Reference navigation, mobile rendering, static reduced-motion rendering
and functional no-WebGL fallback (the geometry/hero observations are grouped).
This used Chromium software WebGL2, not hardware/phone/battery qualification.
Proof and screenshots: `build/graphics-site/browser-proof.json` and sibling PNGs.
Prerequisites were refreshed with `GANDR_TEST_RESULTS_DIR=build`; immutable
historical results were not changed. No full suite or timing benchmark ran.

Run graphics rendering checks directly. The user explicitly excluded Gandr
from the shared GPU lock used by other projects:

```sh
node tests/website_graphics_browser.mjs
```

Public distribution/license treatment for the selected privately owned effects
and final artistic review remain pending. Delivery optimization follow-up:
measure bundling/minification, cache headers and compressed delivery for the
website-only Three.js closure; preserve the authored scene and keep these bytes
separate from framework/Wasm size comparisons. Gzip numbers above are local
estimates; the current native reply is not claiming compressed HTTP delivery.

## Reactivity code revisions

The Reactivity lesson owns its Basic Signal, Add a Memo, and Add Effect steps
in GSX. Each step displays and runs its own checked Counter source. The three
complete versions are also visible in the Markdown source. The shared browser
sequence matcher finds retained, inserted, and removed lines. For one-to-one
line edits it also matches tokens so unchanged text moves to make room for an
insertion. Removed text fades before movement, and inserted text fades in
afterward. The renderer preserves source text for selection and copying and
switches immediately when reduced motion is requested.

Awesome Goose lists Apache-2.0 [goose-diff](https://github.com/carabistouflette/goose-diff)
for bounded, byte-exact line differences and unified patches in pure Goose.
The [Goose Index](https://github.com/safdafang/goose-index) did not turn up a
browser animation adapter. The prototype reuses the site's existing ordered
matcher and adds DOM measurements for this lesson. No dependency on a new
Goose library or change to the landing morph is needed.
