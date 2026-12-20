import * as THREE from "../shared/vendor/three.module.js";
import { normalizeReactivity } from "./reactivity-model.js";

export function createDistantReactivity(host, initial) {
  let options = normalizeReactivity(initial);
  const renderer = new THREE.WebGLRenderer({
    alpha: true,
    antialias: false,
    powerPreference: "low-power",
  });
  renderer.setClearColor(0x0b1012, 1);
  renderer.domElement.style.cssText =
    "display:block;width:100%;height:100%;pointer-events:none";
  renderer.domElement.setAttribute("aria-hidden", "true");
  host.append(renderer.domElement);
  const scene = new THREE.Scene(),
    camera = new THREE.PerspectiveCamera(43, 1, 0.1, 300);
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    vertexColors: true,
    uniforms: {
      sceneTime: { value: 0 },
      opacity: { value: 0.3 },
      fieldSize: { value: new THREE.Vector3(50, 50, 12) },
      pixelRatio: { value: 1 },
      scroll: { value: 0 },
    },
    vertexShader: `
      attribute vec3 nucleusCenter; attribute vec2 groupTimes;
      varying vec3 tint; varying float alpha;
      uniform float sceneTime, opacity, pixelRatio, scroll; uniform vec3 fieldSize;
      void main() {
        vec3 center=nucleusCenter;
        float weight=smoothstep(-0.5,1.0,center.z);
        center.y=mod(center.y-scroll*weight+1.6,3.2)-1.6;
        float age=sceneTime-groupTimes.y;
        float burst=age>=0.0 ? min(age,1.0) : 0.0;
        vec3 p=center*fieldSize+position*(1.0+burst*4.0);
        vec4 view=modelViewMatrix*vec4(p,1.0);
        gl_Position=projectionMatrix*view;
        gl_PointSize=clamp(2.4*pixelRatio*fieldSize.y/max(1.0,-view.z)*2.0,1.0,4.0*pixelRatio);
        tint=color;
        alpha=opacity*smoothstep(0.0,0.6,sceneTime-groupTimes.x)*(1.0-smoothstep(0.1,0.9,age));
      }
    `,
    fragmentShader: `
      varying vec3 tint; varying float alpha;
      void main() { vec2 p=gl_PointCoord*2.0-1.0; float r=dot(p,p); if(r>1.0) discard; float light=0.45+0.55*sqrt(max(0.0,1.0-r)); gl_FragColor=vec4(tint*light,alpha*(1.0-smoothstep(0.65,1.0,r))); }
    `,
  });
  let geometry,
    points,
    centers = [],
    starts = [],
    generations = [],
    centerData,
    timeData;
  const palette = [
    new THREE.Color(0x779e90),
    new THREE.Color(0xa59477),
    new THREE.Color(0x7e9297),
  ];
  const hash = (n) => {
    const value = Math.sin(n * 127.1 + options.seed * 0.31) * 43758.5453;
    return value - Math.floor(value);
  };
  const life = (i) => 10 + hash(i + 37) * 8;
  const phase = (i) => hash(i + 73) * life(i);
  function chooseCenter(i, generation) {
    const candidate = new THREE.Vector3();
    for (let attempt = 0; attempt < 12; attempt++) {
      const seed = i * 31 + generation * 971 + attempt * 733;
      candidate.set(
        (hash(seed) - 0.5) * 2.6,
        (hash(seed + 7) - 0.5) * 2.6,
        hash(seed + 19) * 2 - 1,
      );
      if (
        centers.every(
          (other, j) =>
            i === j ||
            Math.hypot(other.x - candidate.x, other.y - candidate.y) > 0.055,
        )
      )
        break;
    }
    return candidate;
  }
  function updateGroups(sceneTime, force = false) {
    let changed = false;
    for (let i = 0; i < options.backgroundClusters; i++) {
      const generation = Math.floor((sceneTime + phase(i)) / life(i));
      if (!force && generation === generations[i]) continue;
      generations[i] = generation;
      centers[i] = chooseCenter(i, generation);
      const born = generation * life(i) - phase(i),
        hit = born + life(i) * 0.72;
      for (let j = 0; j < options.particles; j++) {
        const index = i * options.particles + j;
        centers[i].toArray(centerData, index * 3);
        timeData[index * 2] = born;
        timeData[index * 2 + 1] = hit;
      }
      starts[i] = centers[(i + 43) % centers.length].clone();
      changed = true;
    }
    if (force)
      starts = centers.map((_, i) =>
        centers[(i + 43) % centers.length].clone(),
      );
    if (changed) {
      geometry.attributes.nucleusCenter.needsUpdate = true;
      geometry.attributes.groupTimes.needsUpdate = true;
    }
  }
  function rebuild() {
    if (points) {
      scene.remove(points);
      geometry.dispose();
    }
    const count = options.backgroundClusters * options.particles,
      positions = new Float32Array(count * 3),
      colors = new Float32Array(count * 3);
    centerData = new Float32Array(count * 3);
    timeData = new Float32Array(count * 2);
    centers = Array.from(
      { length: options.backgroundClusters },
      () => new THREE.Vector3(9, 9, 0),
    );
    generations = Array(options.backgroundClusters).fill(NaN);
    starts = [];
    for (let i = 0; i < options.backgroundClusters; i++)
      for (let j = 0; j < options.particles; j++) {
        const y = 1 - (j / Math.max(1, options.particles - 1)) * 2,
          angle = j * 2.3999632297,
          radius = Math.sqrt(1 - y * y),
          index = i * options.particles + j;
        positions.set(
          [
            Math.cos(angle) * radius * 0.7,
            y * 0.7,
            Math.sin(angle) * radius * 0.7,
          ],
          index * 3,
        );
        palette[i % 3].toArray(colors, index * 3);
      }
    geometry = new THREE.BufferGeometry();
    geometry.setAttribute("position", new THREE.BufferAttribute(positions, 3));
    geometry.setAttribute(
      "nucleusCenter",
      new THREE.BufferAttribute(centerData, 3).setUsage(THREE.DynamicDrawUsage),
    );
    geometry.setAttribute(
      "groupTimes",
      new THREE.BufferAttribute(timeData, 2).setUsage(THREE.DynamicDrawUsage),
    );
    geometry.setAttribute("color", new THREE.BufferAttribute(colors, 3));
    points = new THREE.Points(geometry, material);
    points.frustumCulled = false;
    scene.add(points);
    updateGroups(0, true);
  }
  rebuild();
  const sparkGeometry = new THREE.BufferGeometry(),
    sparkPositions = new Float32Array(36 * 3);
  sparkGeometry.setAttribute(
    "position",
    new THREE.BufferAttribute(sparkPositions, 3).setUsage(
      THREE.DynamicDrawUsage,
    ),
  );
  const sparkMaterial = new THREE.PointsMaterial({
    color: 0x91b8a5,
    size: 0.3,
    transparent: true,
    opacity: 0.4,
    depthWrite: false,
  });
  const sparks = new THREE.Points(sparkGeometry, sparkMaterial);
  sparks.frustumCulled = false;
  scene.add(sparks);
  let time = 0,
    frame = 0,
    last = 0,
    lastDraw = 0,
    frames = 0,
    visible = true,
    disposed = false,
    activeShots = 0;
  const motion = matchMedia("(prefers-reduced-motion: reduce)");
  let paused = motion.matches;
  const from = new THREE.Vector3(),
    to = new THREE.Vector3(),
    point = new THREE.Vector3();
  function world(center, target) {
    target.copy(center);
    const weight = THREE.MathUtils.smoothstep(center.z, -0.5, 1);
    target.y =
      ((((target.y - material.uniforms.scroll.value * weight + 1.6) % 3.2) +
        3.2) %
        3.2) -
      1.6;
    return target.multiply(material.uniforms.fieldSize.value);
  }
  function draw() {
    if (disposed) return;
    const sceneTime = time * options.speed;
    updateGroups(sceneTime);
    material.uniforms.sceneTime.value = sceneTime;
    material.uniforms.opacity.value = options.backgroundOpacity;
    activeShots = 0;
    for (let i = 0; i < centers.length && activeShots < 36; i++) {
      const hit = generations[i] * life(i) - phase(i) + life(i) * 0.72,
        flight = 2.2 + hash(i + 11);
      const progress = (sceneTime - (hit - flight)) / flight;
      if (progress < 0 || progress >= 1) continue;
      world(starts[i], from);
      world(centers[i], to);
      point.lerpVectors(from, to, progress);
      point.toArray(sparkPositions, activeShots++ * 3);
    }
    sparkGeometry.attributes.position.needsUpdate = true;
    sparkGeometry.setDrawRange(0, activeShots);
    renderer.render(scene, camera);
    frames++;
  }
  function scrollChanged() {
    material.uniforms.scroll.value = motion.matches
      ? 0
      : (window.scrollY / Math.max(1, window.innerHeight)) *
        2 *
        options.backgroundParallax;
    if (paused && !motion.matches) draw();
  }
  function resize() {
    const bounds = host.getBoundingClientRect(),
      width = Math.max(1, bounds.width),
      height = Math.max(1, bounds.height);
    const ratio = Math.min(
      devicePixelRatio * options.quality,
      1.5,
      1920 / width,
      1200 / height,
    );
    renderer.setPixelRatio(ratio);
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.position.set(0, 0, options.cameraDistance);
    camera.far = options.cameraDistance + 64;
    camera.updateProjectionMatrix();
    const half =
      Math.tan(THREE.MathUtils.degToRad(43 / 2)) * options.cameraDistance;
    material.uniforms.fieldSize.value.set(
      half * camera.aspect,
      half,
      Math.max(2, options.depth * 2),
    );
    material.uniforms.pixelRatio.value = ratio;
    scrollChanged();
    draw();
  }
  function tick(now) {
    frame = 0;
    if (disposed || paused || !visible || document.hidden) return;
    if (last) time += Math.min(0.1, (now - last) / 1000);
    last = now;
    if (now - lastDraw >= 1000 / options.fps) {
      draw();
      lastDraw = now;
    }
    frame = requestAnimationFrame(tick);
  }
  function schedule() {
    if (frame) cancelAnimationFrame(frame);
    frame = 0;
    last = 0;
    if (!disposed && !paused && visible && !document.hidden)
      frame = requestAnimationFrame(tick);
  }
  const resizeObserver = new ResizeObserver(resize),
    observer = new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      schedule();
    }),
    reduce = () => {
      if (motion.matches) paused = true;
      scrollChanged();
      schedule();
    };
  resizeObserver.observe(host);
  observer.observe(host);
  motion.addEventListener("change", reduce);
  document.addEventListener("visibilitychange", schedule);
  window.addEventListener("scroll", scrollChanged, { passive: true });
  resize();
  schedule();
  return {
    canvas: renderer.domElement,
    setOptions(patch) {
      const next = normalizeReactivity(patch, options),
        changed = ["seed", "particles", "backgroundClusters"].some(
          (key) => next[key] !== options[key],
        );
      options = next;
      if (changed) rebuild();
      resize();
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
      time = Math.max(0, Number(seconds) || 0);
      draw();
    },
    snapshot: () => ({
      time,
      sceneTime: time * options.speed,
      timeScale: 1,
      paused,
      frames,
      phase: "background",
      sector: 0,
      options: { ...options },
      width: renderer.domElement.width,
      height: renderer.domElement.height,
      instances: options.backgroundClusters * options.particles,
      backgroundClusters: options.backgroundClusters,
      activeShots,
      drawCalls: renderer.info.render.calls,
      rendererMode: "distant-points",
      camera: camera.position.toArray(),
      scrollParallax: material.uniforms.scroll.value,
    }),
    destroy() {
      disposed = true;
      if (frame) cancelAnimationFrame(frame);
      resizeObserver.disconnect();
      observer.disconnect();
      motion.removeEventListener("change", reduce);
      document.removeEventListener("visibilitychange", schedule);
      window.removeEventListener("scroll", scrollChanged);
      geometry.dispose();
      material.dispose();
      sparkGeometry.dispose();
      sparkMaterial.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
      renderer.domElement.remove();
    },
  };
}
