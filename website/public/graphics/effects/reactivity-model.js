export const REACTIVITY_DEFAULTS = Object.freeze({
  seed: 42,
  clusters: 12,
  particles: 19,
  speed: 1,
  slowMotion: 0.18,
  focus: 0.7,
  cameraDistance: 16,
  nearbyRadius: 5.5,
  nearbyWindow: 3.8,
  burst: 1,
  depth: 2.4,
  quality: 1,
  fps: 30,
  appearance: "quantum",
  haze: 0.7,
  particleOpacity: 0.65,
  jitter: 0.45,
  backgroundClusters: 160,
  backgroundOpacity: 0.3,
  backgroundParallax: 0.22,
});

export const REACTIVITY_BACKGROUND = Object.freeze({
  cameraDistance: 125,
  focus: 0,
  speed: 0.45,
  burst: 0.45,
  fps: 24,
  appearance: "distant",
});
export function normalizeReactivity(input = {}, base = REACTIVITY_DEFAULTS) {
  const result = {};
  for (const [key, min, max] of [
    ["seed", 1, 99999],
    ["clusters", 6, 18],
    ["particles", 8, 28],
    ["speed", 0.25, 2],
    ["slowMotion", 0.08, 0.7],
    ["focus", 0, 1],
    ["cameraDistance", 16, 200],
    ["nearbyRadius", 1, 10],
    ["nearbyWindow", 0.5, 6],
    ["burst", 0.3, 2],
    ["depth", 0, 5],
    ["quality", 0.5, 1.5],
    ["fps", 15, 60],
    ["haze", 0, 1],
    ["particleOpacity", 0.1, 1],
    ["jitter", 0, 1],
    ["backgroundClusters", 40, 400],
    ["backgroundOpacity", 0.05, 0.8],
    ["backgroundParallax", 0, 0.5],
  ]) {
    const value = input[key] ?? base[key];
    if (typeof value !== "number" || !Number.isFinite(value))
      throw new TypeError(`${key} must be finite`);
    result[key] = Math.min(max, Math.max(min, value));
  }
  for (const key of [
    "seed",
    "clusters",
    "particles",
    "fps",
    "backgroundClusters",
  ])
    result[key] = Math.round(result[key]);
  result.appearance =
    input.appearance ?? base.appearance ?? REACTIVITY_DEFAULTS.appearance;
  if (!["solid", "quantum", "distant"].includes(result.appearance))
    throw new TypeError("Unknown particle appearance");
  return result;
}
export function createReactivityLayout(options) {
  let seed = options.seed >>> 0;
  const random = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
  const clusters = [];
  const rotation = random() * Math.PI * 2;
  for (let i = 0; i < options.clusters; i++) {
    const angle = rotation + i * 2.3999632297 + (random() - 0.5) * 0.2;
    const radius = Math.sqrt((i + 0.6) / options.clusters);
    clusters.push({
      position: [
        Math.cos(angle) * radius * 8,
        Math.sin(angle) * radius * 3.9,
        (random() - 0.5) * 2,
      ],
      rotation: random() * Math.PI * 2,
      particles: Array.from({ length: options.particles }, (_, j) => {
        const y = 1 - (j / Math.max(1, options.particles - 1)) * 2;
        const angle = j * 2.3999632297;
        const radius = Math.sqrt(1 - y * y);
        const direction = [
          Math.cos(angle) * radius,
          y,
          Math.sin(angle) * radius,
        ];
        return {
          local: direction.map((v) => v * (j % 4 === 0 ? 0.23 : 0.47)),
          direction,
          color: Math.floor(random() * 4),
        };
      }),
    });
  }
  const order = Array.from({ length: options.clusters }, (_, i) => i);
  for (let i = order.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [order[i], order[j]] = [order[j], order[i]];
  }
  return { clusters, order };
}
export function createReactivitySequence(options, order) {
  const fast = 1.2,
    slow = 0.35;
  const survivorCount = order.length >= 10 ? 3 : 2;
  const targetCount = order.length - survivorCount;
  const events = [{ index: order[0], impactAt: 0, primary: true }],
    shots = [];
  let next = 1;
  for (let i = 0; i < events.length; i++) {
    const event = events[i];
    for (let branch = 0; branch < 2; branch++) {
      const target = next < targetCount ? order[next++] : null;
      const launchAt = event.impactAt + 0.15;
      const duration =
        target === null
          ? 1.6
          : fast + slow * (1 + branch * 0.3 + (i % 3) * 0.08);
      const shot = {
        source: event.index,
        target,
        launchAt,
        impactAt: launchAt + duration,
        branch,
        primary: event.primary && branch === 0,
        fast,
      };
      shots.push(shot);
      if (target !== null)
        events.push({
          index: target,
          impactAt: shot.impactAt,
          primary: shot.primary,
        });
    }
  }
  const fieldDuration =
    Math.max(...events.map((event) => event.impactAt)) + 1.1;
  return {
    events,
    shots,
    fieldDuration,
    sectorDuration: fieldDuration + 4,
    period: fast + slow + 0.15,
  };
}

function flightProgress(age, shot) {
  return Math.max(0, Math.min(1, age / (shot.impactAt - shot.launchAt)));
}

export function createReactivityTimeMap(options, order) {
  const sequence = createReactivitySequence(options, order);
  const impacts = [
    ...new Set(sequence.events.map((event) => event.impactAt)),
  ].sort((a, b) => a - b);
  const windows = [];
  let previousImpact = 0;
  for (const impact of impacts) {
    // A short full-speed beat after impact prevents overlapping cues from trapping the scene in slow motion.
    const start = Math.max(0, impact - 0.35, previousImpact + 0.12);
    if (impact - start > 0.000001) windows.push({ start, end: impact });
    previousImpact = impact;
  }
  const extra = windows.reduce(
    (sum, window) =>
      sum + (window.end - window.start) * (1 / options.slowMotion - 1),
    0,
  );
  return {
    sequence,
    windows,
    duration: sequence.sectorDuration + extra,
    rate: options.slowMotion,
  };
}

function sceneToPlaybackLocal(sceneTime, map) {
  return (
    sceneTime +
    map.windows.reduce(
      (sum, window) =>
        sum +
        Math.max(0, Math.min(sceneTime, window.end) - window.start) *
          (1 / map.rate - 1),
      0,
    )
  );
}

export function reactivityPlaybackTime(sceneTime, options, order) {
  const map = createReactivityTimeMap(options, order);
  const sector = Math.floor(
    Math.max(0, sceneTime) / map.sequence.sectorDuration,
  );
  const local = Math.max(0, sceneTime) % map.sequence.sectorDuration;
  return (
    (sector * map.duration + sceneToPlaybackLocal(local, map)) / options.speed
  );
}

export function sampleReactivityClock(seconds, options, order) {
  const map = createReactivityTimeMap(options, order);
  const playback = Math.max(0, seconds) * options.speed;
  const sector = Math.floor(playback / map.duration);
  let remaining = playback % map.duration,
    scene = 0,
    rate = 1;
  for (const window of map.windows) {
    const normal = window.start - scene;
    if (remaining < normal - 1e-9) break;
    remaining -= normal;
    scene = window.start;
    const length = (window.end - window.start) / map.rate;
    if (remaining < length - 1e-9) {
      rate = map.rate;
      break;
    }
    remaining -= length;
    scene = window.end;
  }
  scene += Math.max(0, remaining) * rate;
  return {
    sceneTime: sector * map.sequence.sectorDuration + scene,
    rate,
    sector,
    playbackSectorDuration: map.duration / options.speed,
    playbackFieldDuration:
      sceneToPlaybackLocal(map.sequence.fieldDuration, map) / options.speed,
  };
}

const cameraEase = (value) => {
  const t = Math.max(0, Math.min(1, value));
  return t * t * (3 - 2 * t);
};

export const REACTIVITY_MAX_CLOSE_PAN_SPEED = 2;
const reactionHoldSeconds = 0.25;
const minimumPanSeconds = 0.35;

export function createReactivityCameraTrack(options, layout, aspect = 1) {
  const sequence = createReactivitySequence(options, layout.order);
  const events = [...sequence.events].sort((a, b) => a.impactAt - b.impactAt);
  const first = events.find((event) => event.impactAt > 0);
  const track = [{ ...first, nearby: false }];
  const hold = reactionHoldSeconds * options.speed;
  const xScale = Math.min(1, aspect / 1.7);
  while (true) {
    const previous = track.at(-1);
    const future = events.filter(
      (event) =>
        event.impactAt - previous.impactAt >=
        hold + minimumPanSeconds * options.speed,
    );
    if (!future.length) break;
    const origin = layout.clusters[previous.index].position;
    const nearby = future.find((event) => {
      const point = layout.clusters[event.index].position;
      const spread = Math.sqrt(options.cameraDistance / 16);
      const dx = (point[0] - origin[0]) * xScale * spread;
      const dy = (point[1] - origin[1]) * spread;
      const dz = (point[2] - origin[2]) * options.depth * 0.35;
      // Smoothstep peaks at 1.5 times the average travel speed.
      const distance = Math.hypot(dx, dy) * options.focus * 0.65;
      const panDuration =
        options.speed *
        Math.max(
          minimumPanSeconds,
          (1.5 * distance) / REACTIVITY_MAX_CLOSE_PAN_SPEED,
        );
      return (
        event.impactAt - previous.impactAt <= options.nearbyWindow &&
        event.impactAt - previous.impactAt >= hold + panDuration &&
        Math.hypot(dx, dy, dz) <= options.nearbyRadius
      );
    });
    track.push({ ...(nearby || future[0]), nearby: !!nearby });
  }
  return track;
}

// Sample a deterministic camera path; nearby collisions retain the close framing.
export function sampleReactivityCamera(localTime, options, layout, aspect = 1) {
  const track = createReactivityCameraTrack(options, layout, aspect);
  const next = track.find((event) => event.impactAt > localTime);
  const previous = [...track]
    .reverse()
    .find((event) => event.impactAt <= localTime);
  const slow = 0.35;
  if (!previous) {
    const first = track[0];
    return {
      from: first.index,
      to: first.index,
      blend: 1,
      focus: cameraEase((localTime - (first.impactAt - slow)) / slow),
      mode: "approach",
      impactTarget: layout.order[0],
      impactAge: localTime,
    };
  }
  const impact = {
    impactTarget: previous.index,
    impactAge: localTime - previous.impactAt,
  };
  if (!next)
    return {
      from: previous.index,
      to: previous.index,
      blend: 0,
      focus: 1 - cameraEase((localTime - previous.impactAt - 0.25) / 1.1),
      mode: "pullback",
      ...impact,
    };
  if (next.nearby) {
    const start = previous.impactAt + reactionHoldSeconds * options.speed;
    return {
      from: previous.index,
      to: next.index,
      blend: cameraEase((localTime - start) / (next.impactAt - start)),
      focus: 1,
      mode: "nearby-pan",
      ...impact,
    };
  }
  const retreat = Math.min(0.8, (next.impactAt - previous.impactAt) * 0.45);
  const hold = Math.min(0.1, retreat * 0.25);
  const outgoing =
    1 - cameraEase((localTime - previous.impactAt - hold) / (retreat - hold));
  const start = Math.max(previous.impactAt + retreat, next.impactAt - slow);
  const incoming = cameraEase(
    (localTime - start) / Math.max(0.0001, next.impactAt - start),
  );
  return {
    from: previous.index,
    to: next.index,
    blend: incoming / Math.max(0.0001, outgoing + incoming),
    focus: Math.max(outgoing, incoming),
    mode: incoming > outgoing ? "approach" : "pullback",
    ...impact,
  };
}

export function sampleReactivity(seconds, options, order) {
  const clock = sampleReactivityClock(seconds, options, order);
  const time = clock.sceneTime;
  // Timing depends on tree position, not cluster IDs: successive seeded fields share a duration.
  const sequence = createReactivitySequence(options, order);
  const sector = Math.floor(time / sequence.sectorDuration),
    local = time % sequence.sectorDuration;
  const primary = sequence.shots.filter(
    (shot) => shot.primary && shot.target !== null,
  );
  const current =
    primary.find((shot) => shot.impactAt > local) || primary.at(-1);
  const age = local - current.launchAt;
  const waiting = age < 0;
  const sourceEvent = sequence.events.find(
    (event) => event.index === current.source,
  );
  const phase =
    local >= sequence.fieldDuration
      ? "travel"
      : waiting || local >= current.impactAt
        ? "impact"
        : age < current.fast
          ? "flight"
          : "approach";
  const target = waiting ? current.source : current.target;
  const focus =
    waiting && current.source === order[0]
      ? 0
      : phase === "flight"
        ? current.source === order[0]
          ? 0
          : 1 - age / current.fast
        : phase === "approach"
          ? (age - current.fast) /
            (current.impactAt - current.launchAt - current.fast)
          : 1;
  return {
    time,
    timeScale: clock.rate,
    playbackSectorDuration: clock.playbackSectorDuration,
    playbackFieldDuration: clock.playbackFieldDuration,
    sector,
    phase,
    focus,
    source: current.source,
    target,
    progress: waiting ? 0 : flightProgress(age, current),
    impactAge: local - (waiting ? sourceEvent.impactAt : current.impactAt),
    bursts: sequence.events
      .filter((event) => event.impactAt <= local)
      .map((event) => ({ index: event.index, age: local - event.impactAt })),
    shots: sequence.shots
      .filter((shot) => local >= shot.launchAt && local < shot.impactAt)
      .map((shot) => ({
        ...shot,
        progress: flightProgress(local - shot.launchAt, shot),
      })),
    pan: Math.max(0, Math.min(1, (local - sequence.fieldDuration) / 4)),
    fieldDuration: sequence.fieldDuration,
    sectorDuration: sequence.sectorDuration,
    period: sequence.period,
  };
}
