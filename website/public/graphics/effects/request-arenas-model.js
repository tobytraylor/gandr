export const ARENA_DEFAULTS = Object.freeze({
  speed: 1,
  peakRate: 6,
  stageSeconds: 6,
  hold: 0.14,
  burst: 0.7,
  staggered: true,
  palette: "ember",
  grid: "auto",
  fps: 60,
  drawing: "segments",
});
export function normalizeArenaOptions(input = {}, base = ARENA_DEFAULTS) {
  const result = {};
  for (const [key, min, max] of [
    ["speed", 0.25, 2],
    ["peakRate", 0.5, 10],
    ["stageSeconds", 4, 10],
    ["hold", 0.04, 0.24],
    ["burst", 0, 1],
    ["fps", 24, 60],
  ]) {
    const value = input[key] ?? base[key] ?? ARENA_DEFAULTS[key];
    if (typeof value !== "number" || !Number.isFinite(value))
      throw new TypeError(`${key} must be finite`);
    result[key] = Math.max(min, Math.min(max, value));
  }
  result.fps = Math.round(result.fps);
  result.drawing = input.drawing ?? base.drawing ?? ARENA_DEFAULTS.drawing;
  if (!["segments", "clipping"].includes(result.drawing))
    throw new TypeError("Unknown arena drawing method");
  for (const key of ["staggered"]) {
    result[key] = input[key] ?? base[key] ?? ARENA_DEFAULTS[key];
    if (typeof result[key] !== "boolean")
      throw new TypeError(`${key} must be boolean`);
  }
  result.palette = input.palette ?? base.palette ?? ARENA_DEFAULTS.palette;
  if (!["ember", "mint", "mono"].includes(result.palette))
    throw new TypeError("Unknown arena palette");
  result.grid = input.grid ?? base.grid ?? ARENA_DEFAULTS.grid;
  if (!["auto", "1", "4", "9", "16"].includes(result.grid))
    throw new TypeError("Unknown arena layout");
  return result;
}
export const ARENA_PALETTES = Object.freeze({
  ember: {
    ink: ["#84bde3", "#78dabb", "#eda66c"],
    readout: "#fff1c9",
    result: "#77daba",
  },
  mint: {
    ink: ["#e7ae71", "#84bde3", "#78dabb"],
    readout: "#dcfff3",
    result: "#e7ae71",
  },
  mono: {
    ink: ["#b9cac5", "#d5ded8", "#a1bbb3"],
    readout: "#ffffff",
    result: "#dce5dc",
  },
});
export function arenaDuration(options) {
  return options.stageSeconds * 4.5;
}
const smooth = (value) => {
  const t = Math.max(0, Math.min(1, value));
  return t * t * (3 - 2 * t);
};
const hash = (value) => {
  const x = Math.sin(value * 127.1 + 91.7) * 43758.5453;
  return x - Math.floor(x);
};
export function arenaRate(time, options) {
  const u = Math.max(
    0,
    Math.min(
      1,
      (time - options.stageSeconds) /
        (arenaDuration(options) - options.stageSeconds),
    ),
  );
  return 0.32 + (options.peakRate - 0.32) * smooth(u);
}
export function arenaCycles(time, options) {
  time = Math.max(0, time);
  const start = options.stageSeconds,
    ramp = arenaDuration(options) - start;
  if (time <= start) return time * 0.32;
  const elapsed = time - start,
    u = Math.min(1, elapsed / ramp);
  const integral =
    0.32 * Math.min(elapsed, ramp) +
    (options.peakRate - 0.32) * ramp * (u * u * u - 0.5 * u * u * u * u);
  return (
    start * 0.32 + integral + Math.max(0, elapsed - ramp) * options.peakRate
  );
}
export function arenaPosition(index) {
  const side = Math.ceil(Math.sqrt(index + 1));
  if (index === 0) return [0, 0];
  const inner = (side - 1) * (side - 1),
    slot = index - inner;
  return slot < side - 1 ? [side - 1, slot] : [slot - (side - 1), side - 1];
}

// Invert the shared cycle clock so ripples keep their age through acceleration.
export function arenaTimeForCycles(cycles, options) {
  const start = options.stageSeconds,
    end = arenaDuration(options);
  if (cycles <= start * 0.32) return cycles / 0.32;
  const atEnd = arenaCycles(end, options);
  if (cycles >= atEnd) return end + (cycles - atEnd) / options.peakRate;
  let low = start,
    high = end;
  for (let i = 0; i < 24; i++) {
    const mid = (low + high) / 2;
    if (arenaCycles(mid, options) < cycles) low = mid;
    else high = mid;
  }
  return (low + high) / 2;
}
export function sampleRequestArenas(seconds, options) {
  const time = Math.max(0, seconds) * options.speed,
    rate = arenaRate(time, options),
    cycles = arenaCycles(time, options);
  const stage =
    options.grid === "auto"
      ? Math.min(3, Math.floor(time / options.stageSeconds))
      : Math.sqrt(Number(options.grid)) - 1;
  const side = stage + 1,
    previousSide = options.grid === "auto" && stage > 0 ? side - 1 : side;
  const transition =
    options.grid === "auto" && stage > 0
      ? smooth((time - stage * options.stageSeconds) / 1.8)
      : 1;
  const count = side * side,
    resetAt = 0.9,
    readoutBoost = smooth((rate - 0.32) / (options.peakRate - 0.32)),
    completionWindow = Math.max(
      options.hold,
      Math.min(0.5, (rate * options.speed * 2) / options.fps) * readoutBoost,
    ),
    writeEnd = resetAt - completionWindow,
    readStart = writeEnd + completionWindow * 0.35 * (1 - readoutBoost);
  const arenas = Array.from({ length: 16 }, (_, index) => {
    const offset = options.staggered && index > 0 ? hash(index + 4) : 0;
    const phase = cycles + offset,
      cycle = Math.floor(phase),
      fraction = phase - cycle;
    const target = 0.7 + hash(index * 37 + cycle * 11) * 0.28;
    const fill =
      fraction < writeEnd
        ? (fraction / writeEnd) * target
        : fraction < resetAt
          ? target
          : 0;
    const state =
      fraction < writeEnd
        ? "write"
        : fraction < readStart
          ? "ready"
          : fraction < resetAt
            ? "readout"
            : "reset";
    const readout =
      state !== "readout"
        ? 0
        : readoutBoost >= 0.999
          ? 1
          : Math.min(
              1,
              (fraction - readStart) /
                ((resetAt - readStart) * (1 - readoutBoost)),
            );
    const completed = Math.max(0, Math.floor(phase - resetAt) + 1);
    const ripples = [];
    for (let i = 0; i < Math.min(8, completed); i++) {
      const event = completed - 1 - i + resetAt - offset;
      const age = time - arenaTimeForCycles(event, options);
      if (age >= 0.65) break;
      const progress = Math.max(0, age / 0.65);
      ripples.push({ progress, opacity: (1 - progress) ** 1.1 });
    }
    const visible = index < count;
    const groupSide = Math.ceil(Math.sqrt(index + 1));
    const opacity = !visible
      ? 0
      : options.grid !== "auto" || index === 0
        ? 1
        : smooth(
            (time -
              (groupSide - 1) * options.stageSeconds -
              (index - (groupSide - 1) ** 2) * 0.055) /
              1.0,
          );
    return {
      index,
      cycle,
      position: arenaPosition(index),
      visible,
      opacity,
      fraction,
      progress:
        state === "reset" || state === "readout"
          ? 0
          : Math.min(1, fraction / writeEnd),
      fill,
      target,
      state,
      readout,
      ripples,
      completed,
    };
  });
  return {
    time,
    rate: rate * options.speed,
    cycles,
    side,
    previousSide,
    transition,
    count,
    arenas,
    completed: arenas
      .filter((arena) => arena.visible)
      .reduce((sum, arena) => sum + arena.completed, 0),
    duration: arenaDuration(options) / options.speed,
  };
}

export function createArenaRows(index, width, height, cycle = 0) {
  const seed = index + cycle * 103;
  const left = 22,
    right = width - 22,
    top = 64,
    rows = 8,
    spacing = (height - 86) / 11;
  const result = [];
  const totals = [0, 0, 0];
  for (let row = 0; row < rows; row++) {
    const section = row < 2 ? 0 : row < 4 ? 1 : 2;
    const length = (right - left) * (0.76 + hash(seed * 23 + row * 7) * 0.24),
      words = [];
    let cursor = 0,
      word = 0;
    while (cursor < length) {
      const size = Math.min(
        length - cursor,
        12 + hash(seed * 61 + row * 17 + word * 11) * 31,
      );
      if (size > 2) words.push({ x: left + cursor, width: size });
      cursor += size + 5;
      word++;
    }
    result.push({
      x: left,
      y: top + (row + section * 2) * spacing,
      length,
      words,
      section,
      start: totals[section],
    });
    totals[section] += length;
  }
  for (const row of result) row.sectionTotal = totals[row.section];
  return { rows: result, total: totals[2], totals };
}

export function arenaWordPath(row, amount = row.length) {
  const end = row.x + Math.max(0, Math.min(row.length, amount));
  return row.words
    .filter((word) => word.x < end)
    .map(
      (word) => `M ${word.x} ${row.y} h ${Math.min(word.width, end - word.x)}`,
    )
    .join(" ");
}

export function arenaCallFill(progress) {
  const depths = [0, 13, 5, 19, 9, 16, 7, 14, 0];
  const index = Math.floor(
    Math.max(0, Math.min(1, progress)) * (depths.length - 1),
  );
  return depths[index] / 20;
}

export function arenaRowAmount(row, arena) {
  const fill = row.section === 0 ? arenaCallFill(arena.progress) : arena.fill;
  return Math.max(0, Math.min(row.length, fill * row.sectionTotal - row.start));
}

export function arenaDataWidths(row, progress) {
  return row.words.map((word, index) => {
    const birth = 0.03 + index * 0.055 + (row.start > 0 ? 0.08 : 0);
    const growth = smooth((progress - birth) / 0.28);
    const breathing =
      index % 2 === 0
        ? 1
        : 0.3 + 0.7 * (0.5 + 0.5 * Math.sin((progress - birth) * Math.PI * 5));
    return word.width * growth * breathing;
  });
}

export function arenaDataPath(row, progress) {
  return arenaDataWidths(row, progress)
    .map((width, index) =>
      width > 0.01 ? `M ${row.words[index].x} ${row.y} h ${width}` : "",
    )
    .filter(Boolean)
    .join(" ");
}
