# Scaffold extension review

The first source-backed scaffold profiles are `minimal` and
`filesystem-site`. The latter is a complete profile, not an extension package.

The existing UI package was evaluated as the first optional extension
candidate. Its full package preview uses compiler `--include` composition, but
the bounded `Button` primitive can be copied into a consumer's `src/` tree and
imported with the supported relative GSX form (`import .ui`). The `minimal`
profile therefore supports `gandr new PATH --template=minimal --with=ui`.
The overlay copies the package's Button source, a small source-backed example
and ordinary CSS; it is not the complete `packages/ui` library.

The i18n package currently requires a separate catalog generator and generated
module; auth requires server/session integration and native prerequisites;
search consumes a site-export manifest. None is a valid optional scaffold
overlay for the current resumable profile. Do not add flags that copy files
without wiring them into `build.goose` and a passing consumer build.

The scaffold flags remain deterministic and noninteractive. Opt-in `gandr new --interactive` asks for the same supported selections. Each future
extension must provide source-backed files, explicit build configuration, no
consumer Python/Node requirement, and a focused external `new`, `check`, and
`build` proof.

Final combined-bundle qualification: `build/six-worker/ui-final/`. Installed `new PATH --with=ui` (implicit minimal), check/build and exact Button/CSS source passed without consumer Python/Node; native toolchain includes GCC plus its assembler/linker. Chromium and Firefox each verified the callback. Duplicate/unsupported choices reject before creating the destination.
