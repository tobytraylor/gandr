// An educational timeline; Goose owns its state and the host supplies a clock.
fn ExecutionNode(
    phase: i64,
    streaming: bool,
    root: bool,
    request: bool,
    depth: i64,
    ready: i64,
    returning: i64,
    visit: i64,
    slot: i64,
    patch: i64
) {
    return (
        <div
            class={
                [
                    "execution-node",
                    {
                        "node-child": depth == 1,
                        "node-grandchild": depth == 2,
                        "node-ready": phase >= ready,
                        "node-pending": phase >= 1 && phase < ready,
                        "node-visiting":(
                            !streaming && phase == visit
                        )
                            ||(
                            streaming
                                &&(
                                (root && phase == 2)
                                    ||(
                                    slot > 0
                                        &&(
                                        phase == slot
                                            ||(
                                            slot == 4 && phase == 3
                                        )
                                    )
                                )
                            )
                        ),
                        "node-patching": streaming && patch > 0
                            && phase
                            == patch
                    }
                ]
            }
        >
            <div
                class="node-shape"
                aria-label={
                    phase >= ready ? "Ready": phase > 0 ? "Waiting": "Not started"
                }
            >
                <span
                    class="render-pointer"
                    aria-hidden="true"
                >▸</span>
                <span
                    class={
                        phase >= 1 && phase < ready ? "node-spinner": "node-spinner is-hidden"
                    }
                    aria-hidden="true"
                ></span>
            </div>
            <div
                class={
                    request ? "node-network": "node-network no-request"
                }
            >
                <div
                    class={
                        request ? "node-wire": "node-wire is-hidden"
                    }
                >
                    <span
                        class={
                            [
                                "request-flight",
                                {
                                    "flight-out": phase >= 1
                                        && phase < returning,
                                    "flight-back": phase >= returning
                                        && phase < ready,
                                    "flight-hidden": phase == 0
                                        || phase >= ready
                                }
                            ]
                        }
                        aria-hidden="true"
                    ></span>
                </div>
                <span
                    class={
                        request ? "service-box": "service-box is-hidden"
                    }
                    aria-hidden="true"
                ></span>
            </div>
        </div>
    );
}

fn OutputBlock(
    phase: i64,
    show: i64,
    ready: i64,
    patch: i64,
    depth: i64
) {
    return (
        <div
            class={
                [
                    "output-block",
                    {
                        "is-hidden": phase < show,
                        "output-child": depth == 1,
                        "output-grandchild": depth == 2,
                        "output-hole": phase < ready,
                        "output-filled": phase >= ready,
                        "output-patching": patch > 0 && phase
                            == patch
                    }
                ]
            }
            aria-label={
                phase < ready ? "Placeholder": "Ready output"
            }
        ></div>
    );
}

fn OutputShapes(phase: i64, streaming: bool) {
    return (
        <div class="output-stack">
            <OutputBlock
                phase={phase}
                show={streaming ? 2: 12}
                ready={streaming ? 2: 12}
                patch={-1}
                depth={0}
            />
            <OutputBlock
                phase={phase}
                show={streaming ? 4: 13}
                ready={streaming ? 9: 13}
                patch={streaming ? 9: -1}
                depth={1}
            />
            <OutputBlock
                phase={phase}
                show={streaming ? 5: 14}
                ready={streaming ? 11: 14}
                patch={streaming ? 11: -1}
                depth={1}
            />
            <OutputBlock
                phase={phase}
                show={streaming ? 6: 15}
                ready={streaming ? 10: 15}
                patch={streaming ? 10: -1}
                depth={1}
            />
            <OutputBlock
                phase={phase}
                show={streaming ? 7: 16}
                ready={streaming ? 12: 16}
                patch={streaming ? 12: -1}
                depth={1}
            />
            <OutputBlock
                phase={phase}
                show={streaming ? 12: 17}
                ready={streaming ? 12: 17}
                patch={streaming ? 12: -1}
                depth={2}
            />
        </div>
    );
}

fn Page() {
    signal phase = 0;
    signal playing = false;
    signal streaming = true;
    signal slow = true;
    signal last = streaming ? 13: 18;
    return (
        <main
            class={
                [
                    "execution-demo",
                    {
                        "execution-paused": !playing || phase >= last
                    }
                ]
            }
        >
            <Title>Work and rendering / Gandr</Title>
            <header class="execution-heading">
                <h1>Work and rendering</h1>
                <p>A slowed illustration of work starting, results returning, and output appearing.</p>
            </header>
            <div
                class="execution-modes"
                role="group"
                aria-label="Illustration mode"
            >
                <button
                    type="button"
                    aria-pressed={!streaming}
                    onClick={
                        () => {
                            streaming = false;
                            phase = 0;
                            playing = false;
                        }
                    }
                >Wait for all</button>
                <button
                    type="button"
                    aria-pressed={streaming}
                    onClick={
                        () => {
                            streaming = true;
                            phase = 0;
                            playing = false;
                        }
                    }
                >Stream as ready</button>
            </div>
            <div
                class="execution-controls"
                role="group"
                aria-label="Playback controls"
            >
                <button
                    type="button"
                    class="execution-play"
                    onClick={
                        () => {
                            playing = phase >= last ? true: !playing;
                            phase = phase >= last ? 0: phase;
                        }
                    }
                >{
                    phase >= last ? "Replay": playing ? "Pause": "Play"
                }
                </button>
                <button
                    type="button"
                    disabled={phase >= last}
                    onClick={() => { playing = false; phase++; }}
                >Step</button>
                <button
                    type="button"
                    onClick={() => { phase = 0; playing = false; }}
                >Reset</button>
                <button
                    type="button"
                    onClick={() => slow = !slow}
                >{slow ? "Speed: slow": "Speed: normal"}</button>
                <span
                    class="execution-frame"
                >{phase} / {last}</span>
                <button
                    type="button"
                    class="gandr-document-clock"
                    value={slow ? 1100: 550}
                    disabled={!playing || phase >= last}
                    aria-hidden="true"
                    tabindex="-1"
                    onClick={
                        () => {
                            phase = phase < last ? phase + 1: phase;
                        }
                    }
                >Advance playback clock</button>
            </div>
            <progress
                class="execution-progress"
                value={phase}
                max={last}
                aria-label="Playback progress"
            ></progress>
            <p
                class={streaming ? "execution-budget": "is-hidden"}
            >
            {
                phase < 4 ? "One shared wait": "Wait expired — continue with placeholders"
            }
            </p>
            <p
                class="execution-narration"
            >{
                phase == 0 ? "Ready to start.":
                phase == 1 ? "Independent requests start together.":
                phase == 2 ? (
                    streaming ? "Available static HTML is sent while requests are pending.": "Requests continue together."
                ):
                phase == 3 ? (
                    streaming ? "A pending item briefly holds the renderer.": "Each request progresses independently."
                ):
                phase == 4 ? (
                    streaming ? "The shared wait expires. Leave a placeholder and continue.": "A response is returning."
                ):
                phase == 5 ? (
                    streaming ? "A result is ready. Its slot waits for the initial traversal to finish.": "A result also makes its waiting child ready."
                ):
                phase == 6 ? (
                    streaming ? "Another pending item becomes a placeholder.": "A later item returns first."
                ):
                phase == 7 ? (
                    streaming ? "A faster sibling is ready. Initial HTML continues streaming.": "A later item is ready before an earlier item."
                ):
                phase == 8 ? (
                    streaming ? "Initial traversal finishes. Ready results can now patch their slots.": "Another response returns."
                ):
                phase == 9 ? (
                    streaming ? "The first queued result fills its slot.": "Only one request is still pending."
                ):
                phase == 10 ? (
                    streaming ? "A later sibling fills its own slot.": "Ready work is retained while the last request finishes."
                ):
                phase == 11 ? (
                    streaming ? "Another slot fills while the final response returns.": "The last response returns."
                ):
                phase == 12 ? (
                    streaming ? "The final result and its waiting child fill the remaining gap.": "All results are ready. Rendering begins."
                ):
                streaming ? "Complete.":
                phase < 18 ? "Ready items render in order.": "Complete."
            }
            </p>
            <div class="execution-legend">
                <span><span class="legend-box"></span>Waiting</span>
                <span><span class="legend-box legend-ready"></span>Ready</span>
                <span><span class="legend-box legend-render"></span>Renderer</span>
                <span><span class="legend-box legend-hole"></span>Placeholder</span>
            </div>
            <div class="execution-lane-headings">
                <span>Work</span>
                <span>Requests and responses</span>
            </div>
            <div class="execution-tree">
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={true}
                    request={true}
                    depth={0}
                    ready={5}
                    returning={4}
                    visit={12}
                    slot={-1}
                    patch={-1}
                />
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={false}
                    request={false}
                    depth={1}
                    ready={5}
                    returning={0}
                    visit={13}
                    slot={4}
                    patch={9}
                />
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={false}
                    request={true}
                    depth={1}
                    ready={9}
                    returning={8}
                    visit={14}
                    slot={5}
                    patch={11}
                />
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={false}
                    request={true}
                    depth={1}
                    ready={7}
                    returning={6}
                    visit={15}
                    slot={6}
                    patch={10}
                />
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={false}
                    request={true}
                    depth={1}
                    ready={12}
                    returning={11}
                    visit={16}
                    slot={7}
                    patch={12}
                />
                <ExecutionNode
                    phase={phase}
                    streaming={streaming}
                    root={false}
                    request={false}
                    depth={2}
                    ready={12}
                    returning={0}
                    visit={17}
                    slot={-1}
                    patch={12}
                />
            </div>
            <div class="execution-bottom">
                <section
                    class="execution-stream"
                    aria-label="Sent output"
                >
                    <h2>Sent</h2>
                    <p
                        class={
                            phase < (streaming ? 2: 12) ? "output-empty": "is-hidden"
                        }
                    >Nothing sent yet</p>
                    <OutputShapes
                        phase={phase}
                        streaming={streaming}
                    />
                </section>
                <section
                    class="execution-browser"
                    aria-label="What appears on the page"
                >
                    <h2>Page</h2>
                    <div class="browser-content">
                        <p
                            class={
                                phase < (streaming ? 2: 12) ? "output-empty": "is-hidden"
                            }
                        >Waiting…</p>
                        <OutputShapes
                            phase={phase}
                            streaming={streaming}
                        />
                    </div>
                </section>
            </div>
        </main>
    );
}
