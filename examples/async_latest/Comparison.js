// Plain-JavaScript counterpart for the bounded async-latest example.
// Both requests start immediately. Until the new generation has both values,
// snapshot() uses ready values from that run and the last coherent published
// pair for the other sibling. Older completions cannot replace newer data.
const UNSET = Symbol("unset");

export function createAsyncLatest({ request }) {
  let generation = 0;
  let active = null;
  let published = null;
  let acceptedCompletions = 0;
  let staleCompletions = 0;

  function start(input) {
    const run = { generation: ++generation, fast: UNSET, slow: UNSET };
    active = run;
    for (const name of ["fast", "slow"]) {
      const pending = request(name, input);
      Promise.resolve(pending).then((value) => {
        if (active !== run) {
          staleCompletions += 1;
          return;
        }
        run[name] = value;
        acceptedCompletions += 1;
        if (run.fast !== UNSET && run.slow !== UNSET) {
          published = { fast: run.fast, slow: run.slow };
        }
      });
    }
    return run.generation;
  }

  function snapshot() {
    if (!active) throw new Error("async-latest has not started");
    if (!published && (active.fast === UNSET || active.slow === UNSET)) {
      throw new Error("async-latest has no coherent published value");
    }
    const fast = active.fast === UNSET ? published.fast : active.fast;
    const slow = active.slow === UNSET ? published.slow : active.slow;
    return {
      generation: active.generation,
      ready: active.fast !== UNSET && active.slow !== UNSET,
      fast: fast === UNSET ? null : fast,
      slow: slow === UNSET ? null : slow,
      acceptedCompletions,
      staleCompletions,
    };
  }

  return { start, snapshot };
}
