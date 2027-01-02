fn ReactivityWalkthrough() {
    signal step = 0;
    signal preview = false;
    return (
        <div class="docs-example-player reactivity-walkthrough" data-example-player="ExampleIntroCounterSource">
            <div class="code-revision-controls" role="group" aria-label="Counter steps">
                <button type="button" aria-pressed={step == 0} onClick={() => step = 0}>Basic Signal</button>
                <button type="button" aria-pressed={step == 1} onClick={() => step = 1}>Add a Memo</button>
                <button type="button" aria-pressed={step == 2} onClick={() => step = 2}>Add Effect</button>
            </div>
            <div class="example-tabs" role="group" aria-label="Example view">
                <button type="button" class={preview ? "example-tab" : "example-tab selected"} aria-pressed={!preview} onClick={() => preview = false}>Code</button>
                <button type="button" class={preview ? "example-tab selected" : "example-tab"} aria-pressed={preview} onClick={() => preview = true}>Preview</button>
                <a href="/demos/reactivity-signal" hidden={step != 0}>Open demo ↗</a>
                <a href="/demos/intro-counter" hidden={step != 1}>Open demo ↗</a>
                <a href="/demos/reactivity-effect" hidden={step != 2}>Open demo ↗</a>
            </div>
            <section class={preview ? "example-code-panel is-hidden" : "example-code-panel"} aria-label="Counter source">
                <div class="code-revisions" data-code-revisions={step}>
                    <pre data-code-revision="0" hidden={step != 0}><DocCounterSignalStep /></pre>
                    <pre data-code-revision="1" hidden={step != 1}><DocCounterSource /></pre>
                    <pre data-code-revision="2" hidden={step != 2}><DocCounterEffectStep /></pre>
                </div>
            </section>
            <section class={preview ? "example-preview-panel" : "example-preview-panel is-hidden"} aria-label="Running Counter">
                <div class="example-preview-host" hidden={step != 0}>
                    <iframe data-gandr-capture-output="true" loading={preview && step == 0 ? "eager" : "lazy"} title="Basic signal Counter" src="/demos/reactivity-signal"></iframe>
                </div>
                <div class="example-preview-host" hidden={step != 1}>
                    <iframe data-gandr-capture-output="true" loading={preview && step == 1 ? "eager" : "lazy"} title="Counter with a memo" src="/demos/intro-counter"></iframe>
                </div>
                <div class="example-preview-host" hidden={step != 2}>
                    <iframe data-gandr-capture-output="true" loading={preview && step == 2 ? "eager" : "lazy"} title="Counter with an effect" src="/demos/reactivity-effect"></iframe>
                </div>
            </section>
        </div>
    );
}
