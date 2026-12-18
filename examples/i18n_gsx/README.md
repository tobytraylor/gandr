# Generated messages in GSX

This source-backed example uses the existing generated i18n API: an ordinary
Goose module import, an explicit typed `messages::Locale`, and generated
parameterized/plural message functions. The catalog remains the sole source of
translations; the GSX files do not duplicate English or Spanish text.

`Component.gsx` demonstrates parameterized and plural messages. Its `App` owns
the locale and count signals; `MessagePanel` receives them as readonly typed
props. The buttons update the owner to switch locale and change the plural
count. This keeps locale ownership explicit and avoids assigning to a component
prop.

Run `python3 scripts/build-i18n-gsx.py` from the repository root to generate the
message package, compile this component and execute the native/Wasm proof.
The website uses the same source at `/docs/examples/i18n-messages`, with a live
`/demos/i18n` preview. No implicit locale lookup, JavaScript translation runtime
or i18n-specific compiler recognizer is involved.
