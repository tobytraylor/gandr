# Goose full-stack language naming ideas

Updated December 10, 2026. Naming research for the Goose-based language and framework with first-class signals, fine-grained reactivity, async/concurrent execution, native servers and Wasm clients. These names describe the intended platform direction; the README distinguishes working prototypes from pending compiler features.

## Current favorites

1. **Gandr — gandr.dev.** Toby’s current first choice. A shortened spelling of Gander, suitable for the Goose-based full-stack framework. Exact-name speech-generation and photo-collage software uses remain documented below.
2. **SPRCE — Signals, Progressive Rendering, Concurrent Execution.** Second choice. **sprce.dev** is available in the December 10 Cloudflare check and is the most direct domain for the acronym; **sprcegoose.dev** remains an available longer alternative. The existing Spruce TypeScript full-stack ecosystem remains relevant to the spoken-name comparison.

This ranks naming candidates only; no domain purchase or source rename is authorized. Gander compounds and other acronyms remain alternatives below.

| Name | Available .com | Available .dev | Available .io | Available .ai | Latest check (UTC) |
| --- | --- | --- | --- | --- | --- |
| Gandr |  | gandr.dev |  |  | 2026-12-10 |
| SPRCE |  | sprce.dev | sprce.io | sprce.ai | 2026-12-10 |
| SPRCE Goose | sprcegoose.com | sprcegoose.dev | sprcegoose.io | sprcegoose.ai | 2026-12-10 |
| Get SPRCE | getsprce.com | getsprce.dev | getsprce.io | getsprce.ai | 2026-12-10 |
| Use SPRCE | usesprce.com | usesprce.dev | usesprce.io | usesprce.ai | 2026-12-10 |
| GNDR |  | gndr.dev |  | gndr.ai | 2026-12-10 |
| Goose Gander |  | goosegander.dev | goosegander.io | goosegander.ai | 2026-12-10 |
| Gander Goose |  | gandergoose.dev | gandergoose.io | gandergoose.ai | 2026-12-10 |
| Gander Kit | ganderkit.com | ganderkit.dev | ganderkit.io | ganderkit.ai | 2026-12-10 |
| Gander Stack | ganderstack.com | ganderstack.dev | ganderstack.io | ganderstack.ai | 2026-12-10 |
| Gander Web |  | ganderweb.dev | ganderweb.io | ganderweb.ai | 2026-12-10 |
| Get Gander |  | getgander.dev | getgander.io | getgander.ai | 2026-12-10 |
| Use Gander |  | usegander.dev | usegander.io |  | 2026-12-10 |

Blank availability cells mean no available domain was returned in the recorded check. Dates are UTC observation dates, not guarantees of current availability. Most names have domain checks rather than comprehensive existing-use research. No domains were purchased.

## Spruce-like acronyms

| Spelling | Expansion | Emphasis |
| --- | --- | --- |
| **SPRCE** | **Signals, Progressive Rendering, Concurrent Execution** | Second-ranked candidate; concise summary of the design. |
| SPRCE | Scoped Programming, Reactive Components, Effects | Ownership/lifecycle and component behavior; async is not explicit. |
| SPRCE | Signals, Progressive Rendering, Component Execution | UI/component emphasis. |
| SPRUCE | Signal Propagation, Reactive Updates, Concurrent Execution | Most explicit reactive/async expansion. |
| SPRUCE | Scoped Programming, Reactive Updates, Concurrent Execution | Scope ownership and cancellation. |
| SPRUCE | Signals, Progressive Rendering, Unified Component Execution | Shared server/browser component direction. |
| SPROOSE | Signals, Progressive Rendering, Owned Outputs, Scoped Execution | Blends spruce/goose spelling and fits component ownership. |
| SPROOSE | Signals, Progressive Rendering, Owned Outputs, Structured Execution | Broader execution framing. |
| SPRUZ | Signal Propagation, Reactive Updates, Zipping | Real stream-composition operation, but too narrow to summarize the platform. |
| SPRUZE | Signal Propagation, Reactive Updates, Zipped Events | Same stream-centric tradeoff. |
| SPRUZ | Signals, Progressive Rendering, Unified Zones | Zones would be a proposed metaphor for scopes, not current terminology. |
| SPRUZE | Signals, Progressive Rendering, Unified Zoned Execution | Same terminology caveat. |

Do not expand Z as zero-cost, zero-copy or zero-boilerplate: those absolute claims are not established by this project.

“Owned outputs” refers to lifecycle responsibility: a component owns its state, pending work and output stream. Disposal cleans up owned work and prevents stale results from updating a removed component; deliberately longer-lived work requires explicit transfer. It is not an intellectual-property ownership statement. It is useful architecture but need not appear in the name.

## Rhyme candidates to retain

Toby liked this direction and asked to keep it while exploring acronyms. This retains the exploration; it does not mean every name is an individually selected finalist.

| Name | Connection |
| --- | --- |
| Goose Juice / Juice Goose | Energy and activity flowing through an application. |
| Goose Sluice / Sluice Goose | Controlled flow, streams and backpressure; sluice is pronounced sloos. |
| Loose Goose / Goose Loose | Decoupled pieces and freedom. |
| Goose Reduce / Reduce Goose | Inputs/events transformed into state; not specific to fine-grained signals. |
| Goose Truce / Truce Goose | A loose metaphor for coordination and synchronization. |
| Goose Caboose | Connected stages or pipelines. |
| Goose Induce | Triggering downstream changes; less natural as a product name. |
| Spruce Goose / Goose Spruce | Familiar rhyme and spruce-up connotation. |

| Name | Available .com | Available .dev | Available .io | Available .ai | Latest check (UTC) |
| --- | --- | --- | --- | --- | --- |
| Goose Juice |  | goosejuice.dev | goosejuice.io | goosejuice.ai | 2026-12-08 |
| Juice Goose |  | juicegoose.dev | juicegoose.io | juicegoose.ai | 2026-12-08 |
| Goose Sluice | goosesluice.com | goosesluice.dev | goosesluice.io | goosesluice.ai | 2026-12-08 |
| Sluice Goose | sluicegoose.com | sluicegoose.dev | sluicegoose.io | sluicegoose.ai | 2026-12-08 |
| Loose Goose |  |  | loosegoose.io | loosegoose.ai | 2026-12-08 |
| Goose Loose | gooseloose.com | gooseloose.dev | gooseloose.io | gooseloose.ai | 2026-12-08 |
| Goose Reduce | goosereduce.com | goosereduce.dev | goosereduce.io | goosereduce.ai | 2026-12-08 |
| Reduce Goose |  | reducegoose.dev | reducegoose.io | reducegoose.ai | 2026-12-08 |
| Goose Truce |  | goosetruce.dev | goosetruce.io | goosetruce.ai | 2026-12-08 |
| Truce Goose | trucegoose.com | trucegoose.dev | trucegoose.io | trucegoose.ai | 2026-12-08 |
| Goose Caboose |  | goosecaboose.dev | goosecaboose.io | goosecaboose.ai | 2026-12-08 |
| Goose Induce | gooseinduce.com | gooseinduce.dev | gooseinduce.io | gooseinduce.ai | 2026-12-08 |
| Goose Spruce | goosespruce.com | goosespruce.dev | goosespruce.io | goosespruce.ai | 2026-12-08 |

## Other acronym ideas

| Name | Expansion |
| --- | --- |
| GRASP | Goose Reactive Async Signals Platform |
| GASP | Goose Async Signals Platform |
| GRAFT | Goose Reactive Async Full-stack Toolkit |
| GRAIL | Goose Reactive Async Integrated Language |
| FANGS | Fine-grained Async Native Goose Signals |
| GUST | Goose Unified Signals and Tasks |
| WINGS | WebAssembly Interfaces, Native Goose, Signals |
| WAGS | WebAssembly Async Goose Signals |
| ARCS | Async Reactive Components and Signals |
| GLOSS | Goose Language Of Signals and Streams |
| FARS | Fine-grained Async Reactive Signals |
| FRAGS | Fine-grained Reactive Async Goose Stack |
| GAFRA | Goose Async Fine-grained Reactive Applications |
| GAFRI | Goose Async Fine-grained Reactive Interfaces |
| GARSI | Goose Async Reactive Signals and Interfaces |
| GASPR | Goose Async Signals and Progressive Rendering |
| AFRA | Async Fine-grained Reactive Applications |

## Bird and feature directions

- **Full Goose:** playful full-stack pun.
- **Goose Unbound, Uncaged Goose, Free Range Goose:** expanded capabilities and freedom.
- **Parallel Goose, Concurrent Goose, Goose Sync:** concurrency and coordination.
- **Goose Flux, Goose Pulse, Goose Ripple, Signal Goose:** changing state, signals and propagation.
- **Plume, Quill, Contour, Vane, Filoplume:** feather-related directions. Filoplumes have a sensory role, giving the name a feedback/reactivity association. These anatomy names and their compounds have not received individual domain checks here.
- **Goosed:** compact and playful, but the separate Goose coding agent has used `goosed` as a server executable. A fitness app also uses Goosed.
- **Two Ducks / Duck Duck:** the platform supplies the ducks, and the base language supplies Goose. TwoDucks also appears as an unimplemented esoteric-language concept; that is not evidence of a maintained production compiler.

**Mother Goose is excluded at Toby’s request.** Historical results remain in the JSON solely as evidence.

## Existing-use findings

| Name | Evidence | What it establishes |
| --- | --- | --- |
| Gander | [CRAN R package](https://cran.r-project.org/web/packages/gander/index.html) | Published coding-assistant package, not a Goose-based language. |
| Gander | [Review-app tool](https://gander-framework.github.io/) | Detailed developer-tool documentation; current repository activity/runtime not tested. |
| Spruce | [Developer documentation](https://developer.spruce.bot/) | A TypeScript/Node full-stack ecosystem uses the exact root name. |
| Spruce Goose | [Museum trademark filing](https://trademarks.justia.com/907/42/spruce-90742278.html) | Aircraft-related brand use and software-game/simulator filing; third-party status pages differ, and current official status was not verified. No legal conclusion. |
| Spruz | [2010 company announcement](https://www.prnewswire.com/news-releases/spruz-prepares-for-influx-of-ning-users-92755569.html) | Historical social-website platform; current operation unverified. |
| GooseFlow | [Chrome Web Store listing](https://chromewebstore.google.com/detail/gooseflow/mkkhmojcejcmomhejabhbhcgabdkjiha) | Browser-rendered extension listing. The .com separately shows a hosting placeholder; ownership relationship unverified. |
| GooseStack | [Public repository](https://github.com/TheBigAndFamousGoose/goosestack) | Source and installer accompany the product page. Local browser site load stalled; installer not executed. |
| Goosed | [Agent architecture discussion](https://github.com/aaif-goose/goose/discussions/7697) | Existing developer executable name in the separate Goose agent project. |
| Goose Sluice | [itch.io profile](https://goose-sluice.itch.io/) | Exact game-developer name, not a competing language. |
| TwoDucks | [Esolang page](https://esolangs.org/wiki/TwoDucks) | Unimplemented esoteric-language concept, page last edited in 2020. |

Name similarity, exact use, operating-product evidence and domain availability are separate questions. A parked or inaccessible website does not establish abandonment, and an available alternate extension does not erase an existing name.

## Domain extensions and prices

Cloudflare’s December 7 observations: standard `.dev` registration $8.20 first year, $12.20 annual renewal; `.io` $32 first year, $50 annual renewal. These include first-year discounts and can change; check checkout before purchase. [Current pricing](https://pricing.registrar.cloudflare.com/).

`.dev` is a natural primary address for the language. `.io` is officially the British Indian Ocean Territory country-code domain; its input/output association is informal industry usage. `.ai` is optional for a language designed to be easy for LLMs to author, rather than an AI product itself. [IANA](https://www.iana.org/domains/root/db/io.html).

## All checked candidates

Latest recorded observation per exact domain; some candidates were checked only in selected extensions. Excluded Mother Goose is omitted from this active table, with its original evidence preserved in JSON.

| Name | Available .com | Available .dev | Available .io | Available .ai | Latest check (UTC) |
| --- | --- | --- | --- | --- | --- |
| Spruce Goose |  | sprucegoose.dev | sprucegoose.io | sprucegoose.ai | 2026-12-08 |
| Silly Goose |  |  |  |  | 2026-12-07 |
| Loose Goose |  |  | loosegoose.io | loosegoose.ai | 2026-12-08 |
| Goose On The Loose |  | gooseontheloose.dev | gooseontheloose.io | gooseontheloose.ai | 2026-12-07 |
| Golden Goose |  |  |  |  | 2026-12-07 |
| Wild Goose |  |  |  |  | 2026-12-07 |
| Goose Bumps |  |  |  |  | 2026-12-07 |
| Goose Egg |  | gooseegg.dev | gooseegg.io | gooseegg.ai | 2026-12-07 |
| Goose Eggs |  | gooseeggs.dev | gooseeggs.io | gooseeggs.ai | 2026-12-07 |
| Goose Chase |  |  | goosechase.io |  | 2026-12-07 |
| Great Goose |  | greatgoose.dev | greatgoose.io | greatgoose.ai | 2026-12-07 |
| Good Goose |  |  |  | goodgoose.ai | 2026-12-07 |
| Go Goose |  |  |  | gogoose.ai | 2026-12-07 |
| Goose Works |  |  |  |  | 2026-12-07 |
| Goose Flow |  | gooseflow.dev | gooseflow.io | gooseflow.ai | 2026-12-07 |
| Goose Signal |  | goosesignal.dev | goosesignal.io | goosesignal.ai | 2026-12-07 |
| Signal Goose | signalgoose.com | signalgoose.dev | signalgoose.io | signalgoose.ai | 2026-12-07 |
| Goose Wire |  | goosewire.dev | goosewire.io | goosewire.ai | 2026-12-07 |
| Live Goose |  | livegoose.dev | livegoose.io | livegoose.ai | 2026-12-07 |
| Full Goose | fullgoose.com | fullgoose.dev | fullgoose.io | fullgoose.ai | 2026-12-07 |
| Goose Nest |  | goosenest.dev | goosenest.io |  | 2026-12-07 |
| Goose Stack |  |  | goosestack.io |  | 2026-12-07 |
| Hyper Goose |  | hypergoose.dev | hypergoose.io | hypergoose.ai | 2026-12-07 |
| Gosling |  |  |  |  | 2026-12-07 |
| Gander |  |  |  |  | 2026-12-08 |
| Honk |  |  |  |  | 2026-12-07 |
| Flock |  |  |  |  | 2026-12-07 |
| Goosed |  | goosed.dev |  |  | 2026-12-07 |
| Goosed Up |  | goosedup.dev | goosedup.io | goosedup.ai | 2026-12-07 |
| Spruce |  |  |  |  | 2026-12-08 |
| Spruced |  |  |  |  | 2026-12-07 |
| Spruced Goose |  | sprucedgoose.dev | sprucedgoose.io | sprucedgoose.ai | 2026-12-07 |
| Unbound Goose |  | unboundgoose.dev | unboundgoose.io | unboundgoose.ai | 2026-12-07 |
| Goose Unbound | gooseunbound.com | gooseunbound.dev | gooseunbound.io | gooseunbound.ai | 2026-12-07 |
| Unbridled Goose | unbridledgoose.com | unbridledgoose.dev | unbridledgoose.io | unbridledgoose.ai | 2026-12-07 |
| Uncaged Goose | uncagedgoose.com | uncagedgoose.dev | uncagedgoose.io | uncagedgoose.ai | 2026-12-07 |
| Goose Unleashed | gooseunleashed.com | gooseunleashed.dev | gooseunleashed.io | gooseunleashed.ai | 2026-12-07 |
| Free Goose |  | freegoose.dev | freegoose.io | freegoose.ai | 2026-12-07 |
| Free Range Goose | freerangegoose.com | freerangegoose.dev | freerangegoose.io | freerangegoose.ai | 2026-12-07 |
| Reactive Goose | reactivegoose.com | reactivegoose.dev | reactivegoose.io | reactivegoose.ai | 2026-12-07 |
| Concurrent Goose | concurrentgoose.com | concurrentgoose.dev | concurrentgoose.io | concurrentgoose.ai | 2026-12-07 |
| Parallel Goose | parallelgoose.com | parallelgoose.dev | parallelgoose.io | parallelgoose.ai | 2026-12-07 |
| Goose Parallel | gooseparallel.com | gooseparallel.dev | gooseparallel.io | gooseparallel.ai | 2026-12-07 |
| Goose Pulse | goosepulse.com | goosepulse.dev | goosepulse.io | goosepulse.ai | 2026-12-07 |
| Pulse Goose | pulsegoose.com | pulsegoose.dev | pulsegoose.io | pulsegoose.ai | 2026-12-07 |
| Goose Sync | goosesync.com | goosesync.dev | goosesync.io | goosesync.ai | 2026-12-07 |
| Goose Flux | gooseflux.com | gooseflux.dev | gooseflux.io | gooseflux.ai | 2026-12-07 |
| Flux Goose | fluxgoose.com | fluxgoose.dev | fluxgoose.io | fluxgoose.ai | 2026-12-07 |
| Goose Ripple | gooseripple.com | gooseripple.dev | gooseripple.io | gooseripple.ai | 2026-12-07 |
| Ripple Goose | ripplegoose.com | ripplegoose.dev | ripplegoose.io | ripplegoose.ai | 2026-12-07 |
| Goose Spark | goosespark.com | goosespark.dev | goosespark.io | goosespark.ai | 2026-12-07 |
| Spark Goose |  | sparkgoose.dev | sparkgoose.io | sparkgoose.ai | 2026-12-07 |
| Goose Flight |  | gooseflight.dev | gooseflight.io | gooseflight.ai | 2026-12-07 |
| Goose Glide | gooseglide.com | gooseglide.dev | gooseglide.io | gooseglide.ai | 2026-12-07 |
| Gaggle |  |  |  |  | 2026-12-07 |
| Skein |  |  |  |  | 2026-12-07 |
| Signaled |  | signaled.dev |  |  | 2026-12-07 |
| Signalled |  | signalled.dev |  |  | 2026-12-07 |
| Unbound |  |  |  |  | 2026-12-07 |
| Uncaged |  |  |  |  | 2026-12-07 |
| Duck Duck |  |  |  |  | 2026-12-08 |
| Duck Duck Goose |  |  |  |  | 2026-12-08 |
| Two Ducks |  |  | twoducks.io | twoducks.ai | 2026-12-08 |
| Goose Juice |  | goosejuice.dev | goosejuice.io | goosejuice.ai | 2026-12-08 |
| Juice Goose |  | juicegoose.dev | juicegoose.io | juicegoose.ai | 2026-12-08 |
| Goose Sluice | goosesluice.com | goosesluice.dev | goosesluice.io | goosesluice.ai | 2026-12-08 |
| Sluice Goose | sluicegoose.com | sluicegoose.dev | sluicegoose.io | sluicegoose.ai | 2026-12-08 |
| Goose Loose | gooseloose.com | gooseloose.dev | gooseloose.io | gooseloose.ai | 2026-12-08 |
| Goose Reduce | goosereduce.com | goosereduce.dev | goosereduce.io | goosereduce.ai | 2026-12-08 |
| Reduce Goose |  | reducegoose.dev | reducegoose.io | reducegoose.ai | 2026-12-08 |
| Goose Truce |  | goosetruce.dev | goosetruce.io | goosetruce.ai | 2026-12-08 |
| Truce Goose | trucegoose.com | trucegoose.dev | trucegoose.io | trucegoose.ai | 2026-12-08 |
| Goose Caboose |  | goosecaboose.dev | goosecaboose.io | goosecaboose.ai | 2026-12-08 |
| Goose Induce | gooseinduce.com | gooseinduce.dev | gooseinduce.io | gooseinduce.ai | 2026-12-08 |
| Sluice |  |  |  |  | 2026-12-08 |
| Goose Spruce | goosespruce.com | goosespruce.dev | goosespruce.io | goosespruce.ai | 2026-12-08 |
| GRASP |  |  |  |  | 2026-12-08 |
| GASP |  |  |  |  | 2026-12-08 |
| GRAFT |  |  |  |  | 2026-12-08 |
| GRAIL |  |  |  |  | 2026-12-08 |
| FANGS |  |  |  |  | 2026-12-08 |
| GUST |  |  |  |  | 2026-12-08 |
| WINGS |  |  |  |  | 2026-12-08 |
| WAGS |  |  |  |  | 2026-12-08 |
| ARCS |  |  |  |  | 2026-12-08 |
| GLOSS |  |  |  |  | 2026-12-08 |
| Goose Grasp | goosegrasp.com | goosegrasp.dev | goosegrasp.io | goosegrasp.ai | 2026-12-08 |
| Goose Gust | goosegust.com | goosegust.dev | goosegust.io | goosegust.ai | 2026-12-08 |
| Goose Graft | goosegraft.com | goosegraft.dev | goosegraft.io | goosegraft.ai | 2026-12-08 |
| Goose Gasp | goosegasp.com | goosegasp.dev | goosegasp.io | goosegasp.ai | 2026-12-08 |
| FARS |  |  |  |  | 2026-12-08 |
| FRAGS |  |  |  |  | 2026-12-08 |
| GAFRA |  | gafra.dev | gafra.io | gafra.ai | 2026-12-08 |
| GAFRI |  | gafri.dev | gafri.io | gafri.ai | 2026-12-08 |
| GARSI |  | garsi.dev | garsi.io | garsi.ai | 2026-12-08 |
| GASPR |  |  |  | gaspr.ai | 2026-12-08 |
| AFRA |  |  |  |  | 2026-12-08 |
| SPRUCE |  |  |  |  | 2026-12-08 |
| SPRUZ |  | spruz.dev | spruz.io | spruz.ai | 2026-12-08 |
| SPRCE |  | sprce.dev | sprce.io | sprce.ai | 2026-12-08 |
| SPRUZE |  | spruze.dev | spruze.io | spruze.ai | 2026-12-08 |
| SPROOSE |  | sproose.dev |  | sproose.ai | 2026-12-08 |
| SPRUCE Goose |  | sprucegoose.dev | sprucegoose.io | sprucegoose.ai | 2026-12-08 |
| SPRCE Goose | sprcegoose.com | sprcegoose.dev | sprcegoose.io | sprcegoose.ai | 2026-12-08 |
| SPRUZ Goose | spruzgoose.com | spruzgoose.dev | spruzgoose.io | spruzgoose.ai | 2026-12-08 |
| Get Spruce |  | getspruce.dev |  | getspruce.ai | 2026-12-08 |
| Go Spruce |  | gospruce.dev |  | gospruce.ai | 2026-12-08 |
| Spruce Lang | sprucelang.com | sprucelang.dev | sprucelang.io | sprucelang.ai | 2026-12-08 |
| Spruz Lang | spruzlang.com | spruzlang.dev | spruzlang.io | spruzlang.ai | 2026-12-08 |
| Gander Lang | ganderlang.com | ganderlang.dev | ganderlang.io | ganderlang.ai | 2026-12-08 |
| Gander Stack | ganderstack.com | ganderstack.dev | ganderstack.io | ganderstack.ai | 2026-12-10 |
| Get Gander |  | getgander.dev | getgander.io | getgander.ai | 2026-12-10 |
| Use Gander |  | usegander.dev | usegander.io |  | 2026-12-10 |
| Goose Gander |  | goosegander.dev | goosegander.io | goosegander.ai | 2026-12-10 |
| Gander Goose |  | gandergoose.dev | gandergoose.io | gandergoose.ai | 2026-12-10 |
| Gander Kit | ganderkit.com | ganderkit.dev | ganderkit.io | ganderkit.ai | 2026-12-10 |
| Gander Web |  | ganderweb.dev | ganderweb.io | ganderweb.ai | 2026-12-10 |
| Gander Dev |  | ganderdev.dev | ganderdev.io | ganderdev.ai | 2026-12-10 |

## Maintained research files

- [Structured research and domain observations](../research/naming/domain-research.json)
- [December 7 evidence](../research/naming/evidence/2026-12-07)
- [December 8 evidence](../research/naming/evidence/2026-12-08)
- [December 10 Gander framework evidence](../research/naming/evidence/2026-12-10)
- [Project introduction](../../README.md)

Next: compare GanderGoose, GooseGander, GanderKit and GanderStack for spoken clarity and framework positioning, then review the preferred exact name and refresh its domain before registration. A name choice does not by itself authorize a source rename or purchase.

## GNDR — December 10 exploration

GNDR is a vowel-less spelling of Gander. Short and visually distinctive, but pronunciation is not self-evident and readers may interpret it as gender or individual letters. Initial exact-name search found unrelated disaster-resilience organization GNDR and statistical research terminology; it did not establish a competing full-stack application framework. This is a limited search, not clearance.

Cloudflare returned **gndr.dev** and **gndr.ai** as registrable; **gndr.com** and **gndr.io** were unavailable. Evidence: `docs/research/naming/evidence/2026-12-10/gndr-domain-check.json`. No purchase or name selection.

Existing-use sources: [GNDR disaster-resilience network](https://www.gndr.org/resources/), [Generalized Neural Distributional Regression research](https://arxiv.org/abs/2607.14122). These are different categories from the proposed Goose framework.

## Gandr — December 10 exploration

Gandr is easier to read as Gander than GNDR. Exact-name existing software includes a published photo-collage app and Gandr AI text-to-speech with a substantive website and public Python/JavaScript SDK repositories. Neither is a full-stack framework; the developer-package namespace is nevertheless more crowded. Service execution was not tested.

Cloudflare returned **gandr.dev** as registrable; **gandr.com**, **gandr.io** and **gandr.ai** were unavailable. Evidence: `docs/research/naming/evidence/2026-12-10/gandr-domain-check.json`. No purchase or selection.

Primary sources inspected: [Gandr AI](https://gandr.ai/), [Gandr-AI repositories](https://github.com/Gandr-AI), [Gandr photo collage on Google Play](https://play.google.com/store/apps/details?id=app.gandr).

## Website/identity direction — December 10

Toby reaffirmed Gandr as the current preferred working name because it pairs with Goose, and requested logo/companion-mascot exploration alongside a modern website refresh. Track the actual work in B088–B090 in [burndown.md](burndown.md); those entries are queued, not implementation or domain-purchase authorization. Keep the existing Gandr/gandr.dev evidence above; the current request reports domain availability without replacing earlier existing-use research.

## Decision, December 10

Toby selected **Gandr** as the project name and kept **GSX** for component files. The short `g` mark fits both Goose and Gandr. This selects the name; it does not register a domain or establish exclusive use. Prior domain/name research above remains historical evidence. Logo/mascot work remains B090.


## File extension discussion — December17

Toby asked whether `.gsx` needs a literal acronym expansion or whether the files
should be `.gandr`. Current recommendation: retain `.gsx` as the recognizable
Goose/Gandr-with-markup convention; an exact expansion is unnecessary. “Gandr Syntax eXtension” is a possible expansion; no forced acronym is required. `.gandr`
would communicate a broader language identity, which can be considered later.
This discussion does not authorize renaming files, compiler flags or editor
associations.
