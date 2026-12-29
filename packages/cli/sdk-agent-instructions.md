# Instructions for agents authoring with this SDK

Start with `gandr guide` and `gandr guide list --json`. The selected compiler
embeds those cards; a topic query such as `gandr guide profiles` or
`gandr guide GANDR-R002` needs no project, documentation files or network.
Keep the reported compiler build and guide-set identity with diagnostic evidence.

For Goose/Gandr implementation and resource-sensitive design, load
`skills/goose-gandr-authoring/SKILL.md`, or use `gandr guide goose-authoring`
without a checkout. It covers SDK ownership/buffer/layout patterns and the
focused diagnostic loop; it does not require an optimization campaign.

Read `docs/index.md`, `docs/authoring-guide.md` and `docs/profile-matrix.md` relative to this
SDK root. Use the root `VERSION` and the project's `.gandr-version`; do not infer
supported syntax from another framework or a newer online example. Use one
documented profile at a time and preserve its explicit bounds.

Run the real compiler/check/build commands described there. Resolve diagnostics
using their code, source location and the shipped
`framework/docs/diagnostics/` guides. Do not weaken validation, edit generated
files or change a project SDK pin to conceal a failure. Examples and test logs
are evidence only for their stated targets, not proof of every combination.

For resumable projects, `gandr check --diagnostics json` reports compiler
diagnostics directly from the project root; success is quiet. Use focused
checks while editing and build/run when the changed behavior needs it. Do not
repeat doctor, plan, SDK packaging or broad suites for every small change.
