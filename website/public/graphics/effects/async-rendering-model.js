export const ASYNC_RENDER_DURATION = 14;
export const REVEAL_ORDERS = Object.freeze([
  "sequential",
  "together",
  "natural",
]);
export const ASYNC_RENDER_DEFAULTS = Object.freeze({
  order: "sequential",
  speed: 1,
  wait: 2.1,
  fps: 30,
});
export const COMPONENTS = Object.freeze(
  [
    { depth: 0, length: 1, returns: [] },
    { depth: 1, length: 0.75, returns: [] },
    { depth: 1, length: 0.95, returns: [] },
    { depth: 2, length: 0.88, returns: [2.8, 6] },
    { depth: 2, length: 0.82, returns: [8.3] },
    { depth: 2, length: 0.94, returns: [1.8, 3.4] },
    { depth: 1, length: 0.9, returns: [], kind: "section" },
    { depth: 2, length: 0.7, returns: [], kind: "toolbar" },
    { depth: 2, length: 0.95, returns: [5.1], kind: "chart" },
    { depth: 2, length: 1, returns: [], kind: "list" },
    { depth: 3, length: 0.88, returns: [], kind: "list-item" },
    { depth: 3, length: 0.76, returns: [], kind: "list-item" },
    { depth: 3, length: 0.94, returns: [7.4], kind: "list-item" },
    { depth: 3, length: 0.86, returns: [], kind: "list-item" },
    { depth: 3, length: 0.68, returns: [], kind: "list-item" },
    { depth: 3, length: 0.9, returns: [9.5], kind: "list-item" },
    { depth: 3, length: 0.94, returns: [], kind: "list-item" },
    { depth: 3, length: 0.82, returns: [], kind: "list-item" },
    { depth: 3, length: 0.92, returns: [10.1], kind: "list-item" },
    { depth: 1, length: 0.66, returns: [] },
  ].map((row, index, rows) =>
    Object.freeze({
      ...row,
      id: index,
      parent: rows.findLastIndex(
        (candidate, i) => i < index && candidate.depth < row.depth,
      ),
      returns: Object.freeze(row.returns),
    }),
  ),
);
export const REVEAL_GROUP = Object.freeze([3, 4, 5]);
export function normalizeAsyncRendering(
  input = {},
  base = ASYNC_RENDER_DEFAULTS,
) {
  const result = { order: input.order ?? base.order };
  if (!REVEAL_ORDERS.includes(result.order))
    throw new TypeError("Unknown reveal order");
  for (const [key, min, max] of [
    ["speed", 0.25, 2],
    ["wait", 0, 4],
    ["fps", 24, 60],
  ]) {
    const value = input[key] ?? base[key];
    if (typeof value !== "number" || !Number.isFinite(value))
      throw new TypeError(key + " must be finite");
    result[key] = Math.max(min, Math.min(max, value));
  }
  return result;
}
export const smooth = (value) => {
  const p = Math.max(0, Math.min(1, value));
  return p * p * (3 - 2 * p);
};
export const outputEase = (value) => {
  const p = Math.max(0, Math.min(1, value));
  return 1 - (1 - p) ** 3;
};
export function sampleAsyncRendering(seconds, options = ASYNC_RENDER_DEFAULTS) {
  if (typeof seconds !== "number" || !Number.isFinite(seconds))
    throw new TypeError("Time must be finite");
  const time = Math.max(0, seconds) * options.speed,
    phase = time % ASYNC_RENDER_DURATION;
  let next = 0.2;
  const rows = COMPONENTS.map((row) => {
    const readyAt = row.returns.length ? Math.max(...row.returns) + 0.22 : 0;
    const visitAt = next;
    // One absolute budget for the whole document, never a fresh wait per row.
    const emitAt = Math.max(visitAt, Math.min(readyAt, options.wait));
    next = emitAt + 0.38;
    const deferred = readyAt > emitAt;
    const initialAt = emitAt + 0.6;
    const patchAt = deferred ? Math.max(readyAt, initialAt + 0.1) : null;
    const receivedAt = deferred ? patchAt + 0.6 : initialAt;
    return {
      ...row,
      readyAt,
      visitAt,
      emitAt,
      deferred,
      initialAt,
      patchAt,
      receivedAt,
      ready: phase >= readyAt,
      received: phase >= receivedAt,
      initialReceived: phase >= initialAt,
    };
  });
  const revealAt = rows.map((row) => row.receivedAt + 0.16);
  if (options.order === "together") {
    const at = Math.max(...REVEAL_GROUP.map((i) => revealAt[i]));
    REVEAL_GROUP.forEach((i) => {
      revealAt[i] = at;
    });
  } else if (options.order === "sequential") {
    let at = 0;
    REVEAL_GROUP.forEach((i) => {
      at = Math.max(at, revealAt[i]);
      revealAt[i] = at;
    });
  }
  rows.forEach((row, i) => {
    row.revealAt = revealAt[i];
    row.visible = phase >= row.revealAt;
  });
  const transfers = [];
  for (const row of rows)
    for (const [kind, start] of [
      [row.deferred ? "slot" : "content", row.emitAt],
      ["patch", row.patchAt],
    ]) {
      if (start !== null && phase >= start && phase < start + 0.6)
        transfers.push({ id: row.id, kind, progress: (phase - start) / 0.6 });
    }
  const requests = [];
  rows.forEach((row) =>
    row.returns.forEach((returnedAt, index) => {
      const start = 0.05 + index * 0.06;
      let state = "pending",
        progress = 0;
      if (phase < start || phase >= returnedAt) return;
      if (phase < start + 0.55) {
        state = "outbound";
        progress = (phase - start) / 0.55;
      } else if (phase >= returnedAt - 0.55) {
        state = "returning";
        progress = (phase - (returnedAt - 0.55)) / 0.55;
      }
      requests.push({ id: row.id, index, state, progress, returnedAt, start });
    }),
  );
  let cursor = -0.55,
    waiting = false;
  for (const row of rows) {
    if (phase < row.visitAt) break;
    if (phase < row.emitAt) {
      cursor = row.id - 0.55;
      waiting = true;
      break;
    }
    cursor = row.id - 0.55 + smooth((phase - row.emitAt) / 0.38);
  }
  return {
    time,
    phase,
    rows,
    transfers,
    requests,
    cursor,
    waiting,
    fade: 1 - smooth((phase - 12.8) / 0.9),
    complete: rows.every((row) => row.received),
  };
}
export function componentBar(width, dependencies = 0) {
  const gapWidth = Math.min(23, width * 0.14);
  const gaps = Array.from({ length: dependencies }, (_, index) => ({
    x: (width * (index + 1)) / (dependencies + 1) - gapWidth / 2,
    width: gapWidth,
  }));
  const segments = [];
  let x = 0;
  for (const gap of gaps) {
    segments.push({ x, width: gap.x - x });
    x = gap.x + gap.width;
  }
  segments.push({ x, width: width - x });
  return { segments, gaps };
}
