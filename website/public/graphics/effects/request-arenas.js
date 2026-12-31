import {
  normalizeArenaOptions,
  sampleRequestArenas,
  createArenaRows,
  ARENA_PALETTES,
  arenaWordPath,
  arenaRowAmount,
  arenaCallFill,
  arenaDataPath,
} from "./request-arenas-model.js";
let instanceId = 0;
const NS = "http://www.w3.org/2000/svg";

export function createRequestArenas(host, initial = {}) {
  let options = normalizeArenaOptions(initial);
  const doc = host.ownerDocument,
    win = doc.defaultView,
    prefix = `arenas-${++instanceId}`;
  const node = (name, attrs = {}, text) => {
    const element = doc.createElementNS(NS, name);
    for (const [key, value] of Object.entries(attrs))
      element.setAttribute(key, String(value));
    if (text !== undefined) element.textContent = text;
    return element;
  };
  const svg = node("svg", {
    xmlns: NS,
    role: "img",
    "aria-label":
      "Request-owned arenas fill, emit results, and reset their allocation cursors",
    preserveAspectRatio: "xMidYMid meet",
  });
  svg.style.cssText = "display:block;width:100%;height:100%;overflow:hidden";
  const defs = node("defs"),
    scene = node("g"),
    rippleLayer = node("g", { "data-ripple-layer": "" }),
    cardLayer = node("g", { "data-card-layer": "" });
  scene.append(rippleLayer, cardLayer);
  svg.append(
    defs,
    node("rect", { width: "100%", height: "100%", fill: "#080d10" }),
    scene,
  );
  host.append(svg);
  const cards = [];
  let width = 1,
    height = 1,
    cardWidth = 260,
    cardHeight = 248,
    time = 0,
    frame = 0,
    last = 0,
    lastDraw = 0,
    frames = 0,
    visible = true,
    destroyed = false,
    state,
    cpuMs = 0;
  const motion = win.matchMedia("(prefers-reduced-motion: reduce)");
  let paused = motion.matches;
  if (paused) time = 0.9;
  const set = (element, key, value) => element.setAttribute(key, String(value));
  function build() {
    defs.replaceChildren();
    rippleLayer.replaceChildren();
    cardLayer.replaceChildren();
    cards.length = 0;
    cardWidth = width < 600 ? 184 : 260;
    cardHeight = width < 600 ? 258 : 248;
    for (let i = 0; i < 16; i++) {
      const group = node("g", { "data-arena": i }),
        clip = node("clipPath", {
          id: `${prefix}-words-${i}`,
          clipPathUnits: "userSpaceOnUse",
        });
      const geometry = createArenaRows(i, cardWidth, cardHeight);
      // Reuse a bounded pool of word masks when a request starts a new cycle.
      const wordMasks =
        options.drawing === "clipping"
          ? geometry.rows.map((row) =>
              row.section !== 2
                ? []
                : Array.from({ length: 24 }, () => {
                    const mask = node("rect", { height: 5, rx: 1, width: 0 });
                    clip.append(mask);
                    return mask;
                  }),
            )
          : [];
      if (options.drawing === "clipping") defs.append(clip);
      group.append(
        node("rect", {
          width: cardWidth,
          height: cardHeight,
          rx: 5,
          fill: "#101a1c",
          stroke: "#2b4140",
          "stroke-width": 1,
        }),
      );
      group.append(
        node("path", {
          d: `M 16 40 H ${cardWidth - 16}`,
          stroke: "#263a39",
          "stroke-width": 1,
        }),
      );
      group.append(
        node(
          "text",
          {
            x: 18,
            y: 25,
            fill: "#9bb8af",
            "font-family": "ui-monospace, monospace",
            "font-size": 10,
          },
          `ARENA ${String(i + 1).padStart(2, "0")}`,
        ),
      );
      const status = node(
        "text",
        {
          x: cardWidth - 17,
          y: 25,
          fill: "#688b82",
          "text-anchor": "end",
          "font-family": "ui-monospace, monospace",
          "font-size": 9,
        },
        "build",
      );
      group.append(status);
      const bytes = node("g", {
          "data-writing": "",
        }),
        paths = [];
      for (const row of geometry.rows) {
        const path = node("path", {
          d: "",
          "data-section": row.section,
          ...(options.drawing === "clipping" && row.section === 2
            ? { "clip-path": `url(#${prefix}-words-${i})` }
            : {}),
          fill: "none",
          stroke: "#eda66c",
          "stroke-width": 4,
          "stroke-linecap": "butt",
        });
        paths.push(path);
        bytes.append(path);
      }
      group.append(bytes);
      const readout = node("g", { "data-readout": "" }),
        readoutPaths = [];
      for (const row of geometry.rows.filter((row) => row.section === 2)) {
        const path = node("path", {
          d: "",
          fill: "none",
          "stroke-width": 4,
          "stroke-linecap": "butt",
        });
        readout.append(path);
        readoutPaths.push(path);
      }
      group.append(readout);
      const cursor = node("path", {
        d: "M 0 -5 V 5",
        stroke: "#f6dfab",
        "stroke-width": 1.5,
      });
      group.append(cursor);
      const callCursor = node("path", { d: "M 0 -5 V 5", "stroke-width": 1.5 });
      group.append(callCursor);
      group.append(
        node("path", {
          d: `M 15 ${geometry.rows[0].y - 4} v 8`,
          stroke: "#6b9387",
          "stroke-width": 1,
        }),
      );
      // All rings live beneath every opaque card, never over a neighboring card.
      const ripples = node("g", { "data-ripples": i });
      const rings = Array.from({ length: 8 }, () => {
        const ring = node("circle", {
          cx: cardWidth / 2,
          cy: cardHeight / 2,
          r: 0,
          fill: "none",
          "stroke-width": 1.6,
          opacity: 0,
        });
        ripples.append(ring);
        return ring;
      });
      rippleLayer.append(ripples);
      cardLayer.append(group);
      cards.push({
        group,
        geometry,
        paths,
        wordMasks,
        cycle: -1,
        cursor,
        callCursor,
        status,
        readout,
        readoutPaths,
        ripples,
        rings,
      });
    }
  }
  function scaleFor(side) {
    return Math.min(
      (width - (width < 600 ? 38 : 150)) / (side * cardWidth + (side - 1) * 24),
      (height - 90) / (side * cardHeight + (side - 1) * 24),
      2.35,
    );
  }
  function draw() {
    if (destroyed) return;
    const started = win.performance.now();
    state = sampleRequestArenas(time, options);
    const palette = ARENA_PALETTES[options.palette];
    const side =
      state.previousSide + (state.side - state.previousSide) * state.transition;
    const scale =
      scaleFor(state.previousSide) +
      (scaleFor(state.side) - scaleFor(state.previousSide)) * state.transition;
    const worldWidth = side * cardWidth + (side - 1) * 24,
      worldHeight = side * cardHeight + (side - 1) * 24;
    set(
      scene,
      "transform",
      `translate(${width / 2} ${height / 2}) scale(${Math.max(0.05, scale)}) translate(${-worldWidth / 2} ${-worldHeight / 2})`,
    );
    for (const arena of state.arenas) {
      const card = cards[arena.index];
      set(card.group, "display", arena.visible ? "inline" : "none");
      set(card.ripples, "display", arena.visible ? "inline" : "none");
      if (!arena.visible) continue;
      if (card.cycle !== arena.cycle) {
        card.cycle = arena.cycle;
        card.geometry = createArenaRows(
          arena.index,
          cardWidth,
          cardHeight,
          arena.cycle,
        );
        for (const [i, row] of card.geometry.rows.entries()) {
          row.fullPath = arenaWordPath(row);
          if (options.drawing !== "clipping" || row.section !== 2) continue;
          set(card.paths[i], "d", `M ${row.x} ${row.y} h ${row.length}`);
          set(card.paths[i], "stroke-dasharray", `${row.length} ${row.length}`);
          for (const [j, mask] of card.wordMasks[i].entries()) {
            const word = row.words[j];
            set(mask, "x", word?.x ?? 0);
            set(mask, "y", row.y - 2.5);
            set(mask, "width", word?.width ?? 0);
          }
        }
      }
      set(
        card.group,
        "transform",
        `translate(${arena.position[0] * (cardWidth + 24)} ${arena.position[1] * (cardHeight + 24)})`,
      );
      set(card.group, "opacity", arena.opacity);
      set(card.ripples, "transform", card.group.getAttribute("transform"));
      set(card.ripples, "opacity", arena.opacity);
      for (const [i, row] of card.geometry.rows.entries()) {
        const amount = arenaRowAmount(row, arena);
        let shown = amount > 0.01;
        if (row.section === 1) {
          const d = arenaDataPath(row, arena.progress);
          shown = d.length > 0;
          if (card.paths[i].getAttribute("d") !== d) set(card.paths[i], "d", d);
        } else if (row.section === 0) {
          set(card.paths[i], "d", `M ${row.x} ${row.y} h ${amount}`);
        } else if (options.drawing === "clipping") {
          set(card.paths[i], "stroke-dashoffset", row.length - amount);
        } else {
          const d =
            amount >= row.length ? row.fullPath : arenaWordPath(row, amount);
          if (card.paths[i].getAttribute("d") !== d) set(card.paths[i], "d", d);
        }
        set(card.paths[i], "visibility", shown ? "visible" : "hidden");
        set(card.paths[i], "stroke", palette.ink[row.section]);
      }
      set(
        card.readout,
        "visibility",
        arena.state === "readout" ? "visible" : "hidden",
      );
      for (const [i, row] of card.geometry.rows
        .filter((row) => row.section === 2)
        .entries()) {
        const amount = Math.max(
          0,
          Math.min(
            row.length,
            arena.target * arena.readout * row.sectionTotal - row.start,
          ),
        );
        set(card.readoutPaths[i], "d", arenaWordPath(row, amount));
        set(card.readoutPaths[i], "stroke", palette.readout);
      }
      for (const [section, cursor] of [
        [0, card.callCursor],
        [2, card.cursor],
      ]) {
        const rows = card.geometry.rows.filter(
          (row) => row.section === section,
        );
        const fill =
          section === 0
            ? arenaCallFill(arena.progress)
            : arena.state === "readout"
              ? arena.target * arena.readout
              : arena.fill;
        const used = fill * rows[0].sectionTotal;
        const row =
          rows.find((row) => used <= row.start + row.length) || rows.at(-1);
        set(
          cursor,
          "transform",
          `translate(${row.x + Math.max(0, Math.min(row.length, used - row.start))} ${row.y})`,
        );
        set(
          cursor,
          "stroke",
          arena.state === "readout" ? palette.readout : palette.ink[section],
        );
        set(
          cursor,
          "visibility",
          arena.state === "reset" ||
            (section === 0 && arena.state === "readout")
            ? "hidden"
            : "visible",
        );
      }
      card.status.textContent =
        arena.state === "readout" || arena.state === "reset"
          ? "flush"
          : "build";
      for (const [i, ring] of card.rings.entries()) {
        const ripple = arena.ripples[i];
        set(
          ring,
          "opacity",
          ripple ? ripple.opacity * options.burst * 0.65 : 0,
        );
        if (!ripple) continue;
        const start = Math.min(cardWidth, cardHeight) * 0.42;
        const end = Math.hypot(cardWidth, cardHeight) / 2 + 26;
        set(ring, "r", start + (end - start) * Math.sqrt(ripple.progress));
        set(ring, "stroke", palette.result);
      }
    }
    frames++;
    cpuMs = cpuMs * 0.9 + (win.performance.now() - started) * 0.1;
  }
  function resize() {
    const rect = host.getBoundingClientRect();
    width = Math.max(1, rect.width);
    height = Math.max(1, rect.height);
    set(svg, "viewBox", `0 0 ${width} ${height}`);
    build();
    draw();
  }
  function schedule() {
    if (frame) win.cancelAnimationFrame(frame);
    frame = 0;
    last = 0;
    if (!destroyed && !paused && visible && !doc.hidden)
      frame = win.requestAnimationFrame(tick);
  }
  function tick(now) {
    frame = 0;
    if (destroyed || paused || !visible || doc.hidden) return;
    if (last) time += Math.min(0.1, (now - last) / 1000);
    last = now;
    if (now - lastDraw >= 1000 / options.fps) {
      draw();
      lastDraw = now;
    }
    frame = win.requestAnimationFrame(tick);
  }
  const resizeObserver = new win.ResizeObserver(resize),
    intersection = new win.IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      schedule();
    }),
    reduce = () => {
      if (motion.matches) paused = true;
      schedule();
    };
  resizeObserver.observe(host);
  intersection.observe(host);
  doc.addEventListener("visibilitychange", schedule);
  motion.addEventListener("change", reduce);
  resize();
  schedule();
  return {
    svg,
    setOptions(patch) {
      const previousDrawing = options.drawing;
      options = normalizeArenaOptions(patch, options);
      if (options.drawing !== previousDrawing) build();
      draw();
    },
    pause() {
      paused = true;
      schedule();
    },
    resume() {
      paused = false;
      schedule();
    },
    renderAt(seconds) {
      if (typeof seconds !== "number" || !Number.isFinite(seconds))
        throw new TypeError("Playback time must be finite");
      time = Math.max(0, seconds);
      draw();
    },
    snapshot: () => ({
      ...state,
      time,
      sceneTime: state?.time,
      paused,
      frames,
      width,
      height,
      cpuMs,
      options: { ...options },
    }),
    destroy() {
      destroyed = true;
      if (frame) win.cancelAnimationFrame(frame);
      resizeObserver.disconnect();
      intersection.disconnect();
      doc.removeEventListener("visibilitychange", schedule);
      motion.removeEventListener("change", reduce);
      svg.remove();
    },
  };
}
