# Gandr 0.1 SDK authoring pack

Start with [the authoring guide](authoring-guide.md), then use the
[supported-profile matrix](profile-matrix.md) before combining features. This pack
ships inside the same checksum manifest as the compiler. The SDK's root
`VERSION` file selects the matching tools, runtime, browser bridge and guidance;
do not substitute guidance from another SDK version.

- [Editor and formatter setup](editor.md)
- [Compatibility, upgrades and recovery](compatibility.md)
- [Bug reports and sensitive reports](reporting.md)
- Runnable reference sources: `examples/` at the SDK root, with their own README
  and exact profile commands.
- Offline diagnostic repairs: `framework/docs/diagnostics/` at the SDK root.

For an agent, provide this pack, the project's `.gandr-version` and manifest,
and the actual diagnostic JSON. Run the existing compiler checks after edits.
These instructions do not replace static checking or authorize changing a
project's SDK pin. Internal compiler profiles remain explicit choices.

The full Learn/Reference website and every repository example are not mirrored
here. The versioned repository documentation remains the detailed contract.
