import * as THREE from "../shared/vendor/three.module.js";
import { createQuantumParticles } from "./quantum-particles.js";
import { createDistantReactivity } from "./reactivity-distant.js";
import {
  normalizeReactivity,
  createReactivityLayout,
  sampleReactivity,
  sampleReactivityCamera,
} from "./reactivity-model.js";

export function createReactivity(host, initial = {}) {
  let options = normalizeReactivity(initial);
  const mount = () =>
    options.appearance === "distant"
      ? createDistantReactivity(host, options)
      : createHeroReactivity(host, options);
  let effect = mount();
  return {
    get canvas() {
      return effect.canvas;
    },
    setOptions(patch) {
      const next = normalizeReactivity(patch, options),
        switchRenderer =
          (next.appearance === "distant") !==
          (options.appearance === "distant");
      options = next;
      if (switchRenderer) {
        const state = effect.snapshot();
        effect.destroy();
        effect = mount();
        if (state.paused) effect.pause();
        else effect.resume();
        effect.renderAt(state.time);
      } else effect.setOptions(patch);
    },
    pause: () => effect.pause(),
    resume: () => effect.resume(),
    renderAt: (seconds) => effect.renderAt(seconds),
    snapshot: () => effect.snapshot(),
    destroy: () => effect.destroy(),
  };
}

function createHeroReactivity(host, initial = {}) {
  let options = normalizeReactivity(initial),
    sector = 0;
  const fieldLayout = (index) =>
    createReactivityLayout({
      ...options,
      seed: ((options.seed - 1 + index * 104729) % 99999) + 1,
    });
  let layout = fieldLayout(0),
    nextLayout = fieldLayout(1);
  let fieldClusters = [...layout.clusters, ...nextLayout.clusters];
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(43, 1, 0.1, 80);
  const renderer = new THREE.WebGLRenderer({
    alpha: true,
    antialias: true,
    powerPreference: "low-power",
  });
  renderer.setClearColor(0x0b1012, 1);
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.2;
  renderer.domElement.style.cssText =
    "display:block;width:100%;height:100%;pointer-events:none";
  renderer.domElement.setAttribute("aria-hidden", "true");
  host.append(renderer.domElement);
  scene.add(new THREE.HemisphereLight(0xd9f5ee, 0x1a1720, 2.1));
  const key = new THREE.DirectionalLight(0xffe1b4, 4.5);
  key.position.set(-4, 6, 9);
  scene.add(key);
  const rim = new THREE.DirectionalLight(0x64d5d0, 3);
  rim.position.set(4, -2, -3);
  scene.add(rim);
  const geometry = new THREE.SphereGeometry(0.19, 20, 14);
  const material = new THREE.MeshStandardMaterial({
    roughness: 0.32,
    metalness: 0.3,
  });
  const quantum = createQuantumParticles(THREE);
  let atoms;
  const palette = [0xe9e4d5, 0xd66b3f, 0xf0b64e, 0x2fafa4];
  function rebuild() {
    if (atoms) {
      scene.remove(atoms);
      atoms.dispose();
    }
    atoms = new THREE.InstancedMesh(
      options.appearance === "quantum" ? quantum.geometry : geometry,
      options.appearance === "quantum" ? quantum.material : material,
      options.clusters * options.particles * 2,
    );
    atoms.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    atoms.frustumCulled = false;
    fieldClusters.forEach((cluster, i) =>
      cluster.particles.forEach((particle, j) =>
        atoms.setColorAt(
          i * options.particles + j,
          new THREE.Color(palette[particle.color]),
        ),
      ),
    );
    scene.add(atoms);
  }
  rebuild();
  const projectileMaterial = new THREE.MeshStandardMaterial({
    color: 0xd4fff2,
    emissive: 0x58cbb6,
    emissiveIntensity: 0.8,
    roughness: 0.2,
  });
  let projectiles;
  function rebuildProjectiles() {
    if (projectiles) {
      scene.remove(projectiles);
      projectiles.dispose();
    }
    projectiles = new THREE.InstancedMesh(
      options.appearance === "quantum" ? quantum.geometry : geometry,
      options.appearance === "quantum" ? quantum.material : projectileMaterial,
      options.clusters * 2,
    );
    projectiles.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    projectiles.frustumCulled = false;
    for (let i = 0; i < options.clusters * 2; i++)
      projectiles.setColorAt(i, new THREE.Color(0xffffff));
    scene.add(projectiles);
  }
  rebuildProjectiles();
  let scenery,
    sceneryClusters = [],
    scenerySector = -1,
    sceneryVisible = 0;
  function rebuildScenery() {
    if (scenery) {
      scene.remove(scenery);
      scenery.dispose();
    }
    scenery = new THREE.InstancedMesh(
      options.appearance === "quantum" ? quantum.geometry : geometry,
      options.appearance === "quantum" ? quantum.material : material,
      48 * options.particles,
    );
    scenery.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    scenery.frustumCulled = false;
    for (let i = 0; i < 48 * options.particles; i++)
      scenery.setColorAt(i, new THREE.Color(0xffffff));
    scenery.count = 0;
    scene.add(scenery);
  }
  rebuildScenery();
  const lamp = new THREE.PointLight(0x72ebd0, 2, 4);
  scene.add(lamp);
  const ringGeometry = new THREE.RingGeometry(0.85, 0.875, 64),
    ringMaterial = new THREE.MeshBasicMaterial({
      color: 0xb4f9db,
      transparent: true,
      opacity: 0,
      side: THREE.DoubleSide,
      depthWrite: false,
    });
  const ring = new THREE.Mesh(ringGeometry, ringMaterial);
  scene.add(ring);
  const trailPositions = new Float32Array(24 * 3),
    trailGeometry = new THREE.BufferGeometry();
  trailGeometry.setAttribute(
    "position",
    new THREE.BufferAttribute(trailPositions, 3),
  );
  const trailMaterial = new THREE.LineBasicMaterial({
    color: 0x84ddc4,
    transparent: true,
    opacity: 0.32,
    depthWrite: false,
  });
  const trail = new THREE.Line(trailGeometry, trailMaterial);
  trail.frustumCulled = false;
  scene.add(trail);
  const dummy = new THREE.Object3D(),
    from = new THREE.Vector3(),
    to = new THREE.Vector3(),
    center = new THREE.Vector3(),
    point = new THREE.Vector3();
  let width = 1,
    height = 1,
    aspect = 1,
    frame = 0,
    last = 0,
    lastDraw = 0,
    time = 0,
    frames = 0,
    disposed = false,
    visible = true;
  const motion = matchMedia("(prefers-reduced-motion: reduce)");
  let paused = motion.matches;
  let state, cameraState;
  const fieldSpread = () => Math.sqrt(options.cameraDistance / 16);
  const sectorGap = () => {
    const halfField = 8 * Math.min(1, aspect / 1.7) * fieldSpread();
    const halfView =
      Math.tan(THREE.MathUtils.degToRad(43 / 2)) *
      options.cameraDistance *
      aspect;
    return halfField + Math.max(halfField, halfView) + 1;
  };
  const projected = new THREE.Vector3(),
    sceneryColor = new THREE.Color();
  function inView(p, margin = 1.18) {
    projected.set(...p).project(camera);
    return (
      Math.abs(projected.x) < margin &&
      Math.abs(projected.y) < margin &&
      projected.z > -1 &&
      projected.z < 1
    );
  }
  function prepareTravelScenery() {
    camera.updateMatrixWorld();
    const halfHeight =
      Math.tan(THREE.MathUtils.degToRad(43 / 2)) * options.cameraDistance;
    const halfWidth = halfHeight * aspect,
      gap = sectorGap();
    const candidates = createReactivityLayout({
      ...options,
      seed: ((options.seed + sector * 7919 + 3781) % 99999) + 1,
      clusters: 48,
    });
    const obstacles = fieldClusters.map((_, i) =>
      position(i, new THREE.Vector3()),
    );
    for (const cluster of candidates.clusters) {
      if (sceneryClusters.length >= 48) break;
      cluster.position = [
        gap / 2 + (cluster.position[0] / 8) * (gap / 2 + halfWidth * 1.2),
        (cluster.position[1] / 3.9) * halfHeight * 1.3,
        cluster.position[2] * options.depth * 1.5,
      ];
      if (
        cluster.position[0] < 0 ||
        (Math.abs(cluster.position[0]) < halfWidth * 1.3 + 1 &&
          Math.abs(cluster.position[1]) < halfHeight * 1.3 + 1)
      )
        continue;
      if (
        obstacles.some(
          (p) =>
            Math.hypot(p.x - cluster.position[0], p.y - cluster.position[1]) <
            1.2,
        )
      )
        continue;
      sceneryClusters.push(cluster);
    }
    scenerySector = sector;
  }
  function drawScenery() {
    sceneryVisible = 0;
    let count = 0;
    camera.updateMatrixWorld();
    if (state.phase !== "travel")
      sceneryClusters = sceneryClusters.filter((cluster) =>
        inView(cluster.position),
      );
    const scale = Math.min(1, Math.sqrt(aspect / 1.2));
    for (const cluster of sceneryClusters) {
      if (!inView(cluster.position)) continue;
      sceneryVisible++;
      const spin = cluster.rotation + state.time * 0.06;
      for (const particle of cluster.particles) {
        const [x, y, z] = particle.local;
        dummy.position.set(
          cluster.position[0] +
            (x * Math.cos(spin) - z * Math.sin(spin)) * scale,
          cluster.position[1] + y * scale,
          cluster.position[2] +
            (x * Math.sin(spin) + z * Math.cos(spin)) * scale,
        );
        dummy.scale.setScalar(scale);
        dummy.updateMatrix();
        scenery.setMatrixAt(count, dummy.matrix);
        sceneryColor.setHex(palette[particle.color]);
        scenery.setColorAt(count++, sceneryColor);
      }
    }
    scenery.count = count;
    scenery.instanceMatrix.needsUpdate = true;
    scenery.instanceColor.needsUpdate = true;
  }
  function position(index, target) {
    const p = fieldClusters[index].position;
    return target.set(
      p[0] * Math.min(1, aspect / 1.7) * fieldSpread() +
        (index >= options.clusters ? sectorGap() : 0),
      p[1] * fieldSpread(),
      p[2] * options.depth,
    );
  }
  function trajectory(a, b, progress, target) {
    target.lerpVectors(a, b, progress);
    target.z += Math.sin(progress * Math.PI) * 0.7 * options.depth;
    target.y += Math.sin(progress * Math.PI) * 0.25;
    return target;
  }
  function draw() {
    if (disposed) return;
    state = sampleReactivity(time, options, layout.order);
    if (state.sector !== sector) {
      if (state.sector === sector + 1) {
        const gap = sectorGap();
        for (const cluster of sceneryClusters) cluster.position[0] -= gap;
      } else sceneryClusters = [];
      scenerySector = -1;
      sector = state.sector;
      layout = fieldLayout(sector);
      nextLayout = fieldLayout(sector + 1);
      fieldClusters = [...layout.clusters, ...nextLayout.clusters];
      rebuild();
      state = sampleReactivity(time, options, layout.order);
    }
    quantum.material.uniforms.sceneTime.value = state.time;
    quantum.material.uniforms.haze.value = options.haze;
    quantum.material.uniforms.particleOpacity.value = options.particleOpacity;
    quantum.material.uniforms.jitter.value = options.jitter;
    const ages = Array(options.clusters).fill(Infinity);
    for (const burst of state.bursts)
      ages[burst.index] = Math.min(ages[burst.index], burst.age);
    const sphereScale = Math.min(1, Math.sqrt(aspect / 1.2));
    atoms.count =
      options.clusters * options.particles * (state.phase === "travel" ? 2 : 1);
    fieldClusters.forEach((cluster, i) => {
      if (i >= options.clusters && state.phase !== "travel") return;
      position(i, center);
      const age = i < options.clusters ? ages[i] : Infinity;
      cluster.particles.forEach((particle, j) => {
        const spin = cluster.rotation + state.time * 0.06;
        const [x, y, z] = particle.local;
        point.set(
          x * Math.cos(spin) - z * Math.sin(spin),
          y,
          x * Math.sin(spin) + z * Math.cos(spin),
        );
        let scale = 1;
        if (age < 1) {
          const distance = age * 4.2 * options.burst;
          point.x += particle.direction[0] * distance;
          point.y += particle.direction[1] * distance;
          point.z += particle.direction[2] * distance;
          scale = Math.max(0, 1 - Math.max(0, age - 0.25) / 0.75);
        } else if (Number.isFinite(age)) scale = 0;
        point.multiplyScalar(sphereScale);
        dummy.position.copy(center).add(point);
        dummy.scale.setScalar(scale * sphereScale);
        dummy.updateMatrix();
        atoms.setMatrixAt(i * options.particles + j, dummy.matrix);
      });
    });
    atoms.instanceMatrix.needsUpdate = true;
    position(state.source, from);
    position(state.target, to);
    point.subVectors(from, to).normalize();
    to.addScaledVector(point, 0.68 * sphereScale);
    trajectory(from, to, state.progress, lamp.position);
    const following = state.phase === "flight" || state.phase === "approach";
    lamp.intensity = following ? 2 : 0;
    for (let i = 0; i < 24; i++) {
      trajectory(
        from,
        to,
        Math.max(0, state.progress - (23 - i) * 0.006),
        point,
      );
      point.toArray(trailPositions, i * 3);
    }
    trailGeometry.attributes.position.needsUpdate = true;
    trail.visible = following;
    projectiles.count = state.shots.length;
    for (const [i, shot] of state.shots.entries()) {
      position(shot.source, from);
      if (shot.target !== null) {
        position(shot.target, to);
        point.subVectors(from, to).normalize();
        to.addScaledVector(point, 0.68 * sphereScale);
      } else {
        const angle =
          layout.clusters[shot.source].rotation + shot.branch * Math.PI;
        to.set(
          from.x + Math.cos(angle) * 17,
          from.y + Math.sin(angle) * 12,
          from.z + (shot.branch ? -1 : 1) * options.depth,
        );
      }
      trajectory(from, to, shot.progress, dummy.position);
      dummy.scale.setScalar(
        0.65 *
          sphereScale *
          (shot.target === null ? Math.min(1, (1 - shot.progress) * 4) : 1),
      );
      dummy.updateMatrix();
      projectiles.setMatrixAt(i, dummy.matrix);
    }
    projectiles.instanceMatrix.needsUpdate = true;
    const pan = THREE.MathUtils.smoothstep(state.pan, 0, 1);
    cameraState = sampleReactivityCamera(
      state.time % state.sectorDuration,
      options,
      layout,
      aspect,
    );
    const amount = cameraState.focus * options.focus * (1 - pan);
    position(cameraState.from, from);
    position(cameraState.to, to);
    center
      .lerpVectors(from, to, cameraState.blend)
      .multiplyScalar(amount * 0.65);
    center.x += sectorGap() * pan;
    const roll =
      THREE.MathUtils.lerp(
        Math.sin(layout.clusters[cameraState.from].rotation),
        Math.sin(layout.clusters[cameraState.to].rotation),
        cameraState.blend,
      ) *
      0.075 *
      amount;
    camera.position.set(
      center.x + 0.4 * amount,
      center.y + 0.2 * amount,
      options.cameraDistance / (1 + amount * 0.4),
    );
    camera.up.set(Math.sin(roll), Math.cos(roll), 0);
    camera.lookAt(center.x, center.y, 0);
    if (state.phase === "travel" && scenerySector !== sector)
      prepareTravelScenery();
    drawScenery();
    ring.visible = cameraState.impactAge >= 0 && cameraState.impactAge < 0.75;
    if (ring.visible) {
      position(cameraState.impactTarget, ring.position);
      ring.quaternion.copy(camera.quaternion);
      ring.scale.setScalar(1 + cameraState.impactAge * 3.2);
      ringMaterial.opacity = Math.max(
        0,
        0.38 * (1 - cameraState.impactAge / 0.75),
      );
    }
    renderer.render(scene, camera);
    frames++;
  }
  function resize() {
    const bounds = host.getBoundingClientRect();
    width = Math.max(1, bounds.width);
    height = Math.max(1, bounds.height);
    aspect = width / height;
    renderer.setPixelRatio(
      Math.min(
        devicePixelRatio * options.quality,
        1.5,
        1920 / width,
        1200 / height,
      ),
    );
    renderer.setSize(width, height, false);
    camera.aspect = aspect;
    camera.far = options.cameraDistance + 64;
    renderer.domElement.style.opacity = String(
      Math.max(0.42, 16 / options.cameraDistance),
    );
    camera.updateProjectionMatrix();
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
  const resized = new ResizeObserver(resize),
    observer = new IntersectionObserver(([entry]) => {
      visible = entry.isIntersecting;
      schedule();
    });
  const reduce = () => {
    if (motion.matches) paused = true;
    schedule();
  };
  resized.observe(host);
  observer.observe(host);
  motion.addEventListener("change", reduce);
  document.addEventListener("visibilitychange", schedule);
  resize();
  schedule();
  return {
    canvas: renderer.domElement,
    setOptions(patch) {
      const next = normalizeReactivity(patch, options);
      const changed = ["seed", "clusters", "particles", "appearance"].some(
        (key) => next[key] !== options[key],
      );
      options = next;
      if (changed) {
        sector = 0;
        layout = fieldLayout(0);
        nextLayout = fieldLayout(1);
        fieldClusters = [...layout.clusters, ...nextLayout.clusters];
        rebuild();
        rebuildProjectiles();
        sceneryClusters = [];
        scenerySector = -1;
        rebuildScenery();
      }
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
      if (seconds < time) {
        sceneryClusters = [];
        scenerySector = -1;
      }
      time = Math.max(0, Number(seconds) || 0);
      draw();
    },
    snapshot: () => ({
      time,
      sceneTime: state?.time,
      timeScale: state?.timeScale,
      paused,
      frames,
      phase: state?.phase,
      target: state?.target,
      camera: camera.position.toArray(),
      cameraMode: state?.phase === "travel" ? "travel" : cameraState?.mode,
      cameraTarget: cameraState?.to,
      cameraFocus: cameraState?.focus,
      options: { ...options },
      width: renderer.domElement.width,
      height: renderer.domElement.height,
      instances: options.clusters * options.particles * 2,
      sector: state?.sector,
      sectorDuration: state?.playbackSectorDuration,
      fieldDuration: state?.playbackFieldDuration,
      pan: state?.pan,
      activeShots: state?.shots.length,
      sceneryClusters: sceneryClusters.length,
      sceneryVisible,
      sceneryInstances: scenery.count,
      aliveClusters:
        options.clusters -
        (state?.bursts.filter((burst) => burst.age >= 1).length || 0),
      drawCalls: renderer.info.render.calls,
    }),
    destroy() {
      disposed = true;
      if (frame) cancelAnimationFrame(frame);
      resized.disconnect();
      observer.disconnect();
      motion.removeEventListener("change", reduce);
      document.removeEventListener("visibilitychange", schedule);
      atoms.dispose();
      projectiles.dispose();
      scenery.dispose();
      geometry.dispose();
      material.dispose();
      projectileMaterial.dispose();
      quantum.geometry.dispose();
      quantum.material.dispose();
      ringGeometry.dispose();
      ringMaterial.dispose();
      trailGeometry.dispose();
      trailMaterial.dispose();
      renderer.dispose();
      renderer.forceContextLoss();
      renderer.domElement.remove();
    },
  };
}
