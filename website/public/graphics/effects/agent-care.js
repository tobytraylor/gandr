// Private Graphics Experiments study. No public license grant; see experiment README.
export const CARE_DURATION = 8;
export const CARE_DEFAULTS = Object.freeze({ speed: 1, fps: 30 });
const smooth = (x) => {
  const p = Math.max(0, Math.min(1, x));
  return p * p * (3 - 2 * p);
};
export function normalizeCare(input = {}, base = CARE_DEFAULTS) {
  const result = {};
  for (const [key, min, max] of [
    ["speed", 0.4, 1.6],
    ["fps", 12, 60],
  ]) {
    const value = input[key] ?? base[key];
    if (typeof value !== "number" || !Number.isFinite(value))
      throw new TypeError(key + " must be finite");
    result[key] = Math.max(min, Math.min(max, value));
  }
  return result;
}
export function sampleCare(seconds, options = CARE_DEFAULTS) {
  if (typeof seconds !== "number" || !Number.isFinite(seconds))
    throw new TypeError("Time must be finite");
  const phase = (Math.max(0, seconds) * options.speed) % CARE_DURATION;
  const approach = smooth((phase - 1.2) / 1.3);
  const retreat = smooth((phase - 3.9) / 1.3);
  const presence = approach * (1 - retreat);
  const contact =
    smooth((phase - 2.35) / 0.3) * (1 - smooth((phase - 3.65) / 0.3));
  const pat =
    phase >= 2.5 && phase <= 3.9
      ? Math.sin(((phase - 2.5) / 1.4) * Math.PI * 2) ** 2
      : 0;
  return {
    phase,
    presence,
    contact,
    handY: -92 * (1 - presence) + 12 + pat * contact * 3.5,
    handAngle: -7 * (1 - presence),
    handOpacity: smooth(presence * 2),
    bodyScaleX: 1 + contact * 0.025,
    bodyScaleY: 1 - contact * 0.035,
    bodyY: Math.sin((phase / CARE_DURATION) * Math.PI * 2) * 1.5,
    eyeScale: 1 - contact * 0.82,
  };
}
let serial = 0;
export function mount(host, initial = {}) {
  let options = normalizeCare(initial);
  const doc = host.ownerDocument,
    win = doc.defaultView;
  const ns = "http://www.w3.org/2000/svg";
  const svg = doc.createElementNS(ns, "svg");
  const prefix = "agent-care-" + ++serial;
  svg.setAttribute("viewBox", "0 0 640 480");
  svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
  svg.setAttribute("role", "img");
  svg.setAttribute(
    "aria-label",
    "A single-eye agent receives a gentle head pat",
  );
  svg.style.cssText = "display:block;width:100%;height:100%;overflow:hidden";
  svg.innerHTML = `
    <defs>
      <linearGradient id="${prefix}-body" x1="0" y1="0" x2="1" y2="1">
        <stop stop-color="#e6aa79"/><stop offset=".5" stop-color="#bc704a"/><stop offset="1" stop-color="#774639"/>
      </linearGradient>
      <linearGradient id="${prefix}-hand" x1="0" y1="0" x2=".7" y2="1">
        <stop stop-color="#744735"/><stop offset="1" stop-color="#342725"/>
      </linearGradient>
    </defs>
    <g data-body>
      <path d="M232 320 C222 281 247 246 284 244 C300 220 334 221 353 239 C390 243 412 276 407 314 C418 351 399 383 364 389 C328 404 274 395 249 373 C230 360 223 341 232 320Z"
        fill="url(#${prefix}-body)" stroke="#f0bc8b" stroke-opacity=".48" stroke-width="1.5"/>
      <path d="M246 287 C253 264 268 257 283 258" fill="none" stroke="#f9d3ab" stroke-opacity=".45" stroke-width="2" stroke-linecap="round"/>
      <ellipse cx="216" cy="338" rx="11" ry="14" fill="#b77b56" stroke="#e3ad7d" stroke-opacity=".4"/>
      <ellipse cx="424" cy="338" rx="11" ry="14" fill="#996546" stroke="#e3ad7d" stroke-opacity=".4"/>
      <g data-eye>
        <rect x="277" y="289" width="86" height="57" rx="28.5" fill="#1b2020" stroke="#673f31" stroke-width="3"/>
        <ellipse cx="319" cy="317" rx="7" ry="20" fill="#e6ebe0"/>
        <ellipse cx="317" cy="310" rx="2" ry="6" fill="#fff5dc" opacity=".7"/>
      </g>
    </g>
    <g data-hand stroke="#efbd92" stroke-width="2" stroke-linejoin="round" stroke-linecap="round">
      <path data-hand-outline d="M463 137 L429 112 Q419 107 409 114 L395 135 L328 144
        Q320 145 320 153 Q320 161 329 160 L370 156
        L294 163 Q284 164 285 173 Q286 181 296 180 L365 173
        L282 184 Q273 186 276 194 Q278 202 288 200 L365 185
        L306 208 Q296 212 301 220 Q304 225 314 222 L380 201
        Q392 207 383 226 L363 245 Q356 252 361 260 Q367 267 375 262
        L414 242 Q428 233 433 216 L468 169Z"
        fill="url(#${prefix}-hand)"/>
      <path d="M380 201 Q386 184 403 178 M402 139 L431 156 M398 147 L427 164"
        fill="none" stroke-opacity=".38" stroke-width="1.3"/>
      <path data-thumb-crease d="M385 229 Q402 230 414 215"
        fill="none" stroke-opacity=".5" stroke-width="1.5"/>
    </g>
  `;
  const body = svg.querySelector("[data-body]"),
    eye = svg.querySelector("[data-eye]"),
    hand = svg.querySelector("[data-hand]");
  host.append(svg);
  let time = 0,
    frame = 0,
    last = 0,
    lastDraw = -Infinity,
    frames = 0,
    destroyed = false,
    visible = true;
  const motion = win.matchMedia("(prefers-reduced-motion: reduce)");
  let paused = motion.matches;
  if (paused) time = 3.1;
  function draw() {
    if (destroyed) return;
    const state = sampleCare(time, options);
    body.setAttribute(
      "transform",
      `translate(320 ${390 + state.bodyY}) scale(${state.bodyScaleX} ${state.bodyScaleY}) translate(-320 -390)`,
    );
    eye.setAttribute(
      "transform",
      `translate(0 317) scale(1 ${state.eyeScale}) translate(0 -317)`,
    );
    hand.setAttribute(
      "transform",
      `translate(0 ${state.handY}) rotate(${state.handAngle} 410 190)`,
    );
    hand.setAttribute("opacity", state.handOpacity);
    frames++;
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
  const reduce = () => {
    if (motion.matches) paused = true;
    schedule();
  };
  const observer = win.IntersectionObserver
    ? new win.IntersectionObserver(([entry]) => {
        visible = entry.isIntersecting;
        schedule();
      })
    : null;
  observer?.observe(host);
  doc.addEventListener("visibilitychange", schedule);
  motion.addEventListener("change", reduce);
  draw();
  schedule();
  return {
    element: svg,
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
      sampleCare(seconds, options);
      time = Math.max(0, seconds);
      draw();
    },
    setOptions(patch) {
      options = normalizeCare(patch, options);
      draw();
    },
    snapshot: () => ({
      time,
      paused,
      visible,
      destroyed,
      frames,
      options: { ...options },
      ...sampleCare(time, options),
    }),
    destroy() {
      if (destroyed) return;
      destroyed = true;
      if (frame) win.cancelAnimationFrame(frame);
      frame = 0;
      observer?.disconnect();
      doc.removeEventListener("visibilitychange", schedule);
      motion.removeEventListener("change", reduce);
      svg.remove();
    },
  };
}
