// One wakeup for the Goose scheduler. No stream values or operator logic live here.
export function createStreamClock(api, {
  now = () => performance.now(),
  setTimer = (fn, ms) => setTimeout(fn, ms),
  clearTimer = id => clearTimeout(id),
  onError = error => { throw error; },
} = {}) {
  const origin = now();
  let timer = null, epoch = 0, closed = false;
  function disarm() {
    epoch++;
    if (timer !== null) clearTimer(timer);
    timer = null;
  }
  function elapsed() {
    const value = Math.floor(now() - origin);
    if (!Number.isSafeInteger(value) || value < 0) throw Error('Invalid monotonic stream clock');
    return value;
  }
  function dispose() {
    if (closed) return;
    closed = true; disarm(); api.dispose();
  }
  function run(action = () => {}) {
    if (closed) return false;
    disarm();
    try {
      if (!api.advance(BigInt(elapsed()))) throw Error('Goose stream scheduler stopped');
      const result = action();
      const due = Number(api.deadline());
      if (due >= 0) {
        if (!Number.isSafeInteger(due)) throw Error('Stream deadline exceeds host clock precision');
        const current = epoch;
        timer = setTimer(() => {
          if (!closed && current === epoch) { timer = null; run(); }
        }, Math.min(2147483647, Math.max(0, due - elapsed())));
      }
      return result;
    } catch (error) {
      dispose(); onError(error); return false;
    }
  }
  run();
  return { run, refresh: () => run(), dispose };
}
