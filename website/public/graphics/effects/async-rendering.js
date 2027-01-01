// Private Graphics Experiments study. Preserve separate first-party ownership.
import {
  COMPONENTS,
  REVEAL_GROUP,
  normalizeAsyncRendering,
  sampleAsyncRendering,
  smooth,
  componentBar,
  outputEase,
} from "./async-rendering-model.js";
const NS = "http://www.w3.org/2000/svg";
const C = {
  ready: "#93d7bf",
  wait: "#dfa878",
  patch: "#8dbed9",
  muted: "#415750",
  line: "#2b4140",
};
export function mount(host, initial = {}) {
  let options = normalizeAsyncRendering(initial);
  const doc = host.ownerDocument,
    win = doc.defaultView;
  const node = (tag, attrs = {}, text) => {
    const n = doc.createElementNS(NS, tag);
    for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, String(v));
    if (text !== undefined) n.textContent = text;
    return n;
  };
  const svg = node("svg", {
    xmlns: NS,
    role: "img",
    "aria-label":
      "Concurrent component requests, ordered serialization, stable late patches and browser reveal policies",
    preserveAspectRatio: "xMidYMid meet",
  });
  svg.style.cssText = "display:block;width:100%;height:100%";
  host.append(svg);
  const set = (n, k, v) => n.setAttribute(k, String(v));
  let layout,
    treeRows = [],
    streamRows = [],
    browserRows = [],
    flights = [],
    io = [],
    cursorNode,
    world,
    state;
  let time = 0,
    frame = 0,
    last = 0,
    lastDraw = 0,
    frames = 0,
    width = 1,
    height = 1,
    mobile = null,
    visible = true,
    destroyed = false;
  const motion = win.matchMedia("(prefers-reduced-motion: reduce)");
  let paused = motion.matches;
  if (paused) time = 7.4;
  function framePanel(frame, title) {
    const g = node("g");
    g.append(
      node("rect", {
        x: frame.x,
        y: frame.y,
        width: frame.w,
        height: frame.h,
        rx: 5,
        fill: "#101a1c",
        stroke: C.line,
      }),
    );
    g.append(
      node(
        "text",
        {
          x: frame.x + 18,
          y: frame.y + 24,
          fill: "#a7bbb3",
          "font-family": "ui-monospace,monospace",
          "font-size": mobile ? 18 : 12,
        },
        title,
      ),
    );
    g.append(
      node("path", {
        d: `M${frame.x + 14} ${frame.y + 36}H${frame.x + frame.w - 14}`,
        stroke: C.line,
      }),
    );
    world.append(g);
  }
  function coords(panel, row) {
    const gap = (panel.h - 110) / (COMPONENTS.length - 1);
    const x = panel.x + 20 + row.depth * 15;
    return {
      x,
      y: panel.y + 66 + row.id * gap,
      w: (panel.w - 40 - row.depth * 15) * row.length,
      gap,
    };
  }
  const segmentPath = (segments) =>
    segments.map((segment) => `M${segment.x} 0h${segment.width}`).join(" ");
  function build() {
    svg.replaceChildren();
    treeRows = [];
    streamRows = [];
    browserRows = [];
    flights = [];
    io = [];
    layout = mobile
      ? {
          w: 600,
          h: 1060,
          browser: { x: 24, y: 26, w: 552, h: 330 },
          stream: { x: 24, y: 386, w: 248, h: 620 },
          tree: { x: 300, y: 386, w: 230, h: 620 },
          port: 568,
        }
      : {
          w: 1160,
          h: 590,
          browser: { x: 24, y: 48, w: 300, h: 486 },
          stream: { x: 368, y: 48, w: 280, h: 486 },
          tree: { x: 692, y: 48, w: 342, h: 486 },
          port: 1110,
        };
    set(svg, "viewBox", `0 0 ${layout.w} ${layout.h}`);
    svg.style.height = mobile ? "auto" : "100%";
    world = node("g");
    svg.append(world);
    framePanel(layout.browser, "Browser");
    framePanel(layout.stream, "Network");
    framePanel(layout.tree, "Components");
    world.append(
      node(
        "text",
        {
          x: layout.port,
          y: layout.tree.y + 24,
          fill: "#8a9e96",
          "font-family": "ui-monospace,monospace",
          "font-size": mobile ? 16 : 11,
          "text-anchor": "middle",
        },
        "I/O",
      ),
    );
    for (const row of COMPONENTS) {
      const a = coords(layout.tree, row),
        b = coords(layout.stream, row),
        bar = componentBar(a.w, row.returns.length);
      const group = node("g", {
        transform: `translate(${a.x} ${a.y})`,
        "data-component": row.id,
        "data-depth": row.depth,
        "data-parent-component": row.parent,
        "data-component-role": row.kind ?? "component",
      });
      const path = node("path", {
        d: segmentPath(bar.segments),
        "data-component-bar": "",
        stroke: C.wait,
        "stroke-width": 12,
        "stroke-linecap": "butt",
        fill: "none",
        opacity: 0.4,
      });
      group.append(path);
      const holes = bar.gaps.map((word, index) => {
        const hole = node("rect", {
          x: word.x,
          y: -6,
          width: word.width,
          height: 12,
          rx: 1,
          fill: "#101a1c",
          stroke: "#677d70",
          "stroke-width": 1,
          "stroke-dasharray": "2 3",
          "data-async-gap": index,
        });
        group.append(hole);
        return { node: hole, word, index };
      });
      world.append(group);
      treeRows.push({ group, path, holes, a });
      if (row.depth)
        world.append(
          node("path", {
            d: `M${a.x - 9} ${a.y - Math.min(14, a.gap * 0.7)}v${Math.min(14, a.gap * 0.7)}h5`,
            stroke: "#31443d",
            "stroke-width": 1,
            fill: "none",
          }),
        );
      const out = node("g", {
        transform: `translate(${b.x} ${b.y})`,
        "data-stream-row": row.id,
      });
      const outline = node("rect", {
        x: 0,
        y: -7,
        width: b.w,
        height: 14,
        rx: 2,
        fill: "none",
        stroke: C.wait,
        "stroke-width": 1.4,
      });
      const ink = node("path", {
        d: `M0 0h${b.w}`,
        stroke: C.ready,
        "stroke-width": 12,
        fill: "none",
      });
      out.append(outline, ink);
      world.append(out);
      streamRows.push({ group: out, outline, ink, b });
      for (const patch of [false, true]) {
        const flying = node("g", { "data-copy": row.id });
        const full = node("path", {
          d: `M0 0h${a.w}`,
          stroke: patch ? C.patch : C.ready,
          "stroke-width": 12,
          fill: "none",
        });
        const hollow = node("rect", {
          x: 0,
          y: -7,
          width: a.w,
          height: 14,
          rx: 2,
          fill: "#101a1c",
          stroke: C.wait,
          "stroke-width": 1.4,
        });
        flying.append(full, hollow);
        world.append(flying);
        flights.push({ group: flying, full, hollow, id: row.id, patch, a, b });
      }
      row.returns.forEach((_, index) => {
        const g = node("g", { "data-request": `${row.id}-${index}` }),
          dot = node("circle", { r: 3.5, fill: C.wait }),
          data = node("rect", {
            x: -9,
            y: -6,
            width: 18,
            height: 12,
            rx: 1,
            fill: C.ready,
          });
        g.append(dot, data);
        world.append(g);
        io.push({ group: g, dot, data, id: row.id, index });
      });
    }
    cursorNode = node("path", {
      stroke: "#d6e9da",
      "stroke-width": 1.2,
      fill: "none",
      "data-serializer": "",
    });
    world.append(cursorNode);
    buildBrowser();
  }
  function buildBrowser() {
    const p = layout.browser,
      x = p.x + 20,
      y = p.y + 48,
      w = p.w - 40,
      h = p.h - 68;
    const rect = (g, xx, yy, ww, hh, fill, extra = {}) => {
      const n = node("rect", {
        x: xx,
        y: yy,
        width: ww,
        height: hh,
        rx: Math.min(2, hh / 3),
        fill,
        ...extra,
      });
      g.append(n);
      return n;
    };
    for (const row of COMPONENTS) {
      const g = node("g", {
          "data-browser-row": row.id,
          "data-component-role": row.kind ?? "component",
        }),
        placeholder = node("g");
      let cy = y;
      if (row.id === 0) {
        cy = y + h * 0.03;
        rect(g, x, cy, w * 0.24, 9, C.wait);
        rect(g, x + w * 0.66, cy, w * 0.34, 5, "#668177");
      } else if (row.id === 1) {
        cy = y + h * 0.12;
        rect(g, x, cy, w * 0.64, 9, "#d0ded3");
        rect(g, x, cy + 16, w * 0.4, 4, "#536e63");
      } else if (row.id === 2) {
        cy = y + h * 0.21;
        rect(g, x, cy, w, 1, "#314a41");
      } else if (REVEAL_GROUP.includes(row.id)) {
        const tw = (w - 16) / 3,
          tx = x + (row.id - 3) * (tw + 8);
        cy = y + h * 0.27;
        rect(placeholder, tx, cy, tw, h * 0.18, "none", {
          stroke: "#51685e",
          "stroke-dasharray": "3 4",
        });
        rect(g, tx, cy, tw, h * 0.18, "#192b27", { stroke: "#395749" });
        const cardHeight = h * 0.18;
        rect(g, tx + 9, cy + cardHeight * 0.18, tw - 18, 4, "#647d70");
        rect(
          g,
          tx + 9,
          cy + cardHeight * 0.4,
          (tw - 18) * 0.7,
          cardHeight * 0.24,
          C.ready,
        );
        rect(g, tx + 9, cy + cardHeight * 0.8, tw - 18, 3, "#537d68");
      } else if (row.id === 6) {
        cy = y + h * 0.5;
        rect(g, x, cy, w * 0.43, 7, "#becfc2");
      } else if (row.id === 7) {
        cy = y + h * 0.55;
        for (let i = 0; i < 3; i++)
          rect(g, x + i * w * 0.22, cy, w * 0.17, 5, "#6f8a7c");
      } else if (row.id === 8) {
        cy = y + h * 0.6;
        rect(placeholder, x, cy, w, h * 0.13, "none", {
          stroke: "#51685e",
          "stroke-dasharray": "3 4",
        });
        rect(g, x, cy, w, h * 0.13, "#142620", { stroke: "#314a41" });
        for (let i = 0; i < 12; i++) {
          const bh = h * (0.018 + ((i * 7) % 11) / 150);
          rect(
            g,
            x + 8 + (i * (w - 16)) / 12,
            cy + h * 0.112 - bh,
            (w - 24) / 12 - 3,
            bh,
            i % 3 ? C.ready : C.patch,
          );
        }
      } else if (row.kind === "list") {
        cy = y + h * 0.77;
        rect(g, x, cy, w, h * 0.185, "none", { stroke: "#314a41" });
      } else if (row.kind === "list-item") {
        cy = y + h * (0.79 + (row.id - 10) * 0.018);
        rect(placeholder, x + 6, cy, w - 12, 3, "none", {
          stroke: "#51685e",
          "stroke-dasharray": "3 4",
        });
        rect(
          g,
          x + 6,
          cy,
          w * 0.3,
          3,
          row.returns.length ? C.patch : "#789b88",
        );
        rect(g, x + w * 0.4, cy, w * 0.22, 3, "#4e6e5e");
        rect(g, x + w * 0.75, cy, w * 0.18, 3, "#668573");
      } else {
        cy = y + h * 0.98;
        rect(g, x, cy, w, 1, "#3c574a");
      }
      const parent = browserRows[row.parent]?.group ?? world;
      parent.append(placeholder, g);
      browserRows.push({ group: g, placeholder });
    }
  }
  function draw() {
    if (destroyed) return;
    state = sampleAsyncRendering(time, options);
    set(world, "opacity", state.fade);
    state.rows.forEach((row, i) => {
      const tr = treeRows[i],
        sr = streamRows[i],
        br = browserRows[i];
      set(tr.path, "stroke", row.ready ? C.ready : C.wait);
      set(tr.path, "opacity", row.ready ? 0.9 : 0.38);
      tr.holes.forEach(({ node: hole, index }) => {
        const ready = state.phase >= row.returns[index];
        set(hole, "fill", ready ? C.ready : "#101a1c");
        set(hole, "stroke-dasharray", ready ? "none" : "2 3");
      });
      // Hand off the copy at full opacity in the same frame it stops flying.
      set(sr.group, "opacity", row.initialReceived ? 1 : 0);
      set(sr.outline, "opacity", row.received ? 0 : 1);
      set(sr.ink, "opacity", row.received ? 1 : 0);
      set(sr.ink, "stroke", row.deferred ? C.patch : C.ready);
      set(
        br.placeholder,
        "opacity",
        row.initialReceived && !row.visible ? 0.6 : 0,
      );
      set(br.group, "opacity", smooth((state.phase - row.revealAt) / 0.28));
    });
    for (const copy of flights) {
      const item = state.transfers.find(
        (t) => t.id === copy.id && (t.kind === "patch") === copy.patch,
      );
      set(copy.group, "display", item ? "inline" : "none");
      if (!item) continue;
      const p = outputEase(item.progress),
        x = copy.a.x + (copy.b.x - copy.a.x) * p,
        y = copy.a.y;
      set(
        copy.group,
        "transform",
        `translate(${x} ${y}) scale(${1 + (copy.b.w / copy.a.w - 1) * p} 1)`,
      );
      set(copy.full, "display", item.kind === "slot" ? "none" : "inline");
      set(copy.hollow, "display", item.kind === "slot" ? "inline" : "none");
    }
    for (const packet of io) {
      const item = state.requests.find(
        (r) => r.id === packet.id && r.index === packet.index,
      );
      set(packet.group, "display", item ? "inline" : "none");
      if (!item) continue;
      const row = treeRows[packet.id],
        hole = row.holes[packet.index];
      const port = { x: layout.port, y: row.a.y + (packet.index ? 13 : -8) };
      let x = port.x,
        y = port.y;
      if (item.state === "outbound") {
        const p = smooth(item.progress);
        x = row.a.x + row.a.w + (port.x - row.a.x - row.a.w) * p;
        y = row.a.y + (port.y - row.a.y) * p - Math.sin(p * Math.PI) * 12;
      } else if (item.state === "returning") {
        const p = smooth(item.progress);
        x = port.x + (row.a.x + hole.word.x + hole.word.width / 2 - port.x) * p;
        y = port.y + (row.a.y - port.y) * p + Math.sin(p * Math.PI) * 10;
      }
      set(packet.group, "transform", `translate(${x} ${y})`);
      set(
        packet.dot,
        "display",
        item.state === "returning" ? "none" : "inline",
      );
      set(packet.dot, "opacity", item.state === "pending" ? 0.45 : 1);
      set(
        packet.data,
        "display",
        item.state === "returning" ? "inline" : "none",
      );
    }
    const p = layout.tree,
      gap = (p.h - 110) / (COMPONENTS.length - 1),
      cy = p.y + 66 + state.cursor * gap;
    set(cursorNode, "d", `M${p.x + 12} ${cy}H${p.x + p.w - 12}`);
    set(cursorNode, "stroke", state.waiting ? C.wait : "#d6e9da");
    frames++;
  }
  function resize() {
    if (destroyed) return;
    const rect = host.getBoundingClientRect();
    width = Math.max(1, rect.width);
    height = Math.max(1, rect.height);
    const next = width < 720;
    if (next !== mobile) {
      mobile = next;
      build();
    }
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
    observer = new win.IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      schedule();
    });
  const reduce = () => {
    if (motion.matches) paused = true;
    schedule();
  };
  resizeObserver.observe(host);
  observer.observe(host);
  motion.addEventListener("change", reduce);
  doc.addEventListener("visibilitychange", schedule);
  resize();
  schedule();
  return {
    svg,
    pause() {
      paused = true;
      schedule();
    },
    resume() {
      if (!destroyed) {
        paused = false;
        schedule();
      }
    },
    renderAt(seconds) {
      sampleAsyncRendering(seconds, options);
      time = Math.max(0, seconds);
      draw();
    },
    setOptions(patch) {
      const next = normalizeAsyncRendering(patch, options);
      if (next.order !== options.order || next.wait !== options.wait) time = 0;
      else time = (time * options.speed) / next.speed;
      options = next;
      draw();
    },
    snapshot: () => ({
      ...state,
      time,
      paused,
      visible,
      destroyed,
      frames,
      width,
      height,
      mobile,
      options: { ...options },
    }),
    destroy() {
      if (destroyed) return;
      destroyed = true;
      if (frame) win.cancelAnimationFrame(frame);
      resizeObserver.disconnect();
      observer.disconnect();
      motion.removeEventListener("change", reduce);
      doc.removeEventListener("visibilitychange", schedule);
      svg.remove();
    },
  };
}
export const createAsyncRendering = mount;
